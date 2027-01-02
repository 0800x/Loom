import { derive, seal, open, type Locked } from './lock';
import type { DeviceBundle } from './crypto';

export interface StoredVault {
  accountId: string;
  deviceId: string;
  username: string;
  address: string;
  homeNode: string;
  identityId: string;
  identityEntropy: string; // standard base64 (origin-local IndexedDB vault)
  signingSeed: string;
  agreementSecret: string;
  bundle: DeviceBundle;
  accessToken: string;
  refreshToken: string;
  accessTokenExpiresAtMs: number;
  historicalDevices?: Record<string, string>; // sourceDeviceId -> base64 agreement secret
}

export interface StoredSyncEvent {
  accountId: string;
  order: number; // account-scoped sync event order
  eventId: string;
  kind: string;
  payload: Record<string, unknown>;
}

export interface OutboxItem {
  conversationId: string;
  clientId: string;
  type: string;
  ciphertext: string;
  protocolVersion: string;
  replyToMessageId: string | null;
  metadata?: Record<string, unknown>;
  queuedAt: number;
  attempts: number;
  lastError?: string;
  permanentError?: boolean;
}

export interface StoredContact {
  address: string;
  displayName: string;
  identityId: string;
  publicKey: string;
  fingerprint: string;
  addedAt: number;
}

export class VaultRemovedError extends Error {}

type VaultTokens = Pick<StoredVault, 'accessToken' | 'refreshToken' | 'accessTokenExpiresAtMs'>;

function refreshedVault(current: StoredVault | null, expected: StoredVault, tokens: VaultTokens): StoredVault {
  if (!current || current.accountId !== expected.accountId || current.deviceId !== expected.deviceId)
    throw new VaultRemovedError('Session changed. Reload Loom.');
  if (current.refreshToken !== expected.refreshToken) throw Error('Session changed. Reload Loom.');
  return { ...current, accessToken: tokens.accessToken, refreshToken: tokens.refreshToken,
    accessTokenExpiresAtMs: tokens.accessTokenExpiresAtMs };
}

export interface LoomBrowserStore {
  getVault(): Promise<StoredVault | null>;
  setVault(vault: StoredVault): Promise<void>;
  updateVaultTokens(expected: StoredVault, tokens: VaultTokens): Promise<void>;
  wipeAccount(accountId: string, deviceId: string): Promise<void>;
  putEvents(accountId: string, events: StoredSyncEvent[]): Promise<void>;
  getEvents(accountId: string): Promise<StoredSyncEvent[]>;
  clearEvents(accountId: string): Promise<void>;
  kvGet<T>(key: string): Promise<T | null>;
  kvSet(key: string, value: unknown): Promise<void>;
  replaceLegacyJson(key: string, snapshot: string, replacement: unknown): Promise<boolean>;
  kvDelete(key: string): Promise<void>;
  close(): Promise<void>;
}

import { currentSlot } from './accounts';
function accountKeys(accountId: string, deviceId: string) {
  const keys = ['outbox','contacts','names','pins','bundles','savedGifs','cursor','emojiRecent'];
  return [...keys.map(name => name + ':' + accountId), 'mls1:' + deviceId];
}

const DB_NAME = 'loom-web-client-v1';

// A browser-profile key protects the remembered vault against accidental
// plaintext exports. A separate user passcode still protects a locked vault.
type DeviceVault = Locked & { deviceKey: CryptoKey };
async function protect(vault: StoredVault): Promise<DeviceVault> {
  const key = await crypto.subtle.generateKey({ name: 'AES-GCM', length: 256 }, false, [
    'encrypt',
    'decrypt',
  ]);
  const salt = crypto.getRandomValues(new Uint8Array(16));
  return { ...(await seal(vault, { key, salt })), deviceKey: key };
}
export class IndexedDbStore implements LoomBrowserStore {
  private readonly dbPromise: Promise<IDBDatabase>;

  constructor(dbName = DB_NAME) {
    this.dbPromise = new Promise((resolve, reject) => {
      const req = indexedDB.open(dbName, 1);
      req.onupgradeneeded = () => {
        const db = req.result;
        if (!db.objectStoreNames.contains('vault')) db.createObjectStore('vault', { keyPath: 'accountId' });
        if (!db.objectStoreNames.contains('events'))
          db.createObjectStore('events', { keyPath: ['accountId', 'order'] });
        if (!db.objectStoreNames.contains('kv')) db.createObjectStore('kv', { keyPath: 'key' });
      };
      req.onsuccess = () => resolve(req.result);
      req.onerror = () => reject(req.error ?? new Error('IndexedDB open failed'));
    });
  }

