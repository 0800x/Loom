/**
 * Browser implementation of Loom's production client wire protocols.
 *
 * Protocol sources of truth (Loom repository):
 * - packages/loom_crypto_bridge/lib/src/identity_core.dart
 * - packages/loom_crypto_bridge/lib/src/device_security_core.dart
 * - packages/loom_crypto_bridge/lib/src/relay_sealing.dart
 * - packages/loom_crypto_bridge/lib/src/direct_message_codec.dart
 * - packages/loom_crypto_bridge/lib/src/self_message_codec.dart
 * - packages/loom_crypto_bridge/lib/src/device_link_codec.dart
 * - packages/loom_protocol/lib/src/device_request_proof.dart
 * - apps/loom/lib/features/messaging/application/encrypted_media.dart
 * - apps/loom/lib/features/messaging/application/message_content.dart
 */
import { ed25519, x25519 } from '@noble/curves/ed25519';
import { sha256 } from '@noble/hashes/sha256';
import { hkdf } from '@noble/hashes/hkdf';
import { entropyToMnemonic, mnemonicToEntropy } from '@scure/bip39';
import { wordlist } from '@scure/bip39/wordlists/english';
import {
  concatBytes, formatFingerprint, fromBase64, fromBase64Url, fromUtf8,
  randomBytes, toBase64, toBase64Url, toHex, utf8,
} from './encoding';

export const DIRECT_PROTOCOL = 'Loom-Direct-v1';
export const SELF_PROTOCOL = 'loom-self-message-v1';
export const CONTENT_PREFIX = '\u2063loom.content.v1:';
export const DEVICE_LINK_PROTOCOL = 'loom-device-link-v2';
export const DEVICE_LINK_QR_PREFIX = 'loom-device-link:';

export interface IdentityPublic {
  identityId: string;
  publicKey: string;
  fingerprint: string;
}

export interface IdentityMaterial {
  entropy: Uint8Array<ArrayBuffer>;
  publicKey: Uint8Array<ArrayBuffer>;
  identity: IdentityPublic;
}

export interface DeviceKeyMaterial {
  signingSeed: Uint8Array<ArrayBuffer>;
  signingPublicKey: string;
  agreementSecret: Uint8Array<ArrayBuffer>;
  agreementPublicKey: string;
}

export interface DeviceBundle {
  bundleVersion: 1;
  identityId: string;
  deviceId: string;
  deviceName: string;
  signingPublicKey: string;
  agreementPublicKey: string;
  createdAt: string;
  capabilities: string[];
  fingerprint: string;
  deviceSignature: string;
  identitySignature: string;
}

export interface SealedPayload {
  version: 1;
  ephemeralPublicKey: string;
  nonce: string;
  ciphertext: string;
  mac: string;
}

export interface MessageContentDocument {
  text: string;
  reply?: { clientId: string; text: string; sender: string };
  attachment?: Record<string, unknown>;
  location?: { lat: number; lon: number; at?: number };
  control?: Record<string, unknown>;
  forwarded?: boolean;
}

export interface DeviceLinkQr {
  homeNode: string;
  linkId: string;
  token: string;
  encryptionSecret: string;
}

function compareCodeUnits(a: string, b: string): number {
  return a < b ? -1 : a > b ? 1 : 0;
}

export function deriveIdentityFromEntropy(entropy: Uint8Array): IdentityMaterial {
  if (entropy.length !== 32) throw new Error('Loom Identity v1 requires 32-byte recovery entropy');
  const entropyCopy = new Uint8Array(entropy);
  const publicKey = ed25519.getPublicKey(entropyCopy);
  const digest = sha256(publicKey);
  return {
    entropy: entropyCopy,
    publicKey: new Uint8Array(publicKey),
    identity: {
      identityId: `chn:${toBase64Url(digest)}`,
      publicKey: toBase64(publicKey),
      fingerprint: formatFingerprint(digest),
    },
  };
}

export function createNewIdentity(): { material: IdentityMaterial; mnemonic: string; words: string[] } {
  const entropy = randomBytes(32);
  const mnemonic = entropyToMnemonic(entropy, wordlist);
  return { material: deriveIdentityFromEntropy(entropy), mnemonic, words: mnemonic.split(' ') };
}

