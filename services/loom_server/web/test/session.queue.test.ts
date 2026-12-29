import { afterEach, expect, it, vi } from 'vitest';
import { LoomSession } from '../src/lib/loom/session';
import { MemoryStore, type StoredVault } from '../src/lib/loom/storage';

function setup() {
  const session = new LoomSession(new MemoryStore());
  session.vault = { accountId:'alice', address:'alice:local' } as StoredVault;
  session.activeConversationId = 'c';
  const state = session as any;
  state.wsOpen = true;
  state.buildEnvelope = vi.fn(async () => ({ ciphertext:'opaque',protocolVersion:'direct' }));
  const send = vi.spyOn(session.api,'sendOpaqueMessage').mockImplementation(async ({clientId}) => ({
    messageId:'server-' + clientId, clientId, serverOrder:1, createdAt:new Date().toISOString(),
  }));
  return { session, state, send };
}

afterEach(() => { vi.clearAllTimers(); vi.useRealTimers(); });

it('renders before encryption, preserves FIFO and retains accepted bubbles until sync', async () => {
  vi.useFakeTimers();
  const {session,state,send} = setup();
  const gate = Promise.withResolvers<{ciphertext:string,protocolVersion:string}>();
  state.buildEnvelope.mockReturnValueOnce(gate.promise);
  const a = session.sendText('c','first');
  const b = session.sendText('c','second');
  const messages = () => session.visibleMessages('c');
  expect(messages().map(m=>m.content.text)).toEqual(['first','second']);
  expect(messages().every(m=>m.pending)).toBe(true);
  expect(await session.store.kvGet('outbox:alice')).toBeNull();
  const ids = messages().map(m=>m.clientId);
  gate.resolve({ciphertext:'opaque',protocolVersion:'direct'});
  await Promise.all([a,b]);
  await session.flushOutbox();
  expect(send.mock.calls.map(([m])=>m.clientId)).toEqual(ids);
  expect(messages().map(m=>m.clientId)).toEqual(ids);
  expect(messages().every(m=>!m.pending && m.delivery==='sent')).toBe(true);
});

it('drops stale typing after navigation and does not throttle an offline attempt',async () => {
  const {session,state,send} = setup();
  state.wsOpen = false;
  await session.sendTyping('c');
  state.wsOpen = true;
  const attempt = session.sendTyping('c');
  await session.selectConversation(null);
  await attempt;
  expect(state.buildEnvelope).toHaveBeenCalledOnce();
  expect(send).not.toHaveBeenCalled();
});

it('removes a failed preview and does not poison subsequent submissions',async () => {
  vi.useFakeTimers();
  const {session,state,send} = setup();
  state.buildEnvelope.mockRejectedValueOnce(new Error('missing keys'));
  await expect(session.sendText('c','a')).rejects.toThrow('missing keys');
  expect(session.visibleMessages('c')).toEqual([]);
  await session.sendText('c','b');
  await session.flushOutbox();
  expect(send).toHaveBeenCalledOnce();
});

it('retries the same encrypted id after a transient failure without persisting plaintext',async () => {
  vi.useFakeTimers();
  const {session,send} = setup();
  send.mockRejectedValueOnce(new Error('offline'));
  await session.sendText('c','sensitive');
  await vi.advanceTimersByTimeAsync(1);
  expect(JSON.stringify(await session.store.kvGet('outbox:alice'))).not.toContain('sensitive');
  expect(session.visibleMessages('c')[0].delivery).toBe('queued');
  await vi.advanceTimersByTimeAsync(1100);
  expect(send).toHaveBeenCalledTimes(2);
  expect(send.mock.calls[0][0]).toEqual(send.mock.calls[1][0]);
  expect(session.outboxCount).toBe(0);
});

it('yields after 100 pages and continues on a later tick',async () => {
  vi.useFakeTimers();
  const {session} = setup();
  session.phase='ready';
  const sync = vi.spyOn(session.api,'sync').mockImplementation(async () => ({
    events:[],nextCursor:'next',hasMore:sync.mock.calls.length<=100,
  }));
  vi.spyOn(session.api,'listConversations').mockResolvedValue([]);
  await session.syncNow();
  expect(sync).toHaveBeenCalledTimes(100);
  await vi.advanceTimersByTimeAsync(110);
  expect(sync).toHaveBeenCalledTimes(101);
});
