import { expect, test } from 'vitest';
import { callRoster } from '../src/lib/loom/callRoster';

const a = { id: 'alice', accountId: 'A', deviceId: '1', state: 'connected' };
const b = { id: 'bob', accountId: 'B', deviceId: '2', state: 'connected' };
const other = { ...a, id: 'new', deviceId: '3' };

test('only accepts account and device pairs from the MLS epoch, once per account', () => {
  const accept = callRoster([a, b, other], 4);
  expect(accept(4, [a, b])).toBe(true);
  for (const p of [{ ...b, deviceId: 'unknown' }, { ...b, accountId: 'C' },
    { ...b, id: a.id }, { ...b, state: 'banned' }, other]) {
    expect(accept(5, [a, p])).toBe(false);
  }
  expect(accept(5, [{ ...other, id: a.id }, b])).toBe(false);
  expect(accept(5, [other, b])).toBe(true);
});

test('allows unchanged heartbeats and reconnects but rejects stale revisions', () => {
  const accept = callRoster([a, b], 2);
  expect(accept(1, [a])).toBe(false);
  expect(accept(3, [a, b])).toBe(true);
  expect(accept(3, [a, b])).toBe(true);
  expect(accept(4, [a, { ...b, state: 'joining' }])).toBe(true);
  expect(accept(5, [a, b])).toBe(true);
  expect(accept(6, [a])).toBe(true);
  expect(accept(5, [a, b])).toBe(false);
  expect(accept(NaN, [a])).toBe(false);
});
