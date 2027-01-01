import { defineConfig } from '@playwright/test';
import config from './playwright.config';

// Keep the real Node fixture while excluding Chromium flags and CDP-only cases.
export default defineConfig({
  ...config,
  grep: /Contact directory|Preserve contact focus|Mobile back stack|login screen renders|Alice and Bob|signing in with|OpenMLS Welcome/,
  outputDir: './test-results/firefox',
  use: { ...config.use, browserName: 'firefox', launchOptions: {} },
});