export function identityFromMnemonic(input: string | string[]): IdentityMaterial {
  const words = (Array.isArray(input) ? input.join(' ') : input).trim().toLowerCase().split(/\s+/).filter(Boolean);
  if (words.length !== 24) throw new Error('Recovery requires exactly 24 words');
  let entropy: Uint8Array;
  try {
    entropy = mnemonicToEntropy(words.join(' '), wordlist);
  } catch {
    throw new Error('Recovery phrase checksum or word is invalid');
  }
  return deriveIdentityFromEntropy(entropy);
}

export function mnemonicForEntropy(entropy: Uint8Array): string {
  if (entropy.length !== 32) throw new Error('Invalid recovery entropy');
  return entropyToMnemonic(entropy, wordlist);
}

export function createDeviceKeyMaterial(): DeviceKeyMaterial {
  const signingSeed = randomBytes(32);
  const agreementSecret = randomBytes(32);
  return {
    signingSeed,
    signingPublicKey: toBase64(ed25519.getPublicKey(signingSeed)),
    agreementSecret,
    agreementPublicKey: toBase64(x25519.getPublicKey(agreementSecret)),
  };
}

export function deviceBundleCanonicalBytes(bundle: Omit<DeviceBundle, 'fingerprint' | 'deviceSignature' | 'identitySignature'> | DeviceBundle): Uint8Array<ArrayBuffer> {
  return utf8(JSON.stringify({
    bundleVersion: 1,
    identityId: bundle.identityId,
    deviceId: bundle.deviceId,
    deviceName: bundle.deviceName,
    signingPublicKey: bundle.signingPublicKey,
    agreementPublicKey: bundle.agreementPublicKey,
    createdAt: bundle.createdAt,
    capabilities: [...bundle.capabilities].sort(),
  }));
}

export function createDeviceBundle(input: {
  identityEntropy: Uint8Array;
  identityId: string;
  deviceId: string;
  deviceName: string;
  device: DeviceKeyMaterial;
}): DeviceBundle {
  const unsigned = {
    bundleVersion: 1 as const,
    identityId: input.identityId,
    deviceId: input.deviceId,
    deviceName: input.deviceName,
    signingPublicKey: input.device.signingPublicKey,
    agreementPublicKey: input.device.agreementPublicKey,
    createdAt: new Date().toISOString(),
    capabilities: ['signing-ed25519', 'agreement-x25519', 'loom-call-audio-v1', 'loom-call-video-v1'],
  };
  const canonical = deviceBundleCanonicalBytes(unsigned);
  return {
    ...unsigned,
    fingerprint: formatFingerprint(sha256(canonical)),
    deviceSignature: toBase64(ed25519.sign(canonical, input.device.signingSeed)),
    identitySignature: toBase64(ed25519.sign(canonical, new Uint8Array(input.identityEntropy))),
  };
}

function canonicalBase64Length(value: string, expected: number): Uint8Array {
  if (!/^[A-Za-z0-9+/]+={0,2}$/.test(value)) throw new Error('invalid_device_bundle');
  const bytes = fromBase64(value);
  if (bytes.length !== expected || toBase64(bytes) !== value) throw new Error('invalid_device_bundle');
  return bytes;
}

export function verifyIdentityPublic(identity: IdentityPublic): void {
  const raw = canonicalBase64Length(identity.publicKey, 32);
  const digest = sha256(raw);
  if (identity.identityId !== `chn:${toBase64Url(digest)}` || identity.fingerprint.toUpperCase() !== formatFingerprint(digest)) {
    throw new Error('Invalid Loom identity key binding');
  }
}

export function verifyDeviceBundle(bundle: DeviceBundle, expectedIdentityId?: string, identityPublicKeyBase64?: string): DeviceBundle {
  if (!bundle || bundle.bundleVersion !== 1) throw new Error('unsupported_device_bundle_version');
  const identityId = expectedIdentityId ?? bundle.identityId;
  if (bundle.identityId !== identityId) throw new Error('device_bundle_identity_mismatch');
  const signingPub = canonicalBase64Length(bundle.signingPublicKey, 32);
  canonicalBase64Length(bundle.agreementPublicKey, 32);
  const deviceSig = canonicalBase64Length(bundle.deviceSignature, 64);
  const identitySig = canonicalBase64Length(bundle.identitySignature, 64);
  if (!bundle.capabilities.includes('signing-ed25519') || !bundle.capabilities.includes('agreement-x25519')) {
    throw new Error('invalid_device_bundle');
  }
  const canonical = deviceBundleCanonicalBytes(bundle);
  if (formatFingerprint(sha256(canonical)) !== bundle.fingerprint.toUpperCase()) {
    throw new Error('invalid_device_bundle_fingerprint');
  }
  if (!ed25519.verify(deviceSig, canonical, signingPub)) throw new Error('invalid_device_bundle_signature');
  if (identityPublicKeyBase64) {
    const identityPub = canonicalBase64Length(identityPublicKeyBase64, 32);
    if (!ed25519.verify(identitySig, canonical, identityPub)) throw new Error('invalid_device_identity_signature');
  }
  return bundle;
}

