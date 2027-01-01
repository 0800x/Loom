# Loom Web client

A self-hosted Loom Messenger web client served by Loom Node at `/web/` (opt-in via
`LOOM_WEB_ENABLED=true`). Its three-column messenger UI/UX, message geometry, motion,
icon font and wallpaper are derived from Telegram Web (`Ajaxy/telegram-tt`), while all
network traffic, identity, encryption and storage speak **exclusively to Loom Node**.
See [UPSTREAM-NOTICE.md](./UPSTREAM-NOTICE.md) for provenance and licensing.

## UI boundary

`src/components/messenger/WebA.tsx` owns the host elements. Teact owns their
contents and unmounts on cleanup. The typed view model passes display data and
actions, without handing session credentials to a second application.
The React shell handles login and binds Web A layouts to Loom history, groups, calls and settings
navigation. No Telegram account, API ID or Telegram worker is needed.

## Why it lives here

Loom's Node server lives at `services/loom_server` (not `server/`), so the complete web
client source is colocated at `services/loom_server/web/` inside that package's build,
Docker and packaging boundaries.

## Stack

- Web A Teact and FasterDOM (vendored in `web-a/`), React 19, TypeScript 5.9 (strict), Vite 6 (`base: '/web/'`), Sass.
- `@noble/curves`, `@noble/hashes`, `@scure/bip39` for Ed25519, X25519, SHA-256 and BIP39;
  WebCrypto for AES-256-GCM and HKDF.
- No MTProto/GramJS libraries and no Telegram API keys.

## Development

Prerequisite: Node `>=22.16.0` (Loom Node requirement; built and tested on Node 24.15.0).

```bash
# From the repository root with Rust stable and rustup installed.
bash scripts/web-mls.sh

# 1. Start a local Loom Node on 127.0.0.1:7483 (config path in LOOM_CONFIG)
cd services/loom_server
npm install --ignore-scripts
LOOM_CONFIG=/tmp/loom-node.json LOOM_WEB_ENABLED=true npm start

# 2. In another terminal, run the web dev server (proxies /api, /.well-known, /tiles and /realtime WS)
cd services/loom_server/web
npm ci --ignore-scripts
npm run dev        # http://127.0.0.1:5174/web/ (set LOOM_DEV_SERVER_URL to override target Node)
```

## Build and serve in production

```bash
cd services/loom_server/web
npm ci --ignore-scripts
npm run build      # tsc --noEmit + vite build + .gz precompression into web/dist
```

Serve from the Loom Node process (same origin, same HTTPS certificate, WebSocket path
`/realtime/v1`):

- Docker production image: `web-build` stage builds `/web/dist` into `/app/web/dist`.
  Set `LOOM_WEB_ENABLED=true` in `deploy/.env` (or compose environment) and recreate
  `loom-node`. Bundled Caddy and host Nginx already forward `/web/`, `/api/` and
  `/realtime/v1` (with `Upgrade`) to `loom-node:7483` / `127.0.0.1:7483`.
- Standalone/prebuilt Node bundles: `web/dist` is included by `scripts/package-node.py`
  and `scripts/easy-node/bundle.py` when built in CI (`LOOM_WEB_DIST_DIR` or default
  sibling `web/dist` lookup).
- Disabled by default: with `LOOM_WEB_ENABLED=false` (default), `/web` returns `404`
  and adds no timers, background workers or memory overhead beyond static route checks.

## Tests

```bash
# Unit vectors + live Node integration tests (real LoomNodeServer + E2EE sessions)
npx vitest run

# Browser end-to-end tests against a real LoomNodeServer on port 19483
# Requires Chromium (set PLAYWRIGHT_CHROMIUM_PATH if not /usr/bin/chromium)
LOOM_SCREENSHOT_DIR=/tmp/loom-web-screenshots npm run test:e2e

# Firefox messaging, recovery, OpenMLS, reconnect and contacts
npx playwright install firefox
npx playwright test -c playwright.firefox.config.ts

# Reproduce the eight photo editor frames in a disposable directory.
LOOM_REVIEW_SHOTS=1 LOOM_SCREENSHOT_DIR="$(mktemp -d)" npx playwright test -g 'Glass panels'

# Cross-language interoperability (TypeScript to Python cryptography)
python3 scripts/verify-cross-language.py
```

