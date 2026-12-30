import { createRequire } from 'node:module';
import { join } from 'node:path';
import { readFileSync, writeFileSync } from 'node:fs';
import type { SqliteStore, SessionInfo } from '../storage/sqlite_store.ts';
import type { PostgresStore } from '../storage/postgres_store.ts';

type Subscription = { endpoint: string; keys: { auth: string; p256dh: string } };
type Keys = { privateKey: string; publicKey: string };
const push = createRequire(import.meta.url)('web-push') as {
  generateVAPIDKeys(): Keys;
  sendNotification(subscription: Subscription, data: string, options: object): Promise<unknown>;
};
const providers = new Set([
  'https://fcm.googleapis.com',
  'https://updates.push.services.mozilla.com',
  'https://web.push.apple.com',
]);
export function subscription(value: unknown): Subscription | undefined {
  try {
    const { endpoint, keys } = value as Subscription;
    const url = new URL(endpoint);
    if (
      !providers.has(url.origin) ||
      url.username ||
      url.password ||
      url.search ||
      url.hash ||
      endpoint !== url.href ||
      !/^\/[A-Za-z0-9_:/-]{8,2048}$/.test(url.pathname) ||
      !/^[\w-]{22}$/.test(keys.auth) ||
      !/^[\w-]{87}$/.test(keys.p256dh)
    )
      return;
    return { endpoint, keys: { auth: keys.auth, p256dh: keys.p256dh } };
  } catch {
    return;
  }
}

export class InboxPush {
  private timer?: NodeJS.Timeout;
  private running = false;
  private keys?: Keys;
  private afterDevice = '';
  private retry = new Map<string, { failures: number; next: number }>();
  private store: SqliteStore | PostgresStore;
  private path: string;
  private subject: string;
  constructor(store: SqliteStore | PostgresStore, directory: string, domain: string) {
    this.store = store;
    this.path = join(directory, 'web-push-vapid.json');
    this.subject = 'https://' + domain;
  }
  publicKey() {
    if (!this.keys) {
      try {
        this.keys = JSON.parse(readFileSync(this.path, 'utf8'));
      } catch (error) {
        if ((error as NodeJS.ErrnoException).code !== 'ENOENT') throw error;
        const keys = push.generateVAPIDKeys();
        writeFileSync(this.path, JSON.stringify(keys), { mode: 0o600, flag: 'wx' });
        this.keys = keys;
      }
    }
    return this.keys!.publicKey;
  }
  private async query(sql: string, args: (number | string)[] = []): Promise<Record<string, unknown>[]> {
    if ('pool' in this.store) {
      let i = 0;
      return (
        await this.store.pool.query(
          sql.replace(/\?/g, () => '$' + ++i),
          args,
        )
      ).rows;
    }
    const stmt = this.store.db.prepare(sql);
    if (sql.startsWith('SELECT')) return stmt.all(...args);
    stmt.run(...args);
    return [];
  }
  async register(session: SessionInfo, data: unknown, slot: unknown) {
    if (data === null) {
      this.retry.delete(session.deviceId);
      await this.query('DELETE FROM web_push WHERE device_id=?', [session.deviceId]);
      return true;
    }
    const sub = subscription(data);
    if (!sub || typeof slot !== 'number' || ![0, 1, 2, 3].includes(slot)) return false;
    this.publicKey();
    await this.query(
      `INSERT INTO web_push(device_id,subscription,slot,seen)
      VALUES(?,?,?,(SELECT COALESCE(MAX(event_order),0) FROM events WHERE account_id=?))
      ON CONFLICT(device_id) DO UPDATE SET subscription=excluded.subscription,slot=excluded.slot,seen=excluded.seen`,
      [session.deviceId, JSON.stringify(sub), slot, session.accountId],
    );
    this.retry.delete(session.deviceId);
    return true;
  }
  start() {
    this.timer = setInterval(() => void this.flush().catch(() => {}), 10000);
    this.timer.unref();
  }
  close() {
    clearInterval(this.timer);
  }
  async flush(send = push.sendNotification.bind(push)) {
    if (this.running) return;
    this.running = true;
    try {
      // Rotate through devices so a page of unavailable endpoints cannot block others.
      const now = Date.now();
      for (const [id, state] of this.retry) {
        if (state.next + 600000 < now) this.retry.delete(id);
      }
      const rows = await this.query(
        `SELECT w.*,e.event_order,e.payload_json,a.username FROM web_push w
        JOIN devices d ON d.id=w.device_id AND d.revoked_at IS NULL
        JOIN accounts a ON a.id=d.account_id
        JOIN events e ON e.account_id=d.account_id AND e.event_order=(
          SELECT MAX(x.event_order) FROM events x WHERE x.account_id=d.account_id AND x.event_order>w.seen AND x.kind='message.created'
          AND LOWER(x.payload_json ->> 'senderAddress') <> LOWER('@' || a.username || ':' || ?))
        WHERE w.device_id > ? AND EXISTS(SELECT 1 FROM sessions s WHERE s.device_id=d.id AND s.refresh_expires_at>?)
        ORDER BY w.device_id LIMIT 32`,
        [this.subject.slice(8), this.afterDevice, new Date(now).toISOString()],
      );
      this.afterDevice = rows.length === 32 ? String(rows[31].device_id) : '';
      for (const row of rows) {
        const id = String(row.device_id);
        const retry = this.retry.get(id);
        if (retry && retry.next > Date.now()) continue;
        const sub = subscription(JSON.parse(String(row.subscription)));
        const payload =
          typeof row.payload_json === 'string' ? JSON.parse(row.payload_json) : row.payload_json;
        const raw = String(row.subscription);
        const sender = String(payload.senderAddress).toLowerCase();
        if (sub && sender !== ('@' + row.username + ':' + this.subject.slice(8)).toLowerCase()) {
          this.publicKey();
          try {
            await send(sub, JSON.stringify({ chat: payload.conversationId, slot: row.slot }), {
              TTL: 120,
              timeout: 6000,
              vapidDetails: { ...this.keys, subject: this.subject },
            });
          } catch (error) {
            const failure = error as { statusCode?: number; headers?: Record<string, string> } | undefined;
            const status = Number(failure?.statusCode);
            if ([404, 410].includes(status)) {
              await this.query('DELETE FROM web_push WHERE device_id=? AND subscription=?', [id, raw]);
              this.retry.delete(id);
              continue;
            }
            if (!status || status === 408 || status === 429 || status >= 500) {
              // Leave seen untouched. The next poll rechecks session and device
              // validity and coalesces any new messages into one generic alert.
              const failures = Math.min(6, (retry?.failures ?? 0) + 1);
              const header = failure?.headers?.['retry-after'] ?? '';
              const delay = /^\d+$/.test(header) ? Number(header) * 1000 : (Date.parse(header) - Date.now() || 0);
              const wait = Math.max(10000 * 2 ** (failures - 1), Math.min(delay, 86400000));
              this.retry.set(id, { failures, next: Date.now() + wait });
              continue;
            }
          }
        }
        this.retry.delete(id);
        await this.query('UPDATE web_push SET seen=? WHERE device_id=? AND subscription=? AND seen=?', [
          Number(row.event_order),
          id,
          raw,
          Number(row.seen),
        ]);
      }
    } finally {
      this.running = false;
    }
  }
}
