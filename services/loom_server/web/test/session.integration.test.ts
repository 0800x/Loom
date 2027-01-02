import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createServer as createNetServer } from 'node:net';
import { LoomNodeServer } from '../../src/bootstrap/server.ts';
import type { LoomNodeConfig } from '../../src/config/config.ts';
import { LoomSession, type VisibleMessage } from '../src/lib/loom/session';
import { MemoryStore } from '../src/lib/loom/storage';
import fixture from './fixtures/media-interop.json';
import { fromBase64 } from '../src/lib/loom/encoding';
import { decryptMediaBytes } from '../src/lib/loom/crypto';

async function freePort(): Promise<number> {
  return new Promise((resolve, reject) => {
    const srv = createNetServer();
    srv.once('error', reject);
    srv.listen(0, '127.0.0.1', () => {
      const address = srv.address();
      const port = typeof address === 'object' && address ? address.port : 0;
      srv.close(() => resolve(port));
    });
  });
}

async function waitFor(predicate: () => boolean, timeoutMs = 15_000, label = 'condition'): Promise<void> {
  const deadline = Date.now() + timeoutMs;
  while (Date.now() < deadline) {
    if (predicate()) return;
    await new Promise((r) => setTimeout(r, 120));
  }
  throw new Error(`Timed out waiting for ${label}`);
}

