import { readFileSync } from 'node:fs';
import { defineConfig } from 'vite';
import react from '@vitejs/plugin-react';

const proxyTarget = process.env.LOOM_DEV_SERVER_URL || 'http://127.0.0.1:7483';

export default defineConfig({
  base: '/web/',
  define: { __LOOM_VERSION__: JSON.stringify(JSON.parse(readFileSync(new URL('./package.json', import.meta.url), 'utf8')).version) },
  plugins: [react({ exclude: /[\\/]web-a[\\/]/ })],
  appType: 'spa',
  build: {
    outDir: 'dist',
    emptyOutDir: true,
    sourcemap: false,
    target: 'es2022',
    assetsInlineLimit: 4096,
    chunkSizeWarningLimit: 900,
  },
  server: {
    host: '127.0.0.1',
    port: 5174,
    strictPort: true,
    proxy: {
      '/api': { target: proxyTarget, changeOrigin: false },
      '/.well-known': { target: proxyTarget, changeOrigin: false },
      '/tiles': { target: proxyTarget, changeOrigin: false },
      '/realtime': { target: proxyTarget, changeOrigin: false, ws: true },
    },
  },
});
