// Cross-language crypto producer: TypeScript browser crypto -> JSON for Python verification.
// Bundled and executed by scripts/verify-cross-language.py (not shipped to browsers).
import { writeFileSync } from 'node:fs';
import {
  createDeviceBundle, createDeviceKeyMaterial, createNewIdentity,
  deviceProofHeaders, encryptDirectEnvelope, encryptMediaBytes, encryptSelfEnvelope,
} from '../src/lib/loom/crypto';
import { toBase64 } from '../src/lib/loom/encoding';

import { readFileSync } from 'node:fs';
const fixture = JSON.parse(readFileSync(process.argv[2], 'utf8'));
const outPath = process.argv[3];
const id = createNewIdentity().material;
const dev = createDeviceKeyMaterial();
const deviceId = 'dev_ts_cross_check';
const bundle = createDeviceBundle({
  identityEntropy: id.entropy, identityId: id.identity.identityId,
  deviceId, deviceName: 'Cross-language TS', device: dev,
});
const directPlaintext = 'TS encrypts -> Python decrypts: Loom-Direct-v1 🌿';
const selfPlaintext = 'TS self-message verified by Python 🌿';
const mediaPlaintext = 'TS loom.media.v1 encrypted attachment verified by Python 🌿';
const proofBody = JSON.stringify({ hello: 'world', n: 42 });
const proofTarget = '/api/v1/messages?stream=messages&limit=10';

const directEnvelope = await encryptDirectEnvelope({
  plaintext: directPlaintext,
  senderAddress: '@ts_cross:loom.test',
  senderIdentityId: id.identity.identityId,
  senderDeviceId: deviceId,
  senderSigningSeed: dev.signingSeed,
  recipientDevices: [bundle, fixture.bob.bundle],
  replyToMessageId: null,
});
const selfEnvelope = await encryptSelfEnvelope({
  entropy: id.entropy, identityId: id.identity.identityId,
  conversationId: 'conv_self_cross', plaintext: selfPlaintext,
});
const media = await encryptMediaBytes(new TextEncoder().encode(mediaPlaintext));
const proof = await deviceProofHeaders({
  deviceId, signingSeed: dev.signingSeed, method: 'POST',
  target: proofTarget, credential: 'cross-language-access-token', body: proofBody,
});
const proofCanonical = [
  'Loom-Device-Request-v1', 'POST', proofTarget,
  proof['x-loom-content-sha256'],
  proof['x-loom-request-timestamp'], proof['x-loom-request-nonce'],
  deviceId,
].join('\n');

writeFileSync(outPath, JSON.stringify({
  identity: id.identity, entropy: toBase64(id.entropy), bundle,
  directEnvelope, directPlaintext, selfEnvelope, selfPlaintext,
  mediaBytes: toBase64(media.bytes), mediaKey: media.key, mediaPlaintext,
  proof, proofCanonical, proofBody, proofTarget, proofCredential: 'cross-language-access-token',
}, null, 2));
