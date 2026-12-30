import { fromBase64, fromUtf8, randomBytes, utf8 } from './encoding';
import type { LoomBrowserStore, StoredVault } from './storage';

type Field = 'names' | 'pins' | 'contacts' | 'bundles';
type Row = { format: 'loom-local-v1'; iv: Uint8Array<ArrayBuffer>; body: ArrayBuffer };

// The key lives only for this unlocked account. Use a separate context from
// network messages, with the account and field authenticated on every read.
async function localKey(vault: StoredVault) {
  const bytes = fromBase64(vault.identityEntropy);
  try {
    const base = await crypto.subtle.importKey('raw', bytes, 'HKDF', false, ['deriveKey']);
    return crypto.subtle.deriveKey({
      name: 'HKDF', hash: 'SHA-256', salt: utf8(vault.accountId), info: utf8('loom.web.local-cache.v1'),
    }, base, { name: 'AES-GCM', length: 256 }, false, ['encrypt', 'decrypt']);
  } finally { bytes.fill(0); }
}

export class PrivateCache {
  private key?: Promise<CryptoKey>;
  private writes = Promise.resolve();
  constructor(private store: LoomBrowserStore, private vault: StoredVault, private active: () => boolean) {}

  async read<T>(field: Field): Promise<T | null> {
    const id = field + ':' + this.vault.accountId;
    const row = await this.store.kvGet<Row | T>(id);
    if (row === null) return null;
    // Before 0.8.4 these records were arrays or address-indexed objects.
    if (!(typeof row === 'object' && 'format' in row)) {
      await this.write(field, row);
      return row as T;
    }
    const record = row as Row;
    if (record.format !== 'loom-local-v1') throw Error('Unsupported local cache format');
    const key = await (this.key ??= localKey(this.vault));
    const clear = new Uint8Array(await crypto.subtle.decrypt(
      {name:'AES-GCM', iv:record.iv, additionalData:utf8(id)}, key, record.body,
    ));
    try { return JSON.parse(fromUtf8(clear)); } finally { clear.fill(0); }
  }

  write(field: Field, value: unknown) {
    const id = field + ':' + this.vault.accountId;
    const snapshot = JSON.stringify(value);
    const task = this.writes.then(async () => {
      if (!this.active()) return;
      const key = await (this.key ??= localKey(this.vault));
      const iv = randomBytes(12);
      const body = await crypto.subtle.encrypt({name:'AES-GCM', iv, additionalData:utf8(id)}, key, utf8(snapshot));
      if (this.active()) await this.store.kvSet(id, {format:'loom-local-v1', iv, body} satisfies Row);
    });
    this.writes = task.catch(() => {});
    return task;
  }
}
