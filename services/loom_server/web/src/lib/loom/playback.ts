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