export function sha256Hex(data: Uint8Array | string): string {
  return toHex(sha256(typeof data === 'string' ? utf8(data) : data));
}

export async function deviceProofHeaders(input: {
  deviceId: string;
  signingSeed: Uint8Array;
  method: string;
  target: string; // path + query, exactly as sent
  credential: string; // access or refresh token
  body?: Uint8Array | string;
  bodySha256Hex?: string;
}): Promise<Record<string, string>> {
  const bodyBytes = input.body == null ? new Uint8Array(0) : typeof input.body === 'string' ? utf8(input.body) : input.body;
  const bodySha256 = (input.bodySha256Hex ?? sha256Hex(bodyBytes)).toLowerCase();
  const timestampMs = String(Date.now());
  const nonce = toBase64Url(randomBytes(24));
  const credentialSha256 = sha256Hex(utf8(input.credential));
  const canonical = [
    'Loom-Device-Request-v1', input.method.toUpperCase(), input.target,
    bodySha256, timestampMs, nonce, input.deviceId, credentialSha256,
  ].join('\n');
  const signature = ed25519.sign(utf8(canonical), new Uint8Array(input.signingSeed));
  return {
    'X-Loom-Device-Id': input.deviceId,
    'X-Loom-Request-Timestamp': timestampMs,
    'X-Loom-Request-Nonce': nonce,
    'X-Loom-Content-SHA256': bodySha256,
    'X-Loom-Request-Signature': toBase64(signature),
  };
}

async function aesGcmEncrypt(key: Uint8Array, plaintext: Uint8Array, aad: Uint8Array, nonce: Uint8Array<ArrayBuffer> = randomBytes(12)) {
  const subtleKey = await crypto.subtle.importKey('raw', new Uint8Array(key), 'AES-GCM', false, ['encrypt']);
  const result = new Uint8Array(await crypto.subtle.encrypt(
    { name: 'AES-GCM', iv: new Uint8Array(nonce), additionalData: new Uint8Array(aad), tagLength: 128 },
    subtleKey, new Uint8Array(plaintext),
  ));
  return { nonce: new Uint8Array(nonce), ciphertext: result.slice(0, result.length - 16), mac: result.slice(result.length - 16) };
}

async function aesGcmDecrypt(key: Uint8Array, nonce: Uint8Array, ciphertext: Uint8Array, mac: Uint8Array, aad: Uint8Array): Promise<Uint8Array<ArrayBuffer>> {
  if (nonce.length !== 12 || mac.length !== 16) throw new Error('Invalid AES-GCM envelope length');
  const subtleKey = await crypto.subtle.importKey('raw', new Uint8Array(key), 'AES-GCM', false, ['decrypt']);
  const result = await crypto.subtle.decrypt(
    { name: 'AES-GCM', iv: new Uint8Array(nonce), additionalData: new Uint8Array(aad), tagLength: 128 },
    subtleKey, new Uint8Array(concatBytes(ciphertext, mac)),
  );
  return new Uint8Array(result);
}

export async function sealRelay(plaintext: Uint8Array, recipientAgreementPublicKeyBase64: string, associatedData: Uint8Array): Promise<SealedPayload> {
  const recipientPub = fromBase64(recipientAgreementPublicKeyBase64);
  if (recipientPub.length !== 32) throw new Error('Invalid recipient X25519 public key');
  const ephemeralSecret = randomBytes(32);
  const ephemeralPublic = x25519.getPublicKey(ephemeralSecret);
  const shared = x25519.getSharedSecret(ephemeralSecret, recipientPub);
  const derived = hkdf(sha256, shared, utf8('Loom-Relay-Seal-v1'), associatedData, 32);
  const box = await aesGcmEncrypt(derived, plaintext, associatedData);
  return {
    version: 1,
    ephemeralPublicKey: toBase64(ephemeralPublic),
    nonce: toBase64(box.nonce),
    ciphertext: toBase64(box.ciphertext),
    mac: toBase64(box.mac),
  };
}

