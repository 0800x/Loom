import { expect, it } from 'vitest';
import { PrivateCache } from '../src/lib/loom/privateCache';
import { MemoryStore, type StoredVault } from '../src/lib/loom/storage';
import { randomBytes, toBase64 } from '../src/lib/loom/encoding';

const vault = {accountId:'alice', identityEntropy:toBase64(randomBytes(32))} as StoredVault;

it('migrates existing contacts on read and restores large lists after reopening', async () => {
  const store = new MemoryStore();
  const data = Array.from({length:4000},(_,i) => ({address:'bob'+i, displayName:'نام آزمایشی'}));
  await store.kvSet('contacts:alice',data);
  expect(await new PrivateCache(store,vault,()=>true).read('contacts')).toEqual(data);
  const row = await store.kvGet<{body:ArrayBuffer}>('contacts:alice');
  expect(row?.body).toBeInstanceOf(ArrayBuffer);
  expect(new TextDecoder().decode(row!.body)).not.toContain('bob3999');
  expect(await new PrivateCache(store,vault,()=>true).read('contacts')).toEqual(data);
});

it('preserves write order and rejects swapped records and a different identity',async()=>{
  const store = new MemoryStore();
  const cache = new PrivateCache(store,vault,()=>true);
  await Promise.all([cache.write('names',{a:'Alice'}),cache.write('names',{b:'Bob'})]);
  expect(await cache.read('names')).toEqual({b:'Bob'});
  await store.kvSet('pins:alice',await store.kvGet('names:alice'));
  await expect(cache.read('pins')).rejects.toThrow();
  const other = new PrivateCache(store,{...vault,identityEntropy:toBase64(randomBytes(32))},()=>true);
  await expect(other.read('names')).rejects.toThrow();
});

it('never recreates data after logout',async()=>{
  const store = new MemoryStore();
  let active = true;
  const cache = new PrivateCache(store,vault,()=>active);
  const pending = cache.write('bundles',[]);
  active = false;
  await pending;
  expect(await store.kvGet('bundles:alice')).toBeNull();
});

it('retains the winning edit when another tab migrates first', async () => {
  const store = new MemoryStore();
  const writer = new PrivateCache(store, vault, () => true);
  await store.kvSet('names:alice', { legacy: 'old' });
  const replace = store.replaceLegacyJson.bind(store);
  store.replaceLegacyJson = async (...args) => {
    await writer.write('names', { current: 'new' });
    return replace(...args);
  };
  const reader = new PrivateCache(store, vault, () => true);
  expect(await reader.read('names')).toEqual({ current: 'new' });
  expect(await writer.read('names')).toEqual({ current: 'new' });
});

it('does not resurrect a row wiped while encryption was pending', async () => {
  const store = new MemoryStore();
  await store.kvSet('contacts:alice', [{ address: 'old' }]);
  const replace = store.replaceLegacyJson.bind(store);
  store.replaceLegacyJson = async (...args) => {
    await store.kvDelete('contacts:alice');
    return replace(...args);
  };
  expect(await new PrivateCache(store, vault, () => true).read('contacts')).toBeNull();
  expect(await store.kvGet('contacts:alice')).toBeNull();
});

it('wipes device journals and recent emoji only for the departing device and account', async () => {
  const store = new MemoryStore();
  await store.setVault({...vault, deviceId:'phone'});
  for (const key of ['mls1:phone','mls1:tablet','emojiRecent:alice','emojiRecent:bob'])
    await store.kvSet(key, 'value');
  await expect(store.wipeAccount('alice','tablet')).rejects.toThrow('Session changed');
  expect(await store.kvGet('mls1:tablet')).toBe('value');
  await store.wipeAccount('alice','phone');
  expect(await store.getVault()).toBeNull();
  expect(await store.kvGet('mls1:phone')).toBeNull();
  expect(await store.kvGet('emojiRecent:alice')).toBeNull();
  expect(await store.kvGet('mls1:tablet')).toBe('value');
  expect(await store.kvGet('emojiRecent:bob')).toBe('value');
});

it('refresh updates only the current vault and cannot recreate a wiped session', async () => {
  const store = new MemoryStore();
  const old = { ...vault, deviceId: 'original', refreshToken: 'first', username: 'before' };
  const tokens = { accessToken: 'new', refreshToken: 'second', accessTokenExpiresAtMs: 42 };
  await store.setVault({ ...old, username: 'after' });
  await store.updateVaultTokens(old, tokens);
  expect(await store.getVault()).toEqual({ ...old, username: 'after', ...tokens });
  await expect(store.updateVaultTokens(old, tokens)).rejects.toThrow('Session changed');
  await store.wipeAccount(old.accountId, old.deviceId);
  await expect(store.updateVaultTokens(old, tokens)).rejects.toThrow('Session changed');
  expect(await store.getVault()).toBeNull();
  const replacement = { ...old, deviceId: 'replacement' };
  await store.setVault(replacement);
  await expect(store.updateVaultTokens(old, tokens)).rejects.toThrow('Session changed');
  expect(await store.getVault()).toEqual(replacement);
});
