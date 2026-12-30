import { decryptSelfEnvelope, encryptSelfEnvelope } from './crypto';
import { fromBase64 } from './encoding';
import type { LoomSession } from './session';

export type SavedGif = { id: string; media: Record<string, unknown> };
function context(session: LoomSession) {
  const vault = session.vault;
  if (!vault) throw Error('Session closed');
  const storage = 'savedGifs:' + vault.accountId;
  return {
    storage,
    vault,
    keys: {
      entropy: fromBase64(vault.identityEntropy),
      identityId: vault.identityId,
      conversationId: storage,
    },
  };
}

// Keep attachment keys sealed in the browser's account store. No GIF plaintext
// or external GIF provider is needed for saved items.
export async function savedGifs(session: LoomSession): Promise<SavedGif[]> {
  const { storage, vault, keys } = context(session);
  const envelope = await session.store.kvGet<string>(storage);
  if (!envelope) return [];
  const gifs = JSON.parse(await decryptSelfEnvelope({ ...keys, envelope }));
  if (session.vault !== vault) throw Error('Session closed');
  return gifs;
}

export async function toggleGif(session: LoomSession, gif: SavedGif) {
  const { storage, vault, keys } = context(session);
  const current = await savedGifs(session);
  const next = current.some((g) => g.id === gif.id)
    ? current.filter((g) => g.id !== gif.id)
    : [gif, ...current].slice(0, 40);
  const envelope = await encryptSelfEnvelope({ ...keys, plaintext: JSON.stringify(next) });
  if (session.vault !== vault) throw Error('Session closed');
  await session.store.kvSet(storage, envelope);
  window.dispatchEvent(new Event('loom-saved-gifs'));
}
