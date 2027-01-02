import { describe, expect, it } from 'vitest';
import { readFileSync } from 'node:fs';
import { ed25519 } from '@noble/curves/ed25519';
import { sha256 } from '@noble/hashes/sha256';
import {
  CONTENT_PREFIX, createDeviceBundle, createDeviceKeyMaterial, createDeviceLinkIds, createNewIdentity,
  createDeviceLinkIds as makeLinkIds, decodeMessageContent, decryptDirectEnvelope, decryptMediaBytes,
  decryptSelfEnvelope, deriveIdentityFromEntropy, deviceBundleCanonicalBytes, deviceLinkTokenHash,
  deviceProofHeaders, encodeMessageContent, encryptDirectEnvelope, encryptMediaBytes, encryptSelfEnvelope,
  formatDeviceLinkQr, identityFromMnemonic, openDeviceLinkPackage, openRelay, sealDeviceLinkPackage,
  verifyDeviceBundle, verifyIdentityPublic, verifyNodeChallenge, type DeviceBundle,
} from '../src/lib/loom/crypto';
import { concatBytes, fromBase64, fromBase64Url, toBase64, utf8 } from './helpers-test';
import vectors from './fixtures/protocol-vectors.json';

describe('Loom protocol compatibility (independent Python vectors)', () => {
  it('verifies Python-generated identity and device bundles including microsecond ISO timestamps', () => {
    verifyIdentityPublic(vectors.alice);
    verifyDeviceBundle(vectors.alice.bundle as DeviceBundle, vectors.alice.identityId, vectors.alice.publicKey);
    verifyDeviceBundle(vectors.bob.bundle as DeviceBundle, vectors.bob.identityId, vectors.bob.publicKey);
    expect(vectors.bob.bundle.createdAt).toBe('2026-09-04T00:00:00.123456Z');
  });

  it('decrypts Python-generated Loom-Direct-v1 envelopes and rejects tampering', async () => {
    const input = {
      envelope: vectors.direct.envelope,
      expectedSenderAddress: vectors.direct.expectedSenderAddress,
      localIdentityId: vectors.bob.identityId,
      localDeviceId: vectors.bob.bundle.deviceId,
      agreementSecret: fromBase64(vectors.bob.agreeSeed),
      senderSigningPublicKeyBase64: vectors.alice.signingPublicKey,
    };
    const opened = await decryptDirectEnvelope(input);
    expect(opened).toEqual({ text: vectors.direct.expectedText, replyToMessageId: vectors.direct.expectedReplyToMessageId });

    await expect(decryptDirectEnvelope({ ...input, expectedSenderAddress: '@mallory:loom.test' })).rejects.toThrow();
    const parsed = JSON.parse(vectors.direct.envelope);
    parsed.signature = toBase64(new Uint8Array(64).fill(7));
    await expect(decryptDirectEnvelope({ ...input, envelope: JSON.stringify(parsed) })).rejects.toThrow(/signature/);
  });

  it('decrypts Python-generated Saved Messages and device-link v2 envelopes', async () => {
    const saved = await decryptSelfEnvelope({
      entropy: fromBase64(vectors.bob.entropy), identityId: vectors.self.identityId,
      conversationId: vectors.self.conversationId, envelope: vectors.self.envelope,
    });
    expect(saved).toBe(vectors.self.expectedText);

    const qr = parseAndFormatRoundTrip(vectors.deviceLink.qr);
    expect(qr.linkId).toBe('dl_fixedvector1234567890abcdef');
    const opened = await openDeviceLinkPackage({
      envelope: vectors.deviceLink.envelope, linkId: qr.linkId, encryptionSecret: qr.encryptionSecret,
      expectedIdentityId: vectors.bob.identityId, sourceDeviceId: vectors.deviceLink.expectedSourceDeviceId,
    });
    expect(toBase64(opened.recoveryEntropy)).toBe(vectors.bob.entropy);
    expect(toBase64(opened.sourceAgreementSecret)).toBe(vectors.bob.agreeSeed);
  });
});

function parseAndFormatRoundTrip(qr: string) {
  const parsed = parseQr(qr);
  return parsed;
}

import { parseDeviceLinkQr as parseQr } from '../src/lib/loom/crypto';

