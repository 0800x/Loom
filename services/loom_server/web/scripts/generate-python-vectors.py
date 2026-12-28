#!/usr/bin/env python3
"""Independent Python implementation of Loom wire formats for cross-language test vectors.
Uses only the `cryptography` package, not the TypeScript implementation.
"""
import base64, hashlib, json, pathlib
from cryptography.hazmat.primitives.asymmetric import ed25519, x25519
from cryptography.hazmat.primitives.kdf.hkdf import HKDF
from cryptography.hazmat.primitives import hashes, serialization
from cryptography.hazmat.primitives.ciphers.aead import AESGCM

OUT = pathlib.Path(__file__).resolve().parents[1] / 'test' / 'fixtures' / 'protocol-vectors.json'
OUT.parent.mkdir(parents=True, exist_ok=True)

def b64(b): return base64.b64encode(b).decode()
def b64u(b): return base64.urlsafe_b64encode(b).decode().rstrip('=')
def compact(obj): return json.dumps(obj, separators=(',', ':'), ensure_ascii=False).encode('utf-8')
def fp(b): return ' '.join(hashlib.sha256(b).hexdigest().upper()[i:i+4] for i in range(0, 64, 4))
def hkdf32(shared, salt, info): return HKDF(algorithm=hashes.SHA256(), length=32, salt=salt, info=info).derive(shared)
def aes_box(key, nonce, clear, aad):
    res = AESGCM(key).encrypt(nonce, clear, aad)
    return nonce, res[:-16], res[-16:]

def make_party(entropy, sign_seed, agree_seed, name):
    ed_priv = ed25519.Ed25519PrivateKey.from_private_bytes(sign_seed)
    ed_pub = ed_priv.public_key().public_bytes(serialization.Encoding.Raw, serialization.PublicFormat.Raw)
    x_priv = x25519.X25519PrivateKey.from_private_bytes(agree_seed)
    x_pub = x_priv.public_key().public_bytes(serialization.Encoding.Raw, serialization.PublicFormat.Raw)
    id_priv = ed25519.Ed25519PrivateKey.from_private_bytes(entropy)
    id_pub = id_priv.public_key().public_bytes(serialization.Encoding.Raw, serialization.PublicFormat.Raw)
    identity_id = 'chn:' + b64u(hashlib.sha256(id_pub).digest())
    bundle_unsigned = {
        'bundleVersion': 1, 'identityId': identity_id, 'deviceId': f'dev_{name}',
        'deviceName': name, 'signingPublicKey': b64(ed_pub), 'agreementPublicKey': b64(x_pub),
        'createdAt': '2026-09-04T00:00:00.123456Z',  # Dart microsecond format must survive verbatim
        'capabilities': ['agreement-x25519', 'signing-ed25519'],
    }
    canonical = compact(bundle_unsigned)
    bundle = dict(bundle_unsigned, fingerprint=fp(canonical),
        deviceSignature=b64(ed_priv.sign(canonical)), identitySignature=b64(id_priv.sign(canonical)))
    return {
        'entropy': b64(entropy), 'signSeed': b64(sign_seed), 'agreeSeed': b64(agree_seed),
        'identityId': identity_id, 'publicKey': b64(id_pub), 'fingerprint': fp(id_pub),
        'signingPublicKey': b64(ed_pub), 'bundle': bundle,
    }

alice = make_party(bytes(range(32)), bytes(range(32, 64)), bytes(range(64, 96)), 'alice-phone')
bob = make_party(bytes(range(32, 64)), bytes(range(96, 128)), bytes(range(128, 160)), 'bob-browser')

