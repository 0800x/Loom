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

// Account-scoped, bounded resume history for music only. Store neither message
// identifiers nor metadata. Session storage expires when the tab closes.
export function bookmark(account: string, track: string) {
  const digest = (id: string) => bytesToHex(sha256(id)).slice(0, 32);
  const scope = 'loom.music.' + digest(account);
  const id = digest(account + ':' + track);
  function entries(): [string, number][] {
    const data = JSON.parse(sessionStorage.getItem(scope) || '[]');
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
        sessionStorage.setItem(scope, JSON.stringify(data.slice(0, 30)));
      } catch { /* A storage policy must never block playback. */ }
    },
  };
}