export async function openRelay(payload: SealedPayload, agreementSecret: Uint8Array, associatedData: Uint8Array): Promise<Uint8Array<ArrayBuffer>> {
  if (payload.version !== 1) throw new Error('Unsupported relay sealed payload');
  const ephemeralPublic = fromBase64(payload.ephemeralPublicKey);
  if (ephemeralPublic.length !== 32) throw new Error('Invalid ephemeral public key');
  const shared = x25519.getSharedSecret(new Uint8Array(agreementSecret), ephemeralPublic);
  const derived = hkdf(sha256, shared, utf8('Loom-Relay-Seal-v1'), associatedData, 32);
  return aesGcmDecrypt(derived, fromBase64(payload.nonce), fromBase64(payload.ciphertext), fromBase64(payload.mac), associatedData);
}

export function conversationBinding(senderIdentityId: string, recipientIdentityIds: string[]): string {
  const identities = [...new Set([senderIdentityId, ...recipientIdentityIds])].sort(compareCodeUnits);
  if (identities.length !== 2 || identities.some((item) => !item || item.length > 512)) {
    throw new Error('Direct message must bind exactly two long-term identities');
  }
  return `Loom-Direct-Participants-v1|${identities.join('|')}`;
}

function directAssociatedData(binding: string, senderAddress: string, senderIdentityId: string, senderDeviceId: string, recipientIdentityId: string, recipientDeviceId: string): Uint8Array<ArrayBuffer> {
  return utf8(`Loom-Direct-Box-v1\n${binding}\n${senderAddress}\n${senderIdentityId}\n${senderDeviceId}\n${recipientIdentityId}\n${recipientDeviceId}`);
}

function unsignedDirectMap(input: {
  senderAddress: string; senderIdentityId: string; senderDeviceId: string;
  conversationId: string; replyToMessageId?: string | null;
  boxes: Array<{ identityId: string; deviceId: string; sealed: SealedPayload }>;
}) {
  return {
    v: 1 as const,
    protocol: DIRECT_PROTOCOL,
    senderAddress: input.senderAddress,
    senderIdentityId: input.senderIdentityId,
    senderDeviceId: input.senderDeviceId,
    conversationId: input.conversationId,
    ...(input.replyToMessageId != null ? { replyToMessageId: input.replyToMessageId } : {}),
    boxes: input.boxes.map((box) => ({
      identityId: box.identityId,
      deviceId: box.deviceId,
      sealed: {
        version: 1 as const,
        ephemeralPublicKey: box.sealed.ephemeralPublicKey,
        nonce: box.sealed.nonce,
        ciphertext: box.sealed.ciphertext,
        mac: box.sealed.mac,
      },
    })),
  };
}

export async function encryptDirectEnvelope(input: {
  plaintext: string;
  senderAddress: string;
  senderIdentityId: string;
  senderDeviceId: string;
  senderSigningSeed: Uint8Array;
  recipientDevices: DeviceBundle[];
  replyToMessageId?: string | null;
}): Promise<string> {
  const text = input.plaintext.trim();
  if (!text) throw new Error('Direct message plaintext cannot be empty');
  const clear = utf8(JSON.stringify({
    v: 1, kind: 'text', text,
    ...(input.replyToMessageId != null ? { replyToMessageId: input.replyToMessageId } : {}),
  }));
  if (clear.length > 64 * 1024) throw new Error('Direct message exceeds 64 KiB limit');

  const unique = new Map<string, DeviceBundle>();
  for (const device of input.recipientDevices) unique.set(`${device.identityId}\u0000${device.deviceId}`, device);
  const devices = [...unique.values()].sort((a, b) => compareCodeUnits(a.identityId, b.identityId) || compareCodeUnits(a.deviceId, b.deviceId));
  if (devices.length < 1 || devices.length > 128) throw new Error('Direct message requires 1..128 recipient devices');
  const binding = conversationBinding(input.senderIdentityId, devices.map((d) => d.identityId));

  const boxes: Array<{ identityId: string; deviceId: string; sealed: SealedPayload }> = [];
  for (const device of devices) {
    const aad = directAssociatedData(binding, input.senderAddress, input.senderIdentityId, input.senderDeviceId, device.identityId, device.deviceId);
    boxes.push({ identityId: device.identityId, deviceId: device.deviceId, sealed: await sealRelay(clear, device.agreementPublicKey, aad) });
  }
  const unsigned = unsignedDirectMap({
    senderAddress: input.senderAddress, senderIdentityId: input.senderIdentityId,
    senderDeviceId: input.senderDeviceId, conversationId: binding,
    replyToMessageId: input.replyToMessageId ?? null, boxes,
  });
  const signature = toBase64(ed25519.sign(utf8(JSON.stringify(unsigned)), new Uint8Array(input.senderSigningSeed)));
  const encoded = JSON.stringify({ ...unsigned, signature });
  if (utf8(encoded).length > 1024 * 1024) throw new Error('Direct message envelope exceeds Node limit');
  return encoded;
}

