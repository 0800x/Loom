import test from 'node:test';
import assert from 'node:assert/strict';
import { createHash, generateKeyPairSync, randomBytes, sign } from 'node:crypto';
import { gzipSync } from 'node:zlib';
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { WebSocket } from 'ws';
import { LoomNodeServer } from '../src/bootstrap/server.ts';
import { createDefaultConfig, validateConfig, type LoomNodeConfig } from '../src/config/config.ts';
import { canonicalDeviceRequestProof, sha256Hex } from '../src/security/device_request_proof.ts';
import { LoomRealtimeTicketStore, sameOriginUpgrade } from '../src/web/realtime_tickets.ts';

function baseConfig(dir: string, webEnabled: boolean, webDistDir?: string): LoomNodeConfig {
  return {
    schemaVersion: 1,
    mode: 'easy',
    listenHost: '127.0.0.1',
    listenPort: 0,
    publicDomain: 'localhost',
    publicBaseUrl: 'http://localhost',
    dataDirectory: join(dir, 'data'),
    attachmentsDirectory: join(dir, 'attachments'),
    registrationPolicy: 'open',
    federationMode: 'disabled',
    networkJurisdiction: 'Test',
    operatorName: 'Test Node',
    adminToken: 'test-admin-token-012345678901234567890123456789',
    maxAttachmentBytes: 1024 * 1024,
    maxRequestBytes: 2 * 1024 * 1024,
    webEnabled,
    webDistDir,
  };
}

function rawPublicKey(pair: ReturnType<typeof generateKeyPairSync>): Buffer {
  return (pair.publicKey.export({ type: 'spki', format: 'der' }) as Buffer).subarray(-32);
}

function groupedDigest(bytes: Buffer): string {
  return createHash('sha256').update(bytes).digest('hex').toUpperCase().match(/.{1,4}/g)!.join(' ');
}

test('web client config is opt-in and environment overrides work on defaults', () => {
  const previous = process.env.LOOM_WEB_ENABLED;
  try {
    delete process.env.LOOM_WEB_ENABLED;
    assert.equal(createDefaultConfig().webEnabled, false);
    process.env.LOOM_WEB_ENABLED = 'true';
    assert.equal(createDefaultConfig().webEnabled, true);
    const cfg = createDefaultConfig();
    assert.throws(() => validateConfig({ ...cfg, webEnabled: 'yes' as unknown as boolean }), /Invalid web client/);
  } finally {
    if (previous === undefined) delete process.env.LOOM_WEB_ENABLED;
    else process.env.LOOM_WEB_ENABLED = previous;
  }
});

