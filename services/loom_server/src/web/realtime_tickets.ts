import { createHash, randomBytes } from 'node:crypto';
import type { SessionInfo } from '../storage/sqlite_store.ts';

interface TicketEntry {
  session: SessionInfo;
  expiresAtMs: number;
}

/**
 * Browser WebSockets cannot attach Loom's custom Authorization/device-proof
 * headers. After an ordinary signed HTTP request mints a ticket, `/realtime/v1`
 * can consume that ticket exactly once within a short lifetime.
 *
 * Entries are pruned lazily on access (no timers or background workers) and the
 * map is strictly bounded. Only SHA-256 digests of tickets are retained.
 */
export class LoomRealtimeTicketStore {
  private readonly entries = new Map<string, TicketEntry>();
  private readonly ttlMs: number;
  private readonly maxEntries: number;

  constructor(ttlMs = 30_000, maxEntries = 4096) {
    this.ttlMs = ttlMs;
    this.maxEntries = maxEntries;
  }

  issue(session: SessionInfo, nowMs = Date.now()): { ticket: string; expiresAt: string } {
    this.prune(nowMs);
    const perDevice = [...this.entries.entries()].filter(([, entry]) => entry.session.deviceId === session.deviceId);
    if (perDevice.length >= 16) {
      perDevice.sort((a, b) => a[1].expiresAtMs - b[1].expiresAtMs).slice(0, perDevice.length - 15).forEach(([key]) => this.entries.delete(key));
    }
    while (this.entries.size >= this.maxEntries) {
      const oldestKey = this.entries.keys().next().value as string | undefined;
      if (!oldestKey) break;
      this.entries.delete(oldestKey);
    }
    const ticket = randomBytes(32).toString('base64url');
    this.entries.set(digest(ticket), { session: { ...session }, expiresAtMs: nowMs + this.ttlMs });
    return { ticket, expiresAt: new Date(nowMs + this.ttlMs).toISOString() };
  }

  consume(ticket: string, nowMs = Date.now()): SessionInfo | null {
    if (!ticket || ticket.length > 128 || !/^[A-Za-z0-9_-]+$/.test(ticket)) return null;
    const key = digest(ticket);
    const entry = this.entries.get(key);
    if (entry) this.entries.delete(key); // Single use, even on failed/expired redemption.
    if (!entry || entry.expiresAtMs <= nowMs) {
      this.prune(nowMs);
      return null;
    }
    return entry.session;
  }

  size(): number {
    this.prune(Date.now());
    return this.entries.size;
  }

  private prune(nowMs: number): void {
    for (const [key, entry] of this.entries) {
      if (entry.expiresAtMs <= nowMs) this.entries.delete(key);
    }
  }
}

function digest(value: string): string {
  return createHash('sha256').update(value, 'utf8').digest('hex');
}

export function sameOriginUpgrade(requestOrigin: string | undefined, requestHost: string | undefined, publicBaseUrl: string): boolean {
  if (!requestOrigin) return true; // Native Loom clients do not send Origin.
  try {
    const originHost = new URL(requestOrigin).host.toLowerCase();
    const reqHost = (requestHost ?? '').toLowerCase();
    const publicHost = new URL(publicBaseUrl).host.toLowerCase();
    return originHost.length > 0 && (originHost === reqHost || originHost === publicHost);
  } catch {
    return false;
  }
}