export function inspectDirectEnvelope(envelope: string): { senderIdentityId: string; senderDeviceId: string; conversationId: string; replyToMessageId: string | null } {
  if (!envelope || utf8(envelope).length > 1024 * 1024) throw new Error('Invalid direct-message envelope size');
  const decoded = JSON.parse(envelope) as Record<string, unknown>;
  if (!decoded || typeof decoded !== 'object' || decoded.v !== 1 || decoded.protocol !== DIRECT_PROTOCOL) {
    throw new Error('Unsupported direct-message envelope');
  }
  if (typeof decoded.senderIdentityId !== 'string' || typeof decoded.senderDeviceId !== 'string' || typeof decoded.conversationId !== 'string') {
    throw new Error('Malformed direct-message envelope');
  }
  return {
    senderIdentityId: decoded.senderIdentityId,
    senderDeviceId: decoded.senderDeviceId,
    conversationId: decoded.conversationId,
    replyToMessageId: typeof decoded.replyToMessageId === 'string' ? decoded.replyToMessageId : null,
  };
}

export async function decryptDirectEnvelope(input: {
  envelope: string;
  expectedSenderAddress: string;
  expectedReplyToMessageId?: string | null;
  localIdentityId: string;
  localDeviceId: string;
  agreementSecret: Uint8Array;
  historicalDevices?: Array<{ deviceId: string; agreementSecret: Uint8Array }>;
  senderSigningPublicKeyBase64: string;
}): Promise<{ text: string; replyToMessageId: string | null }> {
  const parsed = JSON.parse(input.envelope) as Record<string, unknown> & {
    boxes?: Array<{ identityId: string; deviceId: string; sealed: SealedPayload }>;
    signature?: string;
    senderAddress?: string;
    senderIdentityId?: string;
    senderDeviceId?: string;
    conversationId?: string;
    replyToMessageId?: string | null;
  };
  if (!parsed || parsed.v !== 1 || parsed.protocol !== DIRECT_PROTOCOL || !Array.isArray(parsed.boxes) || typeof parsed.signature !== 'string') {
    throw new Error('Unsupported direct-message envelope');
  }
  if (String(parsed.senderAddress).toLowerCase() !== input.expectedSenderAddress.toLowerCase()) {
    throw new Error('Direct message routing metadata mismatch');
  }
  if (input.expectedReplyToMessageId !== undefined && (parsed.replyToMessageId ?? null) !== input.expectedReplyToMessageId) {
    throw new Error('Direct message reply metadata mismatch');
  }
  if (typeof parsed.senderIdentityId !== 'string' || typeof parsed.senderDeviceId !== 'string' || typeof parsed.senderAddress !== 'string' || typeof parsed.conversationId !== 'string') {
    throw new Error('Malformed direct-message envelope');
  }
  const boxes = [...parsed.boxes].sort((a, b) => compareCodeUnits(a.identityId, b.identityId) || compareCodeUnits(a.deviceId, b.deviceId));
  const expectedBinding = conversationBinding(parsed.senderIdentityId!, boxes.map((b) => b.identityId));
  if (parsed.conversationId !== expectedBinding) throw new Error('Direct message participant binding mismatch');

  const unsigned = unsignedDirectMap({
    senderAddress: String(parsed.senderAddress), senderIdentityId: String(parsed.senderIdentityId),
    senderDeviceId: String(parsed.senderDeviceId), conversationId: String(parsed.conversationId),
    replyToMessageId: parsed.replyToMessageId ?? null, boxes,
  });
  const valid = ed25519.verify(fromBase64(String(parsed.signature)), utf8(JSON.stringify(unsigned)), fromBase64(input.senderSigningPublicKeyBase64));
  if (!valid) throw new Error('Invalid direct-message sender signature');

  let targetBox = boxes.filter((b) => b.identityId === input.localIdentityId && b.deviceId === input.localDeviceId);
  let openSecret: Uint8Array = input.agreementSecret;
  if (targetBox.length !== 1 && input.historicalDevices?.length) {
    for (const historical of input.historicalDevices) {
      const candidates = boxes.filter((b) => b.identityId === input.localIdentityId && b.deviceId === historical.deviceId);
      if (candidates.length === 1) {
        targetBox = candidates;
        openSecret = historical.agreementSecret;
        break;
      }
    }
  }
  if (targetBox.length !== 1) throw new Error('Direct message is not encrypted for this device');
  const aad = directAssociatedData(String(parsed.conversationId), String(parsed.senderAddress), String(parsed.senderIdentityId), String(parsed.senderDeviceId), input.localIdentityId, targetBox[0].deviceId);
  const clear = await openRelay(targetBox[0].sealed, openSecret, aad);
  const decoded = JSON.parse(fromUtf8(clear)) as { v?: number; kind?: string; text?: string; replyToMessageId?: string | null };
  if (decoded?.v !== 1 || decoded.kind !== 'text' || typeof decoded.text !== 'string' || !decoded.text || (decoded.replyToMessageId ?? null) !== (parsed.replyToMessageId ?? null)) {
    throw new Error('Malformed direct-message plaintext');
  }
  return { text: decoded.text, replyToMessageId: parsed.replyToMessageId ?? null };
}