test('web static hosting enforces opt-in, CSP, cache policy, gzip, SPA fallback and traversal defense', async (t) => {
  const dir = mkdtempSync(join(tmpdir(), 'loom-web-static-'));
  const dist = join(dir, 'dist');
  mkdirSync(join(dist, 'assets'), { recursive: true });
  const html = '<!doctype html><html><body>Loom Web fixture</body></html>';
  const script = 'console.log("loom-web-ok");';
  writeFileSync(join(dist, 'index.html'), html);
  writeFileSync(join(dist, 'assets', 'index-AbCd1234.js'), script);
  writeFileSync(join(dist, 'assets', 'index-AbCd1234.js.gz'), gzipSync(script));
  writeFileSync(join(dir, 'secret.txt'), 'do-not-serve');

  const disabled = new LoomNodeServer(baseConfig(dir, false, dist));
  const enabled = new LoomNodeServer(baseConfig(dir, true, dist));
  t.after(async () => {
    await disabled.close().catch(() => {});
    await enabled.close().catch(() => {});
    rmSync(dir, { recursive: true, force: true });
  });
  const offAddress = await disabled.listen();
  const onAddress = await enabled.listen();
  const offBase = `http://127.0.0.1:${offAddress.port}`;
  const onBase = `http://127.0.0.1:${onAddress.port}`;

  assert.ok(!(await (await fetch(offBase)).text()).includes('href="/web/"'));
  assert.ok((await (await fetch(onBase)).text()).includes('href="/web/"'));
  assert.equal((await fetch(`${offBase}/api/v1/realtime/tickets`, { method: 'POST' })).status, 404);
  const offResponse = await fetch(`${offBase}/web/`);
  assert.equal(offResponse.status, 404);
  assert.equal((await offResponse.json() as { error: string }).error, 'web_client_disabled');

  const redirect = await fetch(`${onBase}/web`, { redirect: 'manual' });
  assert.equal(redirect.status, 308);
  assert.equal(redirect.headers.get('location'), '/web/');

  const index = await fetch(`${onBase}/web/`);
  assert.equal(index.status, 200);
  assert.equal(await index.text(), html);
  assert.equal(index.headers.get('cache-control'), 'no-store');
  assert.match(index.headers.get('content-security-policy') ?? '', /default-src 'self'/);
  assert.match(index.headers.get('content-security-policy') ?? '', /frame-ancestors 'none'/);

  const deepRoute = await fetch(`${onBase}/web/settings/security`);
  assert.equal(deepRoute.status, 200);
  assert.equal(await deepRoute.text(), html);

  const gz = await fetch(`${onBase}/web/assets/index-AbCd1234.js`, { headers: { 'accept-encoding': 'gzip' } });
  assert.equal(gz.status, 200);
  assert.equal(gz.headers.get('content-encoding'), 'gzip');
  assert.match(gz.headers.get('cache-control') ?? '', /immutable/);
  // Node fetch transparently decompresses gzip bodies.
  assert.equal(await gz.text(), script);

  const missingAsset = await fetch(`${onBase}/web/assets/missing.js`);
  assert.equal(missingAsset.status, 404);

  const traversal = await fetch(`${onBase}/web/..%2f..%2fsecret.txt`);
  assert.equal(traversal.status, 400);
  assert.doesNotMatch(await traversal.text(), /do-not-serve/);

  const post = await fetch(`${onBase}/web/`, { method: 'POST' });
  assert.equal(post.status, 405);
});

test('realtime tickets are single-use, bounded, origin-checked, and power real browser-style WebSockets', async (t) => {
  const store = new LoomRealtimeTicketStore(30_000, 4);
  const fakeSession = { accountId: 'a', deviceId: 'd', username: 'u', identityId: 'i' };
  const issued = store.issue(fakeSession, 1000);
  assert.deepEqual(store.consume(issued.ticket, 2000), fakeSession);
  assert.equal(store.consume(issued.ticket, 2001), null); // replay rejected
  const expiring = store.issue(fakeSession, 10_000);
  assert.equal(store.consume(expiring.ticket, 40_000), null); // expires after 30s
  for (let i = 0; i < 10; i++) store.issue({ ...fakeSession, deviceId: `d${i}` }, 50_000);
  assert.ok(store.size() <= 4);
  assert.equal(sameOriginUpgrade(undefined, 'localhost:7483', 'http://localhost:7483'), true);
});