describe('Loom TypeScript round-trips and security checks', () => {
  it('generates and restores 24-word BIP39 identities deterministically', () => {
    const created = createNewIdentity();
    expect(created.words).toHaveLength(24);
    const restored = identityFromMnemonic(created.mnemonic.toUpperCase());
    expect(restored.identity).toEqual(created.material.identity);
    expect(identityFromMnemonic(createZeroMnemonic()).identity.publicKey).toBe(deriveIdentityFromEntropy(new Uint8Array(32)).identity.publicKey);
  });

  it('rejects invalid recovery checksums, unknown words and incomplete phrases', () => {
    // A random last-word replacement can produce another valid mnemonic.
    // This fixed, all-dictionary-word input has an invalid checksum.
    const badChecksum = Array<string>(24).fill('abandon');
    expect(() => identityFromMnemonic(badChecksum)).toThrow(/checksum/);
    const words = createZeroMnemonic().split(' ');
    expect(() => identityFromMnemonic(words.slice(1))).toThrow(/exactly 24/);
    words[0] = 'not-a-bip39-word';
    expect(() => identityFromMnemonic(words)).toThrow(/invalid/);
  });

  it('builds and verifies device bundles and detects identity/key changes', () => {
    const material = createNewIdentity().material;
    const device = createDeviceKeyMaterial();
    const bundle = createDeviceBundle({ identityEntropy: material.entropy, identityId: material.identity.identityId, deviceId: 'dev_test1', deviceName: 'Loom Web', device });
    expect(verifyDeviceBundle(bundle, material.identity.identityId, material.identity.publicKey)).toEqual(bundle);
    expect(() => verifyDeviceBundle({ ...bundle, deviceName: 'Tampered' }, material.identity.identityId, material.identity.publicKey)).toThrow();
  });

  it('round-trips direct envelopes to multiple devices across different server conversation rows', async () => {
    const a = createNewIdentity().material;
    const b = createNewIdentity().material;
    const a1 = createDeviceKeyMaterial(), a2 = createDeviceKeyMaterial();
    const b1 = createDeviceKeyMaterial(), b2 = createDeviceKeyMaterial();
    const ab1 = createDeviceBundle({ identityEntropy: a.entropy, identityId: a.identity.identityId, deviceId: 'dev_a1', deviceName: 'a1', device: a1 });
    const ab2 = createDeviceBundle({ identityEntropy: a.entropy, identityId: a.identity.identityId, deviceId: 'dev_a2', deviceName: 'a2', device: a2 });
    const bb1 = createDeviceBundle({ identityEntropy: b.entropy, identityId: b.identity.identityId, deviceId: 'dev_b1', deviceName: 'b1', device: b1 });
    const bb2 = createDeviceBundle({ identityEntropy: b.entropy, identityId: b.identity.identityId, deviceId: 'dev_b2', deviceName: 'b2', device: b2 });
    const content = encodeMessageContent({ text: 'مرحبا Loom 🌿', reply: { clientId: 'c-1', text: 'earlier', sender: '@bob:node' } });
    const env = await encryptDirectEnvelope({
      plaintext: content, senderAddress: '@alice:node', senderIdentityId: a.identity.identityId, senderDeviceId: ab1.deviceId,
      senderSigningSeed: a1.signingSeed, recipientDevices: [bb1, ab1, bb2, ab2], replyToMessageId: 'msg_earlier',
    });
    for (const [bundle, dev] of [[bb2, b2], [ab2, a2]] as const) {
      const opened = await decryptDirectEnvelope({
        envelope: env, expectedSenderAddress: '@alice:node', expectedReplyToMessageId: 'msg_earlier',
        localIdentityId: bundle.identityId, localDeviceId: bundle.deviceId,
        agreementSecret: dev.agreementSecret, senderSigningPublicKeyBase64: ab1.signingPublicKey,
      });
      const doc = decodeMessageContent(opened.text);
      expect(doc.text).toBe('مرحبا Loom 🌿');
      expect(doc.reply?.clientId).toBe('c-1');
      expect(opened.text.startsWith(CONTENT_PREFIX)).toBe(true);
    }
    // Envelope participant binding is derived from identity IDs, not server conversation row IDs.
    expect(env).not.toContain('conv-server-row-999');
  });

  it('round-trips self messages, media blobs, device-link packages and signed proofs', async () => {
    const id = createNewIdentity().material;
    const dev = createDeviceKeyMaterial();
    const bundle = createDeviceBundle({ identityEntropy: id.entropy, identityId: id.identity.identityId, deviceId: 'dev_self', deviceName: 'self', device: dev });
    const savedEnv = await encryptSelfEnvelope({ entropy: id.entropy, identityId: id.identity.identityId, conversationId: 'conv_s', plaintext: 'private note' });
    expect(await decryptSelfEnvelope({ entropy: id.entropy, identityId: id.identity.identityId, conversationId: 'conv_s', envelope: savedEnv })).toBe('private note');
    await expect(decryptSelfEnvelope({ entropy: id.entropy, identityId: id.identity.identityId, conversationId: 'conv_other', envelope: savedEnv })).rejects.toThrow();

    const clear = utf8('binary payload for attachment');
    const media = await encryptMediaBytes(clear);
    expect(media.bytes.length).toBe(clear.length + 28);
    expect(media.key).toMatch(/^[A-Za-z0-9_-]{43}=$/);
    expect(await decryptMediaBytes(media.bytes, media.key, clear.length)).toEqual(clear);

    const ids = createDeviceLinkIds();
    const sealed = await sealDeviceLinkPackage({
      linkId: ids.linkId, encryptionSecret: ids.encryptionSecret, identityId: id.identity.identityId, sourceDeviceId: 'dev_src',
      recoveryEntropy: id.entropy, sourceAgreementSecret: dev.agreementSecret,
    });
    const qr = formatDeviceLinkQr({ homeNode: 'loom.test:7483', linkId: ids.linkId, token: ids.token, encryptionSecret: ids.encryptionSecret });
    expect(qr.startsWith('loom-device-link:')).toBe(true);
    expect((await deviceLinkTokenHash(ids.token))).toMatch(/^[0-9a-f]{64}$/);
    const opened = await openDeviceLinkPackage({ envelope: sealed, linkId: ids.linkId, encryptionSecret: ids.encryptionSecret, expectedIdentityId: id.identity.identityId, sourceDeviceId: 'dev_src' });
    expect(toBase64(opened.recoveryEntropy)).toBe(toBase64(id.entropy));

    const body = '{"a":1}';
    const headers = await deviceProofHeaders({ deviceId: 'dev_self', signingSeed: dev.signingSeed, method: 'post', target: '/api/v1/messages?x=1', credential: 'token-123', body });
    expect(headers['X-Loom-Content-SHA256']).toMatch(/^[0-9a-f]{64}$/);
    const canonical = [
      'Loom-Device-Request-v1', 'POST', '/api/v1/messages?x=1', headers['X-Loom-Content-SHA256'],
      headers['X-Loom-Request-Timestamp'], headers['X-Loom-Request-Nonce'], 'dev_self',
      Buffer.from(sha256(utf8('token-123'))).toString('hex'),
    ].join('\n');
    expect(ed25519.verify(fromBase64(headers['X-Loom-Request-Signature']), utf8(canonical), fromBase64(bundle.signingPublicKey))).toBe(true);
  });
});