function selfMessageKeyMaterial(entropy: Uint8Array, identityId: string, conversationId: string) {
  if (!identityId || !conversationId) throw new Error('Identity and conversation identifiers are required');
  const aad = utf8(`${SELF_PROTOCOL}\n${identityId}\n${conversationId}`);
  const key = hkdf(sha256, new Uint8Array(entropy), utf8('Loom-Self-Message-KDF-v1'), aad, 32);
  return { key, aad };
}

export async function encryptSelfEnvelope(input: { entropy: Uint8Array; identityId: string; conversationId: string; plaintext: string }): Promise<string> {
  const clear = utf8(input.plaintext);
  if (!clear.length || clear.length > 128 * 1024) throw new Error('Saved Message size must be 1..128 KiB');
  const { key, aad } = selfMessageKeyMaterial(input.entropy, input.identityId, input.conversationId);
  const box = await aesGcmEncrypt(key, clear, aad);
  return JSON.stringify({ v: 1, nonce: toBase64(box.nonce), ciphertext: toBase64(box.ciphertext), mac: toBase64(box.mac) });
}

export async function decryptSelfEnvelope(input: { entropy: Uint8Array; identityId: string; conversationId: string; envelope: string }): Promise<string> {
  const decoded = JSON.parse(input.envelope) as { v?: number; nonce?: string; ciphertext?: string; mac?: string };
  if (decoded?.v !== 1 || !decoded.nonce || !decoded.ciphertext || !decoded.mac) throw new Error('Unsupported Saved Message envelope');
  const { key, aad } = selfMessageKeyMaterial(input.entropy, input.identityId, input.conversationId);
  const clear = await aesGcmDecrypt(key, fromBase64(decoded.nonce), fromBase64(decoded.ciphertext), fromBase64(decoded.mac), aad);
  return fromUtf8(clear);
}

export function encodeMessageContent(document: MessageContentDocument): string {
  return `${CONTENT_PREFIX}${JSON.stringify({
    v: 1,
    text: document.text,
    ...(document.reply ? { reply: document.reply } : {}),
    ...(document.attachment ? { attachment: document.attachment } : {}),
    ...(document.location ? { location: document.location } : {}),
    ...(document.control ? { control: document.control } : {}),
    ...(document.forwarded ? { forwarded: true } : {}),
  })}`;
}