# Direct envelope from Alice to Bob + Alice (deterministic ephemeral and nonce per box).
alice_id_priv = ed25519.Ed25519PrivateKey.from_private_bytes(base64.b64decode(alice['entropy']))
sign_priv = ed25519.Ed25519PrivateKey.from_private_bytes(base64.b64decode(alice['signSeed']))
sender_address = '@alice:loom.test'
plaintext = 'hello from independent Python Loom-Direct-v1 client'
reply = 'msg_parent_1'
clear = compact({'v': 1, 'kind': 'text', 'text': plaintext, 'replyToMessageId': reply})
binding = 'Loom-Direct-Participants-v1|' + '|'.join(sorted([alice['identityId'], bob['identityId']]))
devices = sorted([alice['bundle'], bob['bundle']], key=lambda b: (b['identityId'], b['deviceId']))
boxes = []
for idx, dev in enumerate(devices):
    eph_priv = x25519.X25519PrivateKey.from_private_bytes(bytes([10 + idx] * 32))
    eph_pub = eph_priv.public_key().public_bytes(serialization.Encoding.Raw, serialization.PublicFormat.Raw)
    recip_pub = base64.b64decode(dev['agreementPublicKey'])
    shared = eph_priv.exchange(x25519.X25519PublicKey.from_public_bytes(recip_pub))
    aad = f"Loom-Direct-Box-v1\n{binding}\n{sender_address}\n{alice['identityId']}\n{alice['bundle']['deviceId']}\n{dev['identityId']}\n{dev['deviceId']}".encode()
    key = hkdf32(shared, b'Loom-Relay-Seal-v1', aad)
    nonce, ct, mac = aes_box(key, bytes([20 + idx] * 12), clear, aad)
    boxes.append({'identityId': dev['identityId'], 'deviceId': dev['deviceId'],
        'sealed': {'version': 1, 'ephemeralPublicKey': b64(eph_pub), 'nonce': b64(nonce), 'ciphertext': b64(ct), 'mac': b64(mac)}})
unsigned = {'v': 1, 'protocol': 'Loom-Direct-v1', 'senderAddress': sender_address,
    'senderIdentityId': alice['identityId'], 'senderDeviceId': alice['bundle']['deviceId'],
    'conversationId': binding, 'replyToMessageId': reply, 'boxes': boxes}
envelope = json.dumps(dict(unsigned, signature=b64(sign_priv.sign(compact(unsigned)))), separators=(',', ':'))

# Saved message envelope with fixed nonce.
self_aad = b'loom-self-message-v1\n' + bob['identityId'].encode() + b'\nconv_self_test'
self_key = hkdf32(base64.b64decode(bob['entropy']), b'Loom-Self-Message-KDF-v1', self_aad)
snonce, sct, smac = aes_box(self_key, bytes(range(12)), 'Saved from independent Python client'.encode(), self_aad)
self_envelope = json.dumps({'v': 1, 'nonce': b64(snonce), 'ciphertext': b64(sct), 'mac': b64(smac)}, separators=(',', ':'))

# Device-link v2 envelope for Bob.
link_secret = bytes(range(200, 232))
link_aad = f"loom-device-link-v2\ndl_fixedvector1234567890abcdef\n{bob['identityId']}\ndev_source_phone".encode()
link_key = hkdf32(link_secret, b'Loom-Device-Link-KDF-v2', link_aad)
lnonce, lct, lmac = aes_box(link_key, bytes(range(12, 24)), compact({'v': 2, 'identityId': bob['identityId'], 'sourceDeviceId': 'dev_source_phone',
    'recoveryEntropy': bob['entropy'], 'sourceAgreementSecret': bob['agreeSeed'], 'createdAt': '2026-09-04T00:00:00.000Z'}), link_aad)
link_envelope = json.dumps({'v': 2, 'protocol': 'loom-device-link-v2', 'nonce': b64(lnonce), 'ciphertext': b64(lct), 'mac': b64(lmac)}, separators=(',', ':'))
link_qr_obj = {'v': 2, 'protocol': 'loom-device-link-v2', 'homeNode': 'loom.test', 'linkId': 'dl_fixedvector1234567890abcdef',
    'token': b64u(bytes(range(1, 33))), 'encryptionSecret': b64u(link_secret)}

fixture = {
    'generator': 'Python cryptography package (independent of TypeScript code)',
    'alice': alice, 'bob': bob,
    'direct': {'envelope': envelope, 'expectedText': plaintext, 'expectedReplyToMessageId': reply, 'expectedSenderAddress': sender_address},
    'self': {'envelope': self_envelope, 'identityId': bob['identityId'], 'conversationId': 'conv_self_test', 'expectedText': 'Saved from independent Python client'},
    'deviceLink': {'envelope': link_envelope, 'qr': 'loom-device-link:' + b64u(compact(link_qr_obj)), 'expectedSourceDeviceId': 'dev_source_phone'},
}
OUT.write_text(json.dumps(fixture, indent=2) + '\n')
print('wrote', OUT)
