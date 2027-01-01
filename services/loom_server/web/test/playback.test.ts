import { afterEach, expect, it, vi } from 'vitest';
import { queueMetadata, bookmark, nextIndex, shuffledOrder, playNextOrder, withoutTrack, clearMusicHistory } from '../src/lib/loom/playback';

afterEach(() => vi.unstubAllGlobals());

it('plays every shuffled track once with reversible previous/next navigation', () => {
  const order = shuffledOrder(8, 3);
  expect(order[0]).toBe(3);
  expect([...order].sort()).toEqual([0,1,2,3,4,5,6,7]);
  expect(nextIndex(order, order[2], -1, false, 'none')).toBe(order[1]);
  expect(nextIndex(order, order[1], 1, true, 'none')).toBe(order[2]);
  expect(nextIndex(order, order[7], 1, true, 'none')).toBeUndefined();
  expect(nextIndex(order, order[7], 1, true, 'all')).toBe(3);
  expect(nextIndex(order, order[7], 1, true, 'one')).toBe(order[7]);
  expect(nextIndex(order, order[7], 1, false, 'one')).toBe(3);
});

it('bounds music history per account and clears completed tracks', () => {
  const store = new Map<string,string>();
  vi.stubGlobal('localStorage', { getItem: store.get.bind(store), setItem: store.set.bind(store) });
  const a = bookmark('account-personal', 'private-message');
  a.save(12.45, 80);
  expect(bookmark('account-personal', 'private-message').read()).toBe(12.45);
  expect(bookmark('account-work', 'private-message').read()).toBe(0);
  expect(JSON.stringify([...store])).not.toMatch(/account-personal|private-message/);
  a.save(80, 80);
  expect(a.read()).toBe(0);
  a.save(10, 80);
  for (let i = 0; i < 30; i++) bookmark('account-personal', String(i)).save(5, 15);
  expect(a.read()).toBe(0);
});

it('does not require browser storage', () => {
  const a = bookmark('slot', 'song');
  expect(a.read()).toBe(0);
  expect(() => a.save(5, 20)).not.toThrow();
});

it('moves an earlier item after the current song and reindexes a shuffled removal', () => {
  const sequence = [4, 1, 3, 0, 2];
  const moved = playNextOrder(sequence, 3, 4);
  expect(moved).toEqual([1, 3, 4, 0, 2]);
  expect(playNextOrder(moved, 3, 3)).toBe(moved);
  expect(withoutTrack(moved, 1)).toEqual([2, 3, 0, 1]);
  expect(sequence).toEqual([4, 1, 3, 0, 2]);
});

it('keeps session-only playback in memory and wipes only the requested account', () => {
  const store = new Map<string,string>();
  vi.stubGlobal('localStorage', {
    getItem: store.get.bind(store), setItem: store.set.bind(store), removeItem: store.delete.bind(store),
  });
  const memory = new Map<string,string>();
  bookmark('A','music').save(11,100);
  bookmark('B','music').save(20,100);
  const transient = bookmark('A','music',memory);
  expect(transient.read()).toBe(0);
  transient.save(32,100);
  expect(bookmark('A','music',memory).read()).toBe(32);
  expect(bookmark('A','music').read()).toBe(11);
  clearMusicHistory('A');
  expect(bookmark('A','music').read()).toBe(0);
  expect(bookmark('B','music').read()).toBe(20);
});

it('repairs malformed playback history on the next save', () => {
  let data = 'broken';
  vi.stubGlobal('localStorage', { getItem: () => data, setItem: (_:string,v:string) => {data=v;} });
  const entry = bookmark('A','music');
  expect(entry.read()).toBe(0);
  entry.save(8,100);
  expect(entry.read()).toBe(8);
});

it('bounds playlist artwork, retains revisited covers and revokes each retired URL', () => {
  const revokeObjectURL = vi.fn();
  vi.stubGlobal('URL', { revokeObjectURL });
  const cache = queueMetadata();
  for (let i = 0; i < 12; i++) {
    cache.remember(String(i), { title: String(i), artist: 'A', cover: 'blob:' + i });
  }
  cache.remember('0', cache.get('0')!);
  cache.remember('12', { title: '12', artist: 'A' });
  expect(cache.get('1')).toBeUndefined();
  expect(revokeObjectURL).toHaveBeenCalledExactlyOnceWith('blob:1');
  cache.retain(new Set(['0']));
  expect(cache.get('0')?.cover).toBe('blob:0');
  cache.remove('0');
  cache.retain(new Set());
  expect(revokeObjectURL).toHaveBeenCalledTimes(12);
  expect(new Set(revokeObjectURL.mock.calls.flat()).size).toBe(12);
});