Browser tests use disposable identities. Leave tracing disabled for runs that
include recovery or account creation. A Playwright trace can retain the page
contents, including recovery words. Keep test results private.

## Security model notes

- Identity = 32-byte recovery entropy = BIP39 24-word mnemonic = Ed25519 seed.
- Every authenticated HTTP request is signed with `Loom-Device-Request-v1` using the
  device's Ed25519 signing key (per-request timestamp, nonce, body hash, credential hash).
- Direct messages use `Loom-Direct-v1` sealed boxes (`X25519` + HKDF-SHA256 salt
  `Loom-Relay-Seal-v1` + AES-256-GCM) with outer Ed25519 signatures, sorted device fanout,
  participant binding and AAD binding to sender/recipient device IDs.
- Browser `WebSocket` cannot attach custom headers, so the client mints a **30-second,
  single-use** ticket via signed `POST /api/v1/realtime/tickets` and connects to
  `/realtime/v1?stream=messages&ticket=...` (origin-checked on upgrade). Frames trigger
  debounced authoritative `/api/v1/sync` catch-up.
- Device credentials are stored in IndexedDB **only** when "Remember keys on
  this browser" is checked; otherwise kept in memory for the tab lifetime. Settings → Security & data can encrypt saved credentials with a local passcode. This does not hide contact metadata or replace browser origin trust. Decrypted
  message plaintext is never written to IndexedDB (only raw server ciphertext events
  the encrypted MLS journal and the encrypted outbox are persisted).

### Speech pack for operators

The Node Docker build now bundles the Persian and English TinyASR pack by
default. The three files total about 33 MB. Enable Loom Web to serve them at
`/web/speech/`. This change requires a new Node image. For a build without
models, remove generated `public/speech/` files and pass the Docker build
argument `LOOM_BUNDLE_SPEECH=0`.

For a standalone Web build use `LOOM_BUNDLE_SPEECH=1 npm run build`.
To pre-stage the models for a disconnected build, run
`node scripts/install-speech.mjs` on a connected machine first and transfer
`public/speech/` with the source. The build rechecks SHA-256 before reusing
each file. Keep source revisions and digests together in `src/speech/assets.json`.
See UPSTREAM-NOTICE.md for the model license.

With Chromium available, run `node scripts/test-persian-speech.mjs` after
building with the pack. Set `PLAYWRIGHT_CHROMIUM_PATH` if needed. This test
records a synthetic Persian sentence through the browser's fake microphone,
checks inline output, clears the speech cache and tests recovery. It does
not measure real microphone quality or transcription accuracy.

Select English or Persian in Settings → Security & data or tap →A on a voice
message and choose a language to install and transcribe. Repair speech pack
restores missing browser files from the same node. Results are temporary.
Recognition uses a local worker and a browser decoder. Clips over five minutes
or 24 MiB are rejected. Device codecs vary. Close the chat to release the worker.
Switch Off to hide transcription or remove the shared pack for all browser accounts.
The local read-aloud menu requires an installed browser voice marked local.
Neither feature sends decrypted audio or text to a speech provider.

## 0.8.4 development on main

- Review voice and round video messages in the composer. Use the pencil for a caption, speed control, optional transcription or video trimming. The paper plane sends the recording. The trash button discards it.
- Select several attachments to review the queue. Remove unwanted items before sending. The caption and edits apply to the first file. Each attachment is encrypted and delivered separately.
- Open a photo and double-tap or pinch to zoom. Swipe horizontally at normal scale for neighboring photos and vertically to close.
- Under **Settings → Security & data → Read aloud on this device**, select a local system voice or optional eSpeak NG. Choose Persian, English or script-based automatic selection. Use **Test voice**, then **Read aloud** in the message menu. The first eSpeak playback loads about 18 MB from this node. Use **Remove eSpeak NG voice pack** to clear its shared browser cache.
- Speech output is off by default. TinyASR transcription is a separate optional pack. See [source and licensing](UPSTREAM-NOTICE.md).
