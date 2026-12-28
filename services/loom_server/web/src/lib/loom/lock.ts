import type { StoredVault } from './storage';

export type Locked = {
  accountId: string;
  salt: Uint8Array<ArrayBuffer>;
  iv: Uint8Array<ArrayBuffer>;
  sealed: ArrayBuffer;
};
type Key = { salt: Locked['salt']; key: CryptoKey };
const encoder = new TextEncoder();
export async function derive(code: string, salt = crypto.getRandomValues(new Uint8Array(16))): Promise<Key> {
  const base = await crypto.subtle.importKey('raw', encoder.encode(code), 'PBKDF2', false, ['deriveKey']);
  return {
    salt,
    key: await crypto.subtle.deriveKey(
      { name: 'PBKDF2', hash: 'SHA-256', salt, iterations: 600000 },
      base,
      { name: 'AES-GCM', length: 256 },
      false,
      ['encrypt', 'decrypt'],
    ),
  };
}
const params = (id: string, iv: Locked['iv']) => ({
  name: 'AES-GCM',
  iv,
  additionalData: encoder.encode('loom.web.vault.1/' + id),
});
export async function seal(row: StoredVault, { salt, key }: Key): Promise<Locked> {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  return {
    accountId: row.accountId,
    salt,
    iv,
    sealed: await crypto.subtle.encrypt(params(row.accountId, iv), key, encoder.encode(JSON.stringify(row))),
  };
}
export async function open(row: Locked, { key }: Key): Promise<StoredVault> {
  const bytes = await crypto.subtle.decrypt(params(row.accountId, row.iv), key, row.sealed);
  return JSON.parse(new TextDecoder().decode(bytes));
}