export function decodeMessageContent(value: string): MessageContentDocument {
  if (!value.startsWith(CONTENT_PREFIX)) return { text: value };
  const data = JSON.parse(value.slice(CONTENT_PREFIX.length)) as Record<string, unknown>;
  if (!data || data.v !== 1 || typeof data.text !== 'string') throw new Error('Invalid encrypted message content');
  return {
    text: data.text,
    ...(data.reply && typeof data.reply === 'object' ? { reply: data.reply as MessageContentDocument['reply'] } : {}),
    ...(data.attachment && typeof data.attachment === 'object' ? { attachment: data.attachment as Record<string, unknown> } : {}),
    ...(data.location && typeof data.location === 'object' ? { location: data.location as { lat: number; lon: number; at?: number } } : {}),
    ...(data.control && typeof data.control === 'object' ? { control: data.control as Record<string, unknown> } : {}),
    ...(data.forwarded === true ? { forwarded: true } : {}),
  };
}

export async function encryptMediaBytes(clear: Uint8Array): Promise<{ bytes: Uint8Array<ArrayBuffer>; key: string }> {
  if (!clear.length || clear.length > 128 * 1024 * 1024) throw new Error('Media size outside supported limit');
  const key = randomBytes(32);
  const box = await aesGcmEncrypt(key, clear, utf8('loom.media.v1'));
  return { bytes: concatBytes(box.nonce, box.ciphertext, box.mac), key: toBase64Url(key) + '=' };
}

export async function decryptMediaBytes(encrypted: Uint8Array, encodedKey: string, expectedBytes: number): Promise<Uint8Array<ArrayBuffer>> {
  // Flutter 0.8.6 and earlier used Dart's padded base64UrlEncode.
  // Limit compatibility to exactly one 32-byte media key, leaving token
  // and identity decoders strict.
  if (!/^[A-Za-z0-9_-]{43}=?$/.test(encodedKey)) throw new Error('Invalid attachment key');
  const canonical = encodedKey.replace(/=$/, '');
  const key = fromBase64Url(canonical);
  if (toBase64Url(key) !== canonical) throw new Error('Invalid attachment key');
  if (key.length !== 32 || !Number.isSafeInteger(expectedBytes) || expectedBytes < 1 || expectedBytes > 128 * 1024 * 1024 || encrypted.length !== expectedBytes + 28) {
    throw new Error('Invalid encrypted media size');
  }
  return aesGcmDecrypt(key, encrypted.slice(0, 12), encrypted.slice(12, encrypted.length - 16), encrypted.slice(encrypted.length - 16), utf8('loom.media.v1'));
}

export async function deviceLinkTokenHash(token: string): Promise<string> {
  return sha256Hex(utf8(token));
}

function linkMaterial(encryptionSecret: string, linkId: string, identityId: string, sourceDeviceId: string) {
  const secret = fromBase64Url(encryptionSecret);
  if (secret.length !== 32) throw new Error('Invalid device-link encryption secret');
  const aad = utf8(`${DEVICE_LINK_PROTOCOL}\n${linkId}\n${identityId}\n${sourceDeviceId}`);
  const key = hkdf(sha256, secret, utf8('Loom-Device-Link-KDF-v2'), aad, 32);
  return { key, aad };
}

export function parseDeviceLinkQr(value: string): DeviceLinkQr {
  const trimmed = value.trim();
  const raw = trimmed.startsWith(DEVICE_LINK_QR_PREFIX)
    ? JSON.parse(fromUtf8(fromBase64Url(trimmed.slice(DEVICE_LINK_QR_PREFIX.length)))) as Record<string, unknown>
    : JSON.parse(trimmed) as Record<string, unknown>;
  if (!raw || raw.v !== 2 || raw.protocol !== DEVICE_LINK_PROTOCOL ||
      typeof raw.homeNode !== 'string' || !raw.homeNode || typeof raw.linkId !== 'string' ||
      typeof raw.token !== 'string' || typeof raw.encryptionSecret !== 'string') {
    throw new Error('Invalid Loom device-link QR code');
  }
  if (!/^dl_[A-Za-z0-9_-]{20,80}$/.test(raw.linkId)) throw new Error('Invalid device-link id');
  if (fromBase64Url(raw.token).length !== 32 || fromBase64Url(raw.encryptionSecret).length !== 32 || raw.token === raw.encryptionSecret) {
    throw new Error('Invalid device-link secrets');
  }
  return { homeNode: raw.homeNode.toLowerCase(), linkId: raw.linkId, token: raw.token, encryptionSecret: raw.encryptionSecret };
}

