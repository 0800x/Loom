#!/usr/bin/env python3
"""Verify Loom Web TypeScript crypto output with independent Python `cryptography`.

Covers Ed25519 identity/device signatures, X25519 + HKDF-SHA256 + AES-256-GCM
Loom-Relay-Seal-v1 direct boxes, loom-self-message-v1, loom.media.v1 blobs, and
Loom-Device-Request-v1 HTTP proof signatures. Exits non-zero on any mismatch.
"""
import base64
import hashlib
import json
import subprocess
import sys
import tempfile
from pathlib import Path
from cryptography.exceptions import InvalidTag
from cryptography.hazmat.primitives import hashes
from cryptography.hazmat.primitives.asymmetric.ed25519 import Ed25519PublicKey
from cryptography.hazmat.primitives.asymmetric.x25519 import X25519PrivateKey, X25519PublicKey
from cryptography.hazmat.primitives.ciphers.aead import AESGCM
from cryptography.hazmat.primitives.kdf.hkdf import HKDF

WEB = Path(__file__).resolve().parents[1]
FIXTURE = WEB / 'test/fixtures/protocol-vectors.json'


def b64(s):
    return base64.b64decode(s)


def b64(s):
    return base64.urlsafe_b64decode(s + '=' * (-len(s) % 4))


def b64url_nopad(raw):
    return base64.urlsafe_b64encode(raw).decode().rstrip('=')


def seal_open(shared_secret, aad, nonce, ciphertext, mac, encrypt_plaintext=None):
    key = HKDF(algorithm=hashes.SHA256(), length=32, salt=b'Loom-Relay-Seal-v1', info=aad).derive(shared_secret)
    if encrypt_plaintext is not None:
        out = AESGCM(key).encrypt(nonce, encrypt_plaintext, aad)
        return out[:-16], out[-16:]
    return AESGCM(key).decrypt(nonce, ciphertext + mac, aad)


