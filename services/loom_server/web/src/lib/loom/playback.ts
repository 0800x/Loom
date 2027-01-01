import { sha256 } from '@noble/hashes/sha256';
import { bytesToHex } from '@noble/hashes/utils';

// Keep the currently playing track first, then play each other item once.
// Previous/next move along this same order until shuffle is disabled.
export function shuffledOrder(size: number, active: number) {
  const rest = Array.from({ length: size }, (_, i) => i).filter(i => i !== active);
  for (let i = rest.length - 1; i > 0; i--) {
    const j = Math.floor(Math.random() * (i + 1));
    [rest[i], rest[j]] = [rest[j], rest[i]];
  }
  return [active, ...rest];
}

export type RepeatMode = 'none' | 'all' | 'one';
export function nextIndex(order: number[], index: number, delta: number, ended: boolean, repeat: RepeatMode) {
  if (!order.length) return undefined;
  if (ended && repeat === 'one') return index;
  const next = order.indexOf(index) + delta;
  if (ended && next >= order.length && repeat === 'none') return undefined;
  return order[(next + order.length) % order.length];
}

// Move only the requested item. The remaining shuffled sequence keeps its order.
export function playNextOrder(order: number[], active: number, picked: number) {
  if (picked === active || !order.includes(active) || !order.includes(picked)) return order;
  const next = order.filter(i => i !== picked);
  next.splice(next.indexOf(active) + 1, 0, picked);
  return next;
}

export function withoutTrack(order: number[], removed: number) {
  return order.filter(i => i !== removed).map(i => i > removed ? i - 1 : i);
}

const digest = (id: string) => bytesToHex(sha256(id)).slice(0, 32);
const scopeFor = (account: string) => 'loom.music.' + digest(account);

export function clearMusicHistory(account: string) {
  try { localStorage.removeItem(scopeFor(account)); } catch { /* Storage may be disabled. */ }
}

// Account-scoped, bounded resume history for music only. Store neither message
// identifiers nor metadata. Resume survives a new tab and browser restarts.
export function bookmark(account: string, track: string, memory?: Map<string, string>) {
  const scope = scopeFor(account);
  const id = digest(account + ':' + track);
  function entries(): [string, number][] {
    const raw = memory ? memory.get(scope) : localStorage.getItem(scope);
    let data: unknown;
    try { data = JSON.parse(raw || '[]'); } catch { return []; }
    return Array.isArray(data) ? data.filter(v => Array.isArray(v) && typeof v[0] === 'string'
      && Number.isFinite(v[1]) && v[1] > 0) : [];
  }
  return {
    read() {
      try { return entries().find(([k]) => k === id)?.[1] ?? 0; } catch { return 0; }
    },
    save(position: number, duration: number) {
      if (!Number.isFinite(position) || !Number.isFinite(duration) || duration <= 0) return;
      try {
        const data = entries().filter(([k]) => k !== id);
        if (position >= 1 && position < duration - 1) data.unshift([id, position]);
        const encoded = JSON.stringify(data.slice(0, 30));
        if (memory) memory.set(scope, encoded);
        else localStorage.setItem(scope, encoded);
      } catch { /* A storage policy must never block playback. */ }
    },
  };
}

export type MusicTags = { title: string; artist: string; album?: string; cover?: string };

// Only keep artwork for recently played items in the current queue. Never
// prefetch encrypted attachments just to populate the playlist.
export function queueMetadata() {
  const entries = new Map<string, MusicTags>();
  function remove(id: string) {
    const cover = entries.get(id)?.cover;
    if (cover) URL.revokeObjectURL(cover);
    entries.delete(id);
  }
  return {
    remove,
    retain(ids: Set<string>) {
      for (const id of entries.keys()) if (!ids.has(id)) remove(id);
    },
    get(id: string) { return entries.get(id); },
    remember(id: string, tags: MusicTags) {
      if (entries.get(id)?.cover !== tags.cover) remove(id);
      entries.delete(id);
      entries.set(id, tags);
      if (entries.size > 12) remove(entries.keys().next().value!);
    },
  };
}

export async function albumThumbnail(pictures: import('music-metadata').IPicture[] = []) {
  const usable = pictures.filter(p => p.data.length < 5_000_000 && /^image\/(jpeg|png|webp)$/.test(p.format));
  const picture = usable.find(p => /front/i.test(p.type || '')) ?? usable[0];
  if (!picture) return;
  const blob = new Blob([new Uint8Array(picture.data)], { type: picture.format });
  const image = await createImageBitmap(blob);
  try {
    const canvas = document.createElement('canvas');
    const scale = Math.min(1, 512 / Math.max(image.width, image.height));
    canvas.width = Math.max(1, Math.round(image.width * scale));
    canvas.height = Math.max(1, Math.round(image.height * scale));
    const ctx = canvas.getContext('2d');
    if (!ctx) return;
    ctx.drawImage(image, 0, 0, canvas.width, canvas.height);
    return await new Promise<Blob | null>(resolve => canvas.toBlob(resolve, 'image/webp', 0.9));
  } finally {
    image.close();
  }
}