export function formatDeviceLinkQr(input: DeviceLinkQr): string {
  return `${DEVICE_LINK_QR_PREFIX}${toBase64Url(utf8(JSON.stringify({
    v: 2, protocol: DEVICE_LINK_PROTOCOL, homeNode: input.homeNode.toLowerCase(),
    linkId: input.linkId, token: input.token, encryptionSecret: input.encryptionSecret,
  })))}`;
}

export async function openDeviceLinkPackage(input: {
  envelope: string; linkId: string; encryptionSecret: string; expectedIdentityId: string; sourceDeviceId: string;
}): Promise<{ recoveryEntropy: Uint8Array<ArrayBuffer>; sourceAgreementSecret: Uint8Array<ArrayBuffer> }> {
  if (utf8(input.envelope).length > 96 * 1024) throw new Error('Device-link envelope too large');
  const decoded = JSON.parse(input.envelope) as { v?: number; protocol?: string; nonce?: string; ciphertext?: string; mac?: string };
  if (decoded?.v !== 2 || decoded.protocol !== DEVICE_LINK_PROTOCOL || !decoded.nonce || !decoded.ciphertext || !decoded.mac) {
    throw new Error('Unsupported device-link envelope');
  }
  const { key, aad } = linkMaterial(input.encryptionSecret, input.linkId, input.expectedIdentityId, input.sourceDeviceId);
  const clear = await aesGcmDecrypt(key, fromBase64(decoded.nonce), fromBase64(decoded.ciphertext), fromBase64(decoded.mac), aad);
  const payload = JSON.parse(fromUtf8(clear)) as { v?: number; identityId?: string; sourceDeviceId?: string; recoveryEntropy?: string; sourceAgreementSecret?: string };
  if (payload?.v !== 2 || payload.identityId !== input.expectedIdentityId || payload.sourceDeviceId !== input.sourceDeviceId || !payload.recoveryEntropy || !payload.sourceAgreementSecret) {
    throw new Error('Device-link identity binding mismatch');
  }
  const recoveryEntropy = fromBase64(payload.recoveryEntropy);
  const sourceAgreementSecret = fromBase64(payload.sourceAgreementSecret);
  if (recoveryEntropy.length !== 32 || sourceAgreementSecret.length !== 32) throw new Error('Invalid device-link key material');
  return { recoveryEntropy, sourceAgreementSecret };
}

export async function sealDeviceLinkPackage(input: {
  linkId: string; encryptionSecret: string; identityId: string; sourceDeviceId: string;
  recoveryEntropy: Uint8Array; sourceAgreementSecret: Uint8Array;
}): Promise<string> {
  if (input.recoveryEntropy.length !== 32 || input.sourceAgreementSecret.length !== 32) throw new Error('Invalid link secrets');
  const { key, aad } = linkMaterial(input.encryptionSecret, input.linkId, input.identityId, input.sourceDeviceId);
  const clear = utf8(JSON.stringify({
    v: 2, identityId: input.identityId, sourceDeviceId: input.sourceDeviceId,
    recoveryEntropy: toBase64(input.recoveryEntropy), sourceAgreementSecret: toBase64(input.sourceAgreementSecret),
    createdAt: new Date().toISOString(),
  }));
  const box = await aesGcmEncrypt(key, clear, aad);
  return JSON.stringify({ v: 2, protocol: DEVICE_LINK_PROTOCOL, nonce: toBase64(box.nonce), ciphertext: toBase64(box.ciphertext), mac: toBase64(box.mac) });
}

export function createDeviceLinkIds(): { linkId: string; token: string; encryptionSecret: string } {
  return { linkId: `dl_${toBase64Url(randomBytes(18))}`, token: toBase64Url(randomBytes(32)), encryptionSecret: toBase64Url(randomBytes(32)) };
}

export async function verifyNodeChallenge(base64PublicKey: string, challenge: string, signatureBase64: string): Promise<boolean> {
  try {
    return ed25519.verify(fromBase64(signatureBase64), utf8(`loom-node-challenge-v1\n${challenge}`), fromBase64(base64PublicKey));
  } catch {
    return false;
  }
}
