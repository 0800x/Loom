import { defineConfig } from '@playwright/test';

const port = Number(process.env.LOOM_E2E_PORT || 19483);
const baseURL = process.env.LOOM_E2E_BASE_URL || `http://127.0.0.1:${port}`;

export default defineConfig({
  testDir: './e2e',
  timeout: 120_000,
  expect: { timeout: 20_000 },
  fullyParallel: false,
  workers: 1,
  retries: 0,
  reporter: [['list']],
  use: {
    baseURL,
    viewport: { width: 1440, height: 900 },
    headless: true,
    launchOptions: {
      executablePath: process.env.PLAYWRIGHT_CHROMIUM_PATH || '/usr/bin/chromium',
      args: [...(process.env.LOOM_TEST_MIC_WAV ? ['--use-file-for-fake-audio-capture=' + process.env.LOOM_TEST_MIC_WAV] : []), '--allow-loopback-in-peer-connection','--use-fake-ui-for-media-stream','--use-fake-device-for-media-stream','--no-sandbox', '--disable-dev-shm-usage', '--disable-gpu'],
    },
    trace: 'retain-on-failure',
  },
  webServer: {
    command: `node --experimental-strip-types e2e/loom-server-launcher.mjs`,
    url: `${baseURL}/healthz`,
    reuseExistingServer: false,
    timeout: 30_000,
    env: { ...process.env, LOOM_E2E_PORT: String(port) },
  },
});