describe('LoomSession end-to-end against a real LoomNodeServer', () => {
  let dir: string;
  let node: LoomNodeServer;
  let base: string;
  let domain: string;
  const sessions: LoomSession[] = [];

  function makeSession(): LoomSession {
    const session = new LoomSession(new MemoryStore());
    session.api.baseUrl = base;
    sessions.push(session);
    return session;
  }

  beforeAll(async () => {
    dir = mkdtempSync(join(tmpdir(), 'loom-web-e2e-'));
    const port = await freePort();
    domain = `localhost:${port}`;
    const config: LoomNodeConfig = {
      schemaVersion: 1, mode: 'easy', listenHost: '127.0.0.1', listenPort: port,
      publicDomain: domain, publicBaseUrl: `http://${domain}`,
      dataDirectory: join(dir, 'data'), attachmentsDirectory: join(dir, 'attachments'),
      registrationPolicy: 'open', federationMode: 'disabled', networkJurisdiction: 'Test',
      operatorName: 'Loom Web Integration Node', adminToken: 'test-admin-token-012345678901234567890123456789',
      maxAttachmentBytes: 10 * 1024 * 1024, maxRequestBytes: 8 * 1024 * 1024, webEnabled: true,
    };
    node = new LoomNodeServer(config);
    await node.listen();
    base = `http://127.0.0.1:${port}`;
  }, 30_000);

  afterAll(async () => {
    for (const session of sessions) await session.logout(true).catch(() => {});
    await node?.close().catch(() => {});
    rmSync(dir, { recursive: true, force: true });
  }, 30_000);

  it('registers users, syncs E2EE DMs over realtime WebSockets, media, controls, device-link and recovery', async () => {
    const alice = makeSession();
    const bob = makeSession();
    await alice.init();
    await bob.init();
    expect(alice.nodeVerified).toBe(true);

    const aMat = await alice.prepareRegistration('alice_web', 'Alice Web', 'correct horse battery 1');
    const aliceMnemonic = aMat.mnemonic;
    await alice.completeRegistration({
      username: 'alice_web', displayName: 'Alice Web', password: 'correct horse battery 1',
      material: aMat.material, mnemonic: aMat.mnemonic, remember: true,
    });
    expect(alice.phase).toBe('ready');

    const bMat = await bob.prepareRegistration('bob_web', 'Bob Web', 'correct horse battery 2');
    await bob.completeRegistration({
      username: 'bob_web', displayName: 'Bob Web', password: 'correct horse battery 2',
      material: bMat.material, mnemonic: bMat.mnemonic, remember: true,
    });
    expect(bob.phase).toBe('ready');

    // Open encrypted direct chats from both sides (different server conversation row IDs).
    await bob.openChatWith('@alice_web');
    await alice.openChatWith('@bob_web');
    const aConv = alice.activeConversationId!;
    const bConv = bob.activeConversationId!;
    expect(aConv).not.toBe(bConv);
    await waitFor(() => alice.syncStatus === "realtime", 10000, "Connected for typing");
    await alice.sendTyping(aConv);
    await waitFor(() => bob.isTypingIn(bConv), 5000, "Ephemeral typing arrives");
    expect(alice.isTypingIn(aConv)).toBe(false);
    expect(alice.outboxCount).toBe(0);

    await alice.sendText(aConv, 'hello Bob — real Loom E2EE from Web');
    await waitFor(() => bob.visibleMessages(bConv).some((m) => m.content.text === 'hello Bob — real Loom E2EE from Web'), 15_000, 'Bob decrypts DM');
    expect(bob.isTypingIn(bConv)).toBe(false);

    // Raw stored sync payload on Bob must be ciphertext, never plaintext.
    const rawEvents = await bob.store.getEvents(bob.vault!.accountId);
    expect(JSON.stringify(rawEvents)).not.toContain('hello Bob — real Loom E2EE');

    const bobIncoming = bob.visibleMessages(bConv).find((m) => m.content.text === 'hello Bob — real Loom E2EE from Web')!;
    await bob.sendText(bConv, 'reply from Bob ✓', bobIncoming);
    await waitFor(() => alice.visibleMessages(aConv).some((m) => m.content.text === 'reply from Bob ✓'), 15_000, 'Alice decrypts reply');

    // Edit and reaction fold compatibly (type=system, clientId targets).
    const aliceMsgOnAlice = alice.visibleMessages(aConv).find((m) => m.content.text === 'hello Bob — real Loom E2EE from Web')!;
    await alice.editMessage(aliceMsgOnAlice, 'edited hello from Alice');
    await waitFor(() => bob.visibleMessages(bConv).some((m) => m.content.text === 'edited hello from Alice' && m.edited), 15_000, 'Bob sees edit');
    const bobEdited = bob.visibleMessages(bConv).find((m) => m.content.text === 'edited hello from Alice')!;
    await bob.reactToMessage(bobEdited, '👍');
    await waitFor(() => {
      const m = alice.visibleMessages(aConv).find((item) => item.clientId === aliceMsgOnAlice.clientId);
      return m?.reactions.some((r) => r.emoji === '👍' && r.count === 1);
    }, 15_000, 'Alice sees reaction');

    // Encrypted attachment upload, content document, download and decrypt.
    const payloadText = 'cross-client encrypted attachment bytes';
    const file = new File([new TextEncoder().encode(payloadText)], 'notes.txt', { type: 'text/plain' });
    await alice.sendFile(aConv, file, 'Attached file caption');
    await waitFor(() => bob.visibleMessages(bConv).some((m) => m.content.attachment), 20_000, 'Bob receives attachment descriptor');
    const mediaMsg = bob.visibleMessages(bConv).find((m) => m.content.attachment)!;
    const media = mediaMsg.content.attachment as { url: string; key: string; bytes: number; name?: string };
    expect(media.name).toBe('notes.txt');
    expect(media.key).toMatch(/^[A-Za-z0-9_-]{43}=$/);
    expect(new URL(media.url).host).toBe(domain);
    const attId = media.url.split('/').pop()!;
    const encryptedDownload = await bob.api.downloadAttachment(attId);
    const decrypted = await decryptMediaBytes(encryptedDownload, media.key, media.bytes);
    expect(new TextDecoder().decode(decrypted)).toBe(payloadText);

    // Independent AES-GCM ciphertext using the deployed Flutter padded key.
    // Upload/download the exact bytes through the real Node, then decrypt
    // without modifying the attachment or asking the Node for its key.
    const nativeCiphertext = fromBase64(fixture.encrypted.replace(/-/g, '+').replace(/_/g, '/'));
    const nativePlaintext = fromBase64(fixture.clear.replace(/-/g, '+').replace(/_/g, '/'));
    const nativeReceipt = await alice.api.uploadEncryptedAttachment({
      conversationId: aConv, encryptedBytes: nativeCiphertext,
      contentType: 'application/octet-stream',
    });
    const nativeDownload = await bob.api.downloadAttachment(nativeReceipt.attachmentId);
    expect(nativeDownload).toEqual(nativeCiphertext);
    expect(await decryptMediaBytes(nativeDownload, fixture.paddedKey, nativePlaintext.length)).toEqual(nativePlaintext);

    // Bob sends a Saved Message so linked/recovered devices with same entropy can read it.
    await bob.openSavedMessages();
    const bSelf = bob.activeConversationId!;
    await bob.sendText(bSelf, 'Bob private saved secret');
    await waitFor(() => bob.visibleMessages(bSelf).some((m) => m.content.text === 'Bob private saved secret'), 10_000, 'Bob self message');

    // Device linking via Loom v2 QR package (exact loom-device-link-v2 protocol).
    const invitation = await bob.createLinkInvitation();
    expect(invitation.qrDataUrl.startsWith('data:image/png;base64,')).toBe(true);
    const linkedBrowser = makeSession();
    await linkedBrowser.init();
    await linkedBrowser.loginWithDeviceLink({ username: 'bob_web', password: 'correct horse battery 2', qrPayload: invitation.qrText, remember: true });
    expect(linkedBrowser.vault?.identityId).toBe(bob.vault?.identityId);
    expect(linkedBrowser.vault?.deviceId).not.toBe(bob.vault?.deviceId);
    await linkedBrowser.openSavedMessages();
    await waitFor(() => linkedBrowser.visibleMessages(linkedBrowser.activeConversationId!).some((m) => m.content.text === 'Bob private saved secret'), 15_000, 'Linked browser opens self messages');

    // New incoming DM from Alice reaches BOTH Bob's original session and newly linked browser (all active devices boxed).
    await linkedBrowser.openChatWith('@alice_web');
    const linkedBobConv = linkedBrowser.activeConversationId!;
    await alice.sendText(aConv, 'message to all active Bob devices');
    await waitFor(() => bob.visibleMessages(bConv).some((m) => m.content.text === 'message to all active Bob devices'), 15_000, 'Original Bob device receives');
    await waitFor(() => linkedBrowser.visibleMessages(linkedBobConv).some((m) => m.content.text === 'message to all active Bob devices'), 15_000, 'Linked browser receives');

    // Recovery with Alice's 24 words derives the exact long-term identity.
    const recoveredAlice = makeSession();
    await recoveredAlice.init();
    await recoveredAlice.loginWithRecovery({ username: 'alice_web', password: 'correct horse battery 1', mnemonic: aliceMnemonic, remember: false });
    expect(recoveredAlice.vault?.identityId).toBe(alice.vault?.identityId);
    await recoveredAlice.openSavedMessages();
    expect(recoveredAlice.activeConversationId).toBeTruthy();

    // Wrong recovery words must fail closed and not overwrite account binding.
    const wrong = await makeSession().prepareRegistration('wronguser', 'Wrong User', 'some password 12345');
    const badLogin = makeSession();
    await badLogin.init();
    await expect(badLogin.loginWithRecovery({ username: 'alice_web', password: 'correct horse battery 1', mnemonic: wrong.mnemonic, remember: false })).rejects.toThrow(/different Loom identity/);

    // Group messaging is explicitly rejected rather than silently falling back to an incompatible protocol.
    alice.conversations.push({ id: 'group-test-1', kind: 'group', title: 'MLS Group', peerAddress: null, unreadCount: 0, isMuted: false, isPinned: false, updatedOrder: 0 } as never);
    await expect(alice.sendText('group-test-1', 'test')).rejects.toThrow(/MLS group/);
  }, 120_000);
});