import { entropyToMnemonic } from '@scure/bip39';
import { wordlist } from '@scure/bip39/wordlists/english';
function createZeroMnemonic(): string { return entropyToMnemonic(new Uint8Array(32), wordlist); }

it('opens existing padded Flutter attachment keys and unpadded Web keys without weakening token validation', async () => {
  const vector = JSON.parse(readFileSync(new URL('./fixtures/media-interop.json', import.meta.url), 'utf8'));
  const encrypted = fromBase64Url(vector.encrypted.replace(/=+$/, ''));
  const clear = fromBase64Url(vector.clear.replace(/=+$/, ''));
  for (const key of [vector.paddedKey, vector.unpaddedKey]) {
    expect(await decryptMediaBytes(encrypted, key, clear.length)).toEqual(clear);
  }
  expect(() => fromBase64Url(vector.paddedKey)).toThrow('invalid_base64url');
  for (const invalid of [vector.paddedKey + '=', vector.unpaddedKey.slice(1), vector.unpaddedKey + 'A', vector.unpaddedKey + '\n']) {
    await expect(decryptMediaBytes(encrypted, invalid, clear.length)).rejects.toThrow();
  }
  const tampered = encrypted.slice();
  tampered[tampered.length - 1] ^= 1;
  await expect(decryptMediaBytes(tampered, vector.paddedKey, clear.length)).rejects.toThrow();
});