  private lockKey?: Awaited<ReturnType<typeof derive>>;
  private async row() {
    const db = await this.dbPromise;
    const rows = (await requestToPromise(db.transaction('vault').objectStore('vault').getAll())) as (
      StoredVault | Locked | DeviceVault
    )[];
    const row = rows[0];
    if (row && 'deviceKey' in row) return open(row, { key: row.deviceKey, salt: row.salt });
    return row;
  }
  async hasLock() {
    return navigator.locks.request('loom-vault', async () => {
      const db = await this.dbPromise;
      const [row] = (await requestToPromise(db.transaction('vault').objectStore('vault').getAll())) as (
        StoredVault | Locked | DeviceVault
      )[];
      if (!row) return false;
      if ('sealed' in row) return !('deviceKey' in row);
      await this.write(row);
      return false;
    });
  }
  async unlock(code: string) {
    const row = await this.row();
    if (!row || !('sealed' in row)) throw Error('Reload Loom');
    const key = await derive(code, row.salt);
    await open(row, key);
    this.lockKey = key;
  }
  async changeLock(oldCode: string, code: string) {
    if (code && code.length < 6) throw Error('Use at least six characters.');
    const current = await this.row();
    if (!current) throw Error('Sign in with Remember me to use a passcode.');
    if ('sealed' in current) await this.unlock(oldCode);
    const next = code ? await derive(code) : undefined;
    await navigator.locks.request('loom-vault', async () => {
      const vault = await this.getVault();
      if (
        !vault ||
        vault.deviceId !==
          ('sealed' in current ? (await open(current, this.lockKey!)).deviceId : current.deviceId)
      )
        throw Error('Session changed.');
      await this.write(next ? await seal(vault, next) : vault);
      this.lockKey = next;
    });
    new BroadcastChannel('loom-lock').postMessage('reload');
  }
  async getVault(): Promise<StoredVault | null> {
    const row = await this.row();
    if (!row) return null;
    if (!('sealed' in row)) return row;
    if (!this.lockKey) throw Error('Locked');
    return open(row, this.lockKey);
  }
  private async write(row: StoredVault | Locked) {
    const protectedRow = 'sealed' in row ? row : await protect(row);
    const db = await this.dbPromise;
    const tx = db.transaction('vault', 'readwrite');
    tx.objectStore('vault').put(protectedRow);
    await transactionDone(tx);
  }
  async setVault(vault: StoredVault) {
    await navigator.locks.request('loom-vault', async () => {
      const row = await this.row();
      if (row && 'sealed' in row && (!this.lockKey || row.salt.toString() !== this.lockKey.salt.toString()))
        throw Error('Unlock Loom first.');
      await this.write(this.lockKey ? await seal(vault, this.lockKey) : vault);
    });
  }
  async updateVaultTokens(expected: StoredVault, tokens: VaultTokens) {
    // Check under the same lock as wipe and passcode changes. A delayed
    // refresh must never create a vault or revive a previous device.
    await navigator.locks.request('loom-vault', async () => {
      const row = await this.row();
      if (!row) throw new VaultRemovedError('Session changed. Reload Loom.');
      if ('sealed' in row) {
        if (!this.lockKey) throw Error('Unlock Loom first.');
        const current = await open(row, this.lockKey);
        await this.write(await seal(refreshedVault(current, expected, tokens), this.lockKey));
      } else {
        await this.write(refreshedVault(row, expected, tokens));
      }
    });
  }
  async wipeAccount(accountId: string, deviceId: string) {
    const db = await this.dbPromise;
    await navigator.locks.request('loom-vault', async () => {
      const current = await this.getVault();
      if (current && (current.accountId !== accountId || current.deviceId !== deviceId))
        throw Error('Session changed. Reload Loom.');
      const tx = db.transaction(['vault', 'events', 'kv'], 'readwrite');
      tx.objectStore('vault').delete(accountId);
      tx.objectStore('events').delete(IDBKeyRange.bound([accountId], [accountId, []]));
      for (const key of accountKeys(accountId, deviceId)) tx.objectStore('kv').delete(key);
      await transactionDone(tx);
      this.lockKey = undefined;
    });
  }
  async putEvents(accountId: string, events: StoredSyncEvent[]): Promise<void> {
    if (!events.length) return;
    const db = await this.dbPromise;
    const tx = db.transaction('events', 'readwrite');
    const store = tx.objectStore('events');
    for (const event of events) store.put(event);
    await transactionDone(tx);
  }
  async getEvents(accountId: string): Promise<StoredSyncEvent[]> {
    const db = await this.dbPromise;
    const range = IDBKeyRange.bound([accountId, -1], [accountId, Number.MAX_SAFE_INTEGER]);
    const items = (await requestToPromise(
      db.transaction('events', 'readonly').objectStore('events').getAll(range),
    )) as StoredSyncEvent[];
    return items.sort((a, b) => a.order - b.order);
  }
  async clearEvents(accountId: string): Promise<void> {
    const db = await this.dbPromise;
    const range = IDBKeyRange.bound([accountId, -1], [accountId, Number.MAX_SAFE_INTEGER]);
    const tx = db.transaction('events', 'readwrite');
    tx.objectStore('events').delete(range);
    await transactionDone(tx);
  }
  async kvGet<T>(key: string): Promise<T | null> {
    const db = await this.dbPromise;
    const row = (await requestToPromise(db.transaction('kv', 'readonly').objectStore('kv').get(key))) as
      { key: string; value: unknown } | undefined;
    return (row?.value as T) ?? null;
  }
  async kvSet(key: string, value: unknown): Promise<void> {
    const db = await this.dbPromise;
    const tx = db.transaction('kv', 'readwrite');
    tx.objectStore('kv').put({ key, value });
    await transactionDone(tx);
  }
  // Encryption happens outside IndexedDB. Recheck the legacy value under the
  // write transaction so a concurrent edit or wipe wins over a stale migration.
  async replaceLegacyJson(key: string, snapshot: string, replacement: unknown) {
    const db = await this.dbPromise;
    const tx = db.transaction('kv', 'readwrite');
    const store = tx.objectStore('kv');
    let replaced = false;
    const read = store.get(key);
    read.onsuccess = () => {
      if (read.result && JSON.stringify(read.result.value) === snapshot) {
        store.put({ key, value: replacement });
        replaced = true;
      }
    };
    await transactionDone(tx);
    return replaced;
  }
  async kvDelete(key: string): Promise<void> {
    const db = await this.dbPromise;
    const tx = db.transaction('kv', 'readwrite');
    tx.objectStore('kv').delete(key);
    await transactionDone(tx);
  }
  async close(): Promise<void> {
    (await this.dbPromise).close();
  }
}

