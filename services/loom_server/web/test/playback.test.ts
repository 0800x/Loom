import { afterEach, expect, it, vi } from 'vitest';
import { bookmark, nextIndex, shuffledOrder } from '../src/lib/loom/playback';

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
  vi.stubGlobal('sessionStorage', { getItem: store.get.bind(store), setItem: store.set.bind(store) });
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

it('does not require session storage', () => {
  const a = bookmark('slot', 'song');
  expect(a.read()).toBe(0);
  expect(() => a.save(5, 20)).not.toThrow();
});