test('one-time ticket endpoint authenticates device proof and upgrades WebSocket with Origin check', async (t) => {
  const dir = mkdtempSync(join(tmpdir(), 'loom-web-ticket-'));
  const config = baseConfig(dir, true);
  const server = new LoomNodeServer(config);
  t.after(async () => {
    await server.close().catch(() => {});
    rmSync(dir, { recursive: true, force: true });
  });
  const address = await server.listen();
  const base = `http://127.0.0.1:${address.port}`;
  // Reconfigure expected public URL origin check against the actual request Host (also accepted).

  const identityPair = generateKeyPairSync('ed25519');
  const identityRaw = rawPublicKey(identityPair);
  const identityHash = createHash('sha256').update(identityRaw).digest();
  const identity = {
    identityId: `chn:${identityHash.toString('base64url')}`,
    publicKey: identityRaw.toString('base64'),
    fingerprint: groupedDigest(identityRaw),
  };
  const regBody = JSON.stringify({
    username: 'webtester',
    displayName: 'Web Tester',
    password: 'correct horse battery staple',
    deviceName: 'Web Test',
    identity,
    protocolVersion: 'Loom-Identity-v1',
  });
  const reg = await fetch(`${base}/api/v1/auth/register`, { method: 'POST', headers: { 'content-type': 'application/json' }, body: regBody });
  assert.equal(reg.status, 201);
  const session = await reg.json() as { accountId: string; deviceId: string; accessToken: string };

  const devicePair = generateKeyPairSync('ed25519');
  const agreementPair = generateKeyPairSync('x25519');
  const unsigned = {
    identityId: identity.identityId,
    deviceId: session.deviceId,
    deviceName: 'Web Browser',
    signingPublicKey: rawPublicKey(devicePair).toString('base64'),
    agreementPublicKey: rawPublicKey(agreementPair).toString('base64'),
    createdAt: new Date().toISOString(),
    capabilities: ['agreement-x25519', 'signing-ed25519'],
  };
  const canonical = Buffer.from(JSON.stringify({ bundleVersion: 1, ...unsigned, capabilities: [...unsigned.capabilities].sort() }));
  const bundle = {
    bundleVersion: 1 as const,
    ...unsigned,
    fingerprint: groupedDigest(canonical),
    deviceSignature: sign(null, canonical, devicePair.privateKey).toString('base64'),
    identitySignature: sign(null, canonical, identityPair.privateKey).toString('base64'),
  };
  const pubRes = await fetch(`${base}/api/v1/devices/${session.deviceId}/key-bundle`, {
    method: 'PUT',
    headers: { authorization: `Bearer ${session.accessToken}`, 'content-type': 'application/json' },
    body: JSON.stringify(bundle),
  });
  assert.equal(pubRes.status, 200);

  function signedHeaders(target: string, bodyText: string): Record<string, string> {
    const bodySha256 = sha256Hex(bodyText);
    const timestampMs = Date.now();
    const nonce = randomBytes(24).toString('base64url');
    const proof = canonicalDeviceRequestProof({
      method: 'POST', target, bodySha256, timestampMs, nonce,
      deviceId: session.deviceId, credentialSha256: sha256Hex(session.accessToken),
    });
    return {
      authorization: `Bearer ${session.accessToken}`,
      'content-type': 'application/json',
      'x-loom-device-id': session.deviceId,
      'x-loom-request-timestamp': String(timestampMs),
      'x-loom-request-nonce': nonce,
      'x-loom-content-sha256': bodySha256,
      'x-loom-request-signature': sign(null, Buffer.from(proof), devicePair.privateKey).toString('base64'),
    };
  }

  const unauthenticatedMint = await fetch(`${base}/api/v1/realtime/tickets`, {
    method: 'POST', headers: { authorization: `Bearer ${session.accessToken}`, 'content-type': 'application/json' }, body: '{}',
  });
  assert.equal(unauthenticatedMint.status, 401);

  async function mintTicket(): Promise<string> {
    const target = '/api/v1/realtime/tickets';
    const res = await fetch(`${base}${target}`, { method: 'POST', headers: signedHeaders(target, '{}'), body: '{}' });
    assert.equal(res.status, 201);
    const body = await res.json() as { ticket: string };
    return body.ticket;
  }

  function openWs(ticket: string, origin: string): Promise<{ opened: boolean; status?: number }> {
    return new Promise((resolve) => {
      const ws = new WebSocket(`ws://127.0.0.1:${address.port}/realtime/v1?stream=messages&ticket=${encodeURIComponent(ticket)}`, {
        headers: { origin },
      });
      ws.once('open', () => { ws.close(); resolve({ opened: true }); });
      ws.once('unexpected-response', (_req, res) => { res.resume(); resolve({ opened: false, status: res.statusCode }); });
      ws.once('error', () => {});
    });
  }

  const ticket = await mintTicket();
  const first = await openWs(ticket, base);
  assert.equal(first.opened, true, JSON.stringify(first));
  const replay = await openWs(ticket, base);
  assert.equal(replay.opened, false);
  assert.equal(replay.status, 401);

  const crossSiteTicket = await mintTicket();
  const crossSite = await openWs(crossSiteTicket, 'https://evil.example');
  assert.equal(crossSite.opened, false);
  assert.equal(crossSite.status, 403);
  assert.equal(sameOriginUpgrade('https://evil.example', 'localhost:7483', 'https://loom.example'), false);
  assert.equal(sameOriginUpgrade('https://loom.example', '127.0.0.1:7483', 'https://loom.example'), true);
});