export class MemoryStore implements LoomBrowserStore {
  private vault: StoredVault | null = null;
  private readonly events = new Map<string, StoredSyncEvent>();
  private readonly kv = new Map<string, unknown>();
  async getVault() {
    return this.vault ? structuredClone(this.vault) : null;
  }
  async setVault(vault: StoredVault) {
    this.vault = structuredClone(vault);
  }
  async updateVaultTokens(expected: StoredVault, tokens: VaultTokens) {
    this.vault = refreshedVault(this.vault, expected, tokens);
  }
  async wipeAccount(accountId: string, deviceId: string) {
    if (this.vault && (this.vault.accountId !== accountId || this.vault.deviceId !== deviceId))
      throw Error('Session changed. Reload Loom.');
    this.vault = null;
    for (const key of accountKeys(accountId, deviceId)) this.kv.delete(key);
    await this.clearEvents(accountId);
  }
  async putEvents(accountId: string, events: StoredSyncEvent[]) {
    for (const e of events) this.events.set(`${accountId}:${e.order}`, structuredClone(e));
  }
  async getEvents(accountId: string) {
    return [...this.events.values()]
      .filter((e) => e.accountId === accountId)
      .map((e) => structuredClone(e))
      .sort((a, b) => a.order - b.order);
  }
  async clearEvents(accountId: string) {
    for (const [key, e] of this.events) if (e.accountId === accountId) this.events.delete(key);
  }
  async kvGet<T>(key: string): Promise<T | null> {
    return this.kv.has(key) ? structuredClone(this.kv.get(key) as T) : null;
  }
  async kvSet(key: string, value: unknown) {
    this.kv.set(key, structuredClone(value));
  }
  async replaceLegacyJson(key: string, snapshot: string, replacement: unknown) {
    if (!this.kv.has(key) || JSON.stringify(this.kv.get(key)) !== snapshot) return false;
    this.kv.set(key, structuredClone(replacement));
    return true;
  }
  async kvDelete(key: string) {
    this.kv.delete(key);
  }
  async close() {
    /* nothing */
  }
}

export function createBrowserStore(): LoomBrowserStore {
  return typeof indexedDB !== 'undefined'
    ? new IndexedDbStore(currentSlot() ? DB_NAME + '-' + currentSlot() : DB_NAME)
    : new MemoryStore();
}

function requestToPromise<T>(req: IDBRequest<T>): Promise<T> {
  return new Promise((resolve, reject) => {
    req.onsuccess = () => resolve(req.result);
    req.onerror = () => reject(req.error ?? new Error('IndexedDB request failed'));
  });
}

function transactionDone(tx: IDBTransaction): Promise<void> {
  return new Promise((resolve, reject) => {
    tx.oncomplete = () => resolve();
    tx.onerror = () => reject(tx.error ?? new Error('IndexedDB transaction failed'));
    tx.onabort = () => reject(tx.error ?? new Error('IndexedDB transaction aborted'));
  });
}
