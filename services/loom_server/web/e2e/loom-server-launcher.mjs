// Launches a real LoomNodeServer serving the built web/dist at /web/ for Playwright E2E.
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { LoomNodeServer } from '../../src/bootstrap/server.ts';

const port = Number(process.env.LOOM_E2E_PORT || 19483);
const dir = mkdtempSync(join(tmpdir(), 'loom-web-playwright-'));
const domain = `127.0.0.1:${port}`;
const config = {
  schemaVersion: 1,
  mode: 'easy',
  listenHost: '127.0.0.1',
  listenPort: port,
  publicDomain: domain,
  publicBaseUrl: `http://${domain}`,
  dataDirectory: join(dir, 'data'),
  attachmentsDirectory: join(dir, 'attachments'),
  registrationPolicy: 'open',
  federationMode: 'disabled',
  networkJurisdiction: 'E2E Test',
  operatorName: 'Loom Web E2E Node',
  adminToken: 'e2e-admin-token-012345678901234567890123456789',
  maxAttachmentBytes: 20 * 1024 * 1024,
  maxRequestBytes: 16 * 1024 * 1024,
  callsEnabled: true, voiceCallsEnabled:true, videoCallsEnabled:true,
  webEnabled: process.env.LOOM_WEB_ENABLED !== 'false',
};

if (process.env.LOOM_TEST_SFU_SECRET) {
  config.groupCalls = {
    enabled: true, apiUrl: 'http://127.0.0.1:17890', apiKey: 'fixturekey',
    apiSecret: process.env.LOOM_TEST_SFU_SECRET, maxParticipants: 4,
  };
}

const server = new LoomNodeServer(config);
await server.listen();
console.log(`Loom Web E2E server listening on http://${domain}/web/`);

let stopping = false;
async function stop() {
  if (stopping) return;
  stopping = true;
  try { await server.close(); } catch {}
  try { rmSync(dir, { recursive: true, force: true }); } catch {}
  process.exit(0);
}
process.on('SIGTERM', () => void stop());
process.on('SIGINT', () => void stop());