def main():
    with tempfile.TemporaryDirectory(prefix='loom-cross-lang-') as tmp:
        tmp = Path(tmp)
        out_json = tmp / 'ts-produced.json'
        bundle_js = tmp / 'producer.mjs'
        esbuild = WEB / 'node_modules/.bin/esbuild'
        subprocess.run([str(esbuild), str(WEB / 'scripts/cross-vector-producer.ts'), '--bundle', '--platform=node', '--format=esm', f'--outfile={bundle_js}'], check=True)
        subprocess.run(['node', '--experimental-strip-types', str(bundle_js), str(FIXTURE), str(out_json)], check=True)
        data = json.loads(out_json.read_text())

    # 1. Identity + device bundle canonical fingerprint and both Ed25519 signatures
    identity_pub = b64(data['identity']['publicKey'])
    identity_id = data['identity']['identityId']
    assert identity_id == 'chn:' + b64url_nopad(hashlib.sha256(identity_pub).digest())
    assert hashlib.sha256(identity_pub).hexdigest().upper() and data['identity']['fingerprint'] == ' '.join(hashlib.sha256(identity_pub).hexdigest().upper()[i:i+4] for i in range(0, 64, 4))
    b = data['bundle']
    signing_pub = b64(b['signingPublicKey'])
    canonical_obj = {
        'bundleVersion': b['bundleVersion'], 'identityId': b['identityId'], 'deviceId': b['deviceId'],
        'deviceName': b['deviceName'], 'signingPublicKey': b['signingPublicKey'],
        'agreementPublicKey': b['agreementPublicKey'], 'createdAt': b['createdAt'],
        'capabilities': sorted(b['capabilities']),
    }
    canonical = json.dumps(canonical_obj, separators=(',', ':'), ensure_ascii=False).encode()
    expected_fp = ' '.join(hashlib.sha256(canonical).hexdigest().upper()[i:i+4] for i in range(0, 64, 4))
    assert b['fingerprint'] == expected_fp, (b['fingerprint'], expected_fp)
    Ed25519PublicKey.from_public_bytes(signing_pub).verify(b64(b['deviceSignature']), canonical)
    Ed25519PublicKey.from_public_bytes(identity_pub).verify(b64(b['identitySignature']), canonical)
    print('PASS 1: identityId hash, bundle fingerprint, device & identity Ed25519 signatures')

    # 2. Direct envelope: outer signature + decrypt Bob's box from TS-produced envelope
    fixture = json.loads(FIXTURE.read_text())
    env = json.loads(data['directEnvelope'])
    assert env['protocol'] == 'Loom-Direct-v1'
    unsigned = {k: v for k, v in env.items() if k != 'signature'}
    outer_bytes = json.dumps(unsigned, separators=(',', ':'), ensure_ascii=False).encode()
    Ed25519PublicKey.from_public_bytes(signing_pub).verify(b64(env['signature']), outer_bytes)
    bob_agreement = fixture['bob']['agreeSeed']
    bob_priv = X25519PrivateKey.from_private_bytes(b64(bob_agreement))
    bob_box = next(box for box in env['boxes'] if box['identityId'] == fixture['bob']['identityId'])
    sealed = bob_box['sealed']
    eph_pub = X25519PublicKey.from_public_bytes(b64(sealed['ephemeralPublicKey']))
    shared = bob_priv.exchange(eph_pub)
    binding = 'Loom-Direct-Participants-v1|' + '|'.join(sorted({identity_id, fixture['bob']['identityId']}))
    assert unsigned['conversationId'] == binding, (unsigned['conversationId'], binding)
    aad = '\n'.join(['Loom-Direct-Box-v1', binding, unsigned['senderAddress'], identity_id, unsigned['senderDeviceId'], fixture['bob']['identityId'], bob_box['deviceId']]).encode()
    opened = seal_open(shared, aad, b64(sealed['nonce']), b64(sealed['ciphertext']), b64(sealed['mac']))
    inner = json.loads(opened)
    assert inner['text'] == data['directPlaintext'], inner
    print('PASS 2: Loom-Direct-v1 outer signature, binding, HKDF salt, AAD and Bob box decryption')

    # 3. Self-message envelope decryption
    self_env = json.loads(data['selfEnvelope'])
    entropy = b64(data['entropy'])
    self_aad = f"loom-self-message-v1\n{identity_id}\nconv_self_cross".encode()
    self_key = HKDF(algorithm=hashes.SHA256(), length=32, salt=b'Loom-Self-Message-KDF-v1', info=self_aad).derive(entropy)
    self_pt = AESGCM(self_key).decrypt(b64(self_env['nonce']), b64(self_env['ciphertext']) + b64(self_env['mac']), self_aad)
    assert self_pt.decode() == data['selfPlaintext']
    print('PASS 3: loom-self-message-v1 HKDF/AAD/AES-GCM decryption')

    # 4. Media blob decryption (nonce || ciphertext || mac)
    blob = b64(data['mediaBytes'])
    media_key = b64(data['mediaKey'])
    media_pt = AESGCM(media_key).decrypt(blob[:12], blob[12:], b'loom.media.v1')
    assert media_pt.decode() == data['mediaPlaintext'] and len(blob) == len(media_pt) + 28
    print('PASS 4: loom.media.v1 encrypted blob layout and AAD')

    # 5. Device request proof canonical string and signature
    p = {k.lower(): v for k, v in data['proof'].items()}
    ts_hex = hashlib.sha256(data['proofBody'].encode()).hexdigest()
    assert p['x-loom-content-sha256'] == ts_hex
    proof_canonical = '\n'.join([
        'Loom-Device-Request-v1', 'POST', data['proofTarget'], ts_hex,
        p['x-loom-request-timestamp'], p['x-loom-request-nonce'], p['x-loom-device-id'],
        hashlib.sha256(data['proofCredential'].encode()).hexdigest(),
    ]).encode()
    Ed25519PublicKey.from_public_bytes(signing_pub).verify(b64(p['x-loom-request-signature']), proof_canonical)
    print('PASS 5: Loom-Device-Request-v1 content hash and Ed25519 request proof')
    print('All cross-language checks passed (TypeScript -> Python cryptography).')


if __name__ == '__main__':
    main()
