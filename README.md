<div align="center">

<img src="assets/brand/png/loom-app-icon-1024.png" width="90" height="90" alt="Loom" />

# Loom

**A private, self-hosted messenger engineered to run on your own network—with or without internet access.**

<p>
  <a href="https://github.com/0800x/Loom/releases/tag/v0.8.5"><img src="https://img.shields.io/badge/Release-0.8.5_(Build_76)-087F74?style=for-the-badge" alt="0.8.5" /></a>
  <a href="https://github.com/0800x/Loom/actions/workflows/checks.yml"><img src="https://img.shields.io/github/actions/workflow/status/0800x/Loom/checks.yml?branch=main&label=Checks&style=for-the-badge" alt="Checks" /></a>
  <a href="https://github.com/0800x/Loom/commits/main"><img src="https://img.shields.io/github/last-commit/0800x/Loom?color=4462AA&label=Last_Commit&style=for-the-badge" alt="Last Commit" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPL--3.0--only-087F74?style=for-the-badge" alt="License GPL-3.0-only" /></a>
</p>

<p>
  <a href="https://github.com/0800x/Loom/releases"><img src="https://img.shields.io/github/downloads/0800x/Loom/total?color=087F74&label=Downloads&style=for-the-badge" alt="Downloads" /></a>
  <a href="https://github.com/0800x/Loom/stargazers"><img src="https://img.shields.io/github/stars/0800x/Loom?color=4462AA&label=Stars&style=for-the-badge" alt="Stars" /></a>
  <a href="https://github.com/0800x/Loom/network/members"><img src="https://img.shields.io/github/forks/0800x/Loom?color=087F74&label=Forks&style=for-the-badge" alt="Forks" /></a>
  <a href="https://github.com/0800x/Loom/issues"><img src="https://img.shields.io/github/issues/0800x/Loom?color=4462AA&label=Issues&style=for-the-badge" alt="Issues" /></a>
  <a href="https://github.com/0800x/Loom"><img src="https://hits.sh/github.com/0800x/Loom.svg?style=for-the-badge&label=Views&color=087F74" alt="Repository Views" /></a>
</p>

<p>
  <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/flutter/flutter-original.svg" width="20" height="20" title="Flutter" alt="Flutter" />&nbsp;&nbsp;
  <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/rust/rust-original.svg" width="20" height="20" title="Rust" alt="Rust" />&nbsp;&nbsp;
  <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/wasm/wasm-original.svg" width="20" height="20" title="WebAssembly (OpenMLS)" alt="WebAssembly" />&nbsp;&nbsp;
  <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/nodejs/nodejs-original.svg" width="20" height="20" title="Node.js" alt="Node.js" />&nbsp;&nbsp;
  <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/docker/docker-original.svg" width="20" height="20" title="Docker" alt="Docker" />&nbsp;&nbsp;
  <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/postgresql/postgresql-original.svg" width="20" height="20" title="PostgreSQL" alt="PostgreSQL" />&nbsp;&nbsp;
  <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/sqlite/sqlite-original.svg" width="20" height="20" title="SQLite" alt="SQLite" />
</p>

<p>
  <a href="#download">Client Downloads</a> &nbsp;·&nbsp;
  <a href="#host-a-home-node">Server &amp; Node Downloads</a> &nbsp;·&nbsp;
  <a href="#first-conversation">Quick Start</a> &nbsp;·&nbsp;
  <a href="#loom-web">Loom Web</a> &nbsp;·&nbsp;
  <a href="#security-boundaries">Security</a> &nbsp;·&nbsp;
  <a href="#build-from-source">Build</a> &nbsp;·&nbsp;
  <a href="README.fa.md">فارسی</a>
</p>

</div>

---

## <img src="https://api.iconify.design/lucide/network.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; Overview

Two phones on the same Wi-Fi network can exchange end-to-end encrypted messages through a laptop running a **Loom Home Node**—even if the router has completely lost its internet connection. Assign the node a stable local address and keep it awake for LAN messaging, or expose a network route to reach contacts across external nodes.

<p align="center">
  <img src="docs/screenshots/web-a/loom-desktop.jpg" width="72%" alt="Conversation in Loom Web with the dark theme" />
  <img src="docs/screenshots/web-a/loom-mobile.jpg" width="21%" alt="The same conversation at phone width in light mode" />
</p>
<p align="center">
  <sub><b>Loom Web on <code>main</code></b> — Two test accounts exchanging encrypted messages through a local Home Node (Desktop Dark &amp; Mobile Light).</sub>
</p>

### Beta Capability Matrix (`0.8.5`)

| Domain | Available Today | Current Boundaries |
| :--- | :--- | :--- |
| <img src="https://api.iconify.design/lucide/message-square-lock.svg?color=%23087F74" width="16" height="16" align="absmiddle" alt="" />&nbsp; **Messaging** | Encrypted direct messages, **MLS** group chats, and persistent queued delivery | Node acceptance alone does not confirm delivery; wait for a device receipt. |
| <img src="https://api.iconify.design/lucide/clapperboard.svg?color=%23087F74" width="16" height="16" align="absmiddle" alt="" />&nbsp; **Media** | Voice &amp; video recording, inline photo editing, and local browser video trimming | Playback and recording codec availability varies by browser engine. |
| <img src="https://api.iconify.design/lucide/wifi.svg?color=%23087F74" width="16" height="16" align="absmiddle" alt="" />&nbsp; **Connectivity** | Reachable Home Node works seamlessly on an offline LAN | Browser client lacks DTN radio relay and closed-app push notifications. |
| <img src="https://api.iconify.design/lucide/phone-call.svg?color=%23087F74" width="16" height="16" align="absmiddle" alt="" />&nbsp; **Calls** | Automated signaling tests verified for 1-on-1 and group rooms | Live audio/video transport across physical devices still requires verification. |

> [!NOTE]
> Review the full engineering matrix and automated test results in the [**Implementation &amp; Test Report**](IMPLEMENTATION_STATUS.md).

---

<a id="download"></a>

<details>
<summary>Android 0.8.6 · Desktop and Node packages 0.8.5</summary>

**[Android 0.8.6 · Build 77](https://github.com/0800x/Loom/releases/tag/v0.8.6)** · Open **Attach → File** to browse inside Loom. For files hidden by Android, share to Loom from another app, then select **Shared file** in the intended chat. [Android checksums](https://github.com/0800x/Loom/releases/download/v0.8.6/SHA256SUMS)

<p><b>Signed Android</b> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.6/Loom-0.8.6-arm64-v8a.apk">arm64-v8a</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.6/Loom-0.8.6-armeabi-v7a.apk">armeabi-v7a</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.6/Loom-0.8.6-x86_64.apk">x86_64</a></p>
<p><b>Desktop</b> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-windows-x64-installer.exe">Windows</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-linux-x64.tar.gz">Linux</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-macos-arm64-adhoc.dmg">macOS ARM64 (ad hoc)</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-macos-x64-adhoc.dmg">macOS Intel (ad hoc)</a></p>
<p><b>Node 0.10.27 with Web 0.8.5</b> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-amd64-offline.zip">Linux amd64 offline</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-arm64-offline.zip">Linux arm64 offline</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-windows-x64-portable.zip">Windows portable</a></p>
<p><b>Linux Easy</b> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-amd64-easy.tar.gz">amd64</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-arm64-easy.tar.gz">arm64</a> &nbsp; | &nbsp; <b>macOS ZIP</b> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-macos-arm64-adhoc.zip">Apple Silicon</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-macos-x64-adhoc.zip">Intel</a></p>
<p><a href="https://github.com/0800x/Loom/releases/tag/v0.8.5">All assets and release notes</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/SHA256SUMS">SHA256SUMS</a> · <a href="docs/voice-0.8.5.md">Tests and limitations</a></p>
<p>SHA-256 of SHA256SUMS for offline verification<br/><code dir="ltr">d5d4dcd090e38189f12c67e60d9f7b12c511d8146c2cc6e0895af9b81b06e576</code></p>
<p>The Android 15 emulator recognized short Persian and English voice notes. Back up before upgrading. Android-to-Web calls still need physical device testing.</p>
</details>

## <img src="https://api.iconify.design/lucide/download.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; Client Downloads · Android 0.8.6 · Desktop 0.8.5

> [!TIP]
> **Before going offline** download your installer and the matching Node package. Automatic update checks are optional. Use **Check for updates** for immediate access. [Voice tests and limitations](docs/voice-0.8.5.md) · macOS builds use ad hoc signing.

| Platform | Available Packages | Signing Status |
| :--- | :--- | :--- |
| <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/android/android-original.svg" width="20" height="20" align="absmiddle" alt="Android" />&nbsp; **Android** | <a href="https://github.com/0800x/Loom/releases/download/v0.8.6/Loom-0.8.6-arm64-v8a.apk"><img src="https://api.iconify.design/lucide/smartphone.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <b>ARM64</b> (<code>.apk</code>)</a> &nbsp;·&nbsp; <a href="https://github.com/0800x/Loom/releases/download/v0.8.6/Loom-0.8.6-armeabi-v7a.apk"><img src="https://api.iconify.design/lucide/smartphone.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <b>ARMv7</b> (<code>.apk</code>)</a> &nbsp;·&nbsp; <a href="https://github.com/0800x/Loom/releases/download/v0.8.6/Loom-0.8.6-x86_64.apk"><img src="https://api.iconify.design/lucide/cpu.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <b>x86_64</b> (<code>.apk</code>)</a> | <img src="https://api.iconify.design/lucide/badge-check.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" />&nbsp; Release signed |
| <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/windows8/windows8-original.svg" width="20" height="20" align="absmiddle" alt="Windows" />&nbsp; **Windows** | <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-windows-x64-installer.exe"><img src="https://api.iconify.design/lucide/hard-drive-download.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" /> <b>x64 Installer</b> (<code>.exe</code>)</a> &nbsp;·&nbsp; <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-windows-x64-portable.zip"><img src="https://api.iconify.design/lucide/file-archive.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" /> <b>Portable</b> (<code>.zip</code>)</a> | <img src="https://api.iconify.design/lucide/shield-off.svg?color=%23888888" width="15" height="15" align="absmiddle" alt="" />&nbsp; Unsigned |
| <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/linux/linux-original.svg" width="20" height="20" align="absmiddle" alt="Linux" />&nbsp; **Linux** | <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-linux-x64.tar.gz"><img src="https://api.iconify.design/lucide/package.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" /> <b>x64 Archive</b> (<code>.tar.gz</code>)</a> | <img src="https://api.iconify.design/lucide/shield-off.svg?color=%23888888" width="15" height="15" align="absmiddle" alt="" />&nbsp; Unsigned |

<p>
  <a href="https://github.com/0800x/Loom/releases/tag/v0.8.5"><img src="https://img.shields.io/badge/All_Release_Files-v0.8.5-087F74?style=for-the-badge&logo=github" alt="All release files" /></a>
  <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/SHA256SUMS"><img src="https://img.shields.io/badge/Verify-SHA256SUMS-4462AA?style=for-the-badge&logo=gnuprivacyguard&logoColor=white" alt="SHA256SUMS" /></a>
</p>

> [!IMPORTANT]
> **Updating an existing client?** Install directly over your existing copy and keep its local data directory intact. Your 24 recovery words restore your cryptographic **identity** only—they cannot reconstruct missing message history or lost MLS group state.

---

<a id="first-conversation"></a>

## <img src="https://api.iconify.design/lucide/rocket.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; First Conversation

1. **Connect to a Trusted Node:** Ask your node operator for the server address or QR code, and verify its certificate fingerprint out-of-band over a trusted channel.
2. **Create Your Account:** Register an identity (formatted like `@sam:chat.example.org`) and store your **24 recovery words** offline in a private location.
3. **Verify Queued Delivery:** Add a contact by full handle and send a message. Take the recipient device offline, send a second message, and reconnect them to verify delivery—remembering that node envelope acceptance and device delivery receipt are distinct events.

<p align="center" dir="ltr">
  <img src="docs/screenshots/development/mobile-music-header-en.png" width="32%" alt="Music controls above the chat list" />
  <img src="docs/screenshots/development/mobile-dark-conversation-en.png" width="32%" alt="Conversation in dark mode" />
  <img src="docs/screenshots/development/mobile-contacts-en.png" width="32%" alt="Contact search" />
  <br />
  <img src="docs/screenshots/development/mobile-live-location-en.png" width="32%" alt="Live location options" />
  <img src="docs/screenshots/development/mobile-gallery-en.png" width="32%" alt="Media picker" />
  <img src="docs/screenshots/development/mobile-oled-settings-en.png" width="32%" alt="OLED settings" />
  <br />
  <img src="docs/screenshots/development/desktop-dark-conversation-en.png" width="96%" alt="Desktop conversation and contact details" />
</p>
<p align="center"><sub>Flutter widgets rendered at phone and desktop sizes with sample accounts and a simulated map. These captures show the layout. Device behavior still needs separate testing. <a href="https://github.com/0800x/Loom/actions/runs/52907843471">7d6ea28</a></sub></p>
<p align="center">
  <a href="docs/screenshots/development/mobile-player-en.png">Mobile player</a> ·
  <a href="docs/screenshots/development/desktop-light-music-player-en.png">Desktop music queue</a> ·
  <a href="https://github.com/0800x/Loom/actions/runs/52909111901/job/163802101805">541b154</a>
</p>

---

<a id="loom-web"></a>

## <img src="https://api.iconify.design/lucide/globe.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; Loom Web (`0.8.5`)

<img src="docs/screenshots/web-a/navigation.gif" align="right" width="184" alt="Opening a conversation, going back and changing the theme" />

Open **Try Loom in your browser** on a trusted node, or navigate directly to `https://your-node/web/` once the operator enables web hosting. You can install the client as a standalone **PWA** from your browser prompt or inside **Settings → Security &amp; data**.

- **Navigation &amp; Keyboard:** Open any chat and use **Back** (or the same gesture in settings) to return. In the search box, press `↓` to move focus directly to the first matching result.
- **Voice, Video &amp; Trimming:** Tap the microphone or camera to record; drag **left** to cancel or **up** to lock hands-free recording. Review clips before sending and drag timeline handles to trim supported videos right inside the browser.
- **Privacy-Preserving Alerts &amp; Speech:** Under **Settings → Security &amp; data**, enable generic in-tab alerts (containing zero sender names or message previews) or select a local voice to read messages aloud. Closed-app push notifications are not available in browser mode.

> [!CAUTION]
> In browser mode, the **node server supplies the JavaScript code** that handles your cryptographic keys. Only run Loom Web from nodes operated by someone you explicitly trust.

<br clear="right" />

### Web Client Capabilities

| Feature | Usage &amp; Technical Behavior |
| :--- | :--- |
| <img src="https://api.iconify.design/lucide/users.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; **Multi-Account** | **Main menu → Add account.** Up to **4** remembered sessions stored in isolated browser databases. Switching accounts reloads the page; only the active session runs in that tab. |
| <img src="https://api.iconify.design/lucide/history.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; **History &amp; Search** | Scroll up in direct chats to load older local messages. In-group search indexes the most recent **500** messages retained by the browser. |
| <img src="https://api.iconify.design/lucide/shield-check.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; **MLS Groups** | **Main menu → New group.** All participants require an MLS device on the same node. Open the group header for members, invite links, join requests, and call permissions. An admin using a native client completes approved MLS invitations. |
| <img src="https://api.iconify.design/lucide/video.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; **1-on-1 &amp; Group Calls** | Start voice or video calls from any chat header. On nodes with group media enabled, open **Group call** to create or join a room (participants enter muted with video disabled). |
| <img src="https://api.iconify.design/lucide/sliders-horizontal.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; **Local Controls** | **Settings → Appearance** for chat palettes, wallpapers, and motion; **Security &amp; data** for the browser passcode; **Data and storage** for outbox queue inspection and history resync. |

<p align="center">
  <img src="docs/screenshots/web-a/group.jpg" width="48%" alt="Group chat" />
  <img src="docs/screenshots/web-a/player.jpg" width="48%" alt="Music player" />
</p>

<details>
<summary>Web development preview · Edit and send a photo</summary>
<p align="center"><img src="docs/screenshots/web-a/photo-editor.gif" width="820" alt="Web development preview · Edit and send a photo" /></p>
<p>Eight browser captures show the sender cropping a photo to 16∶9, adjusting exposure and using the drawing tool. The last two frames show delivery and zoom on the second account. Both accounts used the same local test Node.</p>
</details>

<details>
<summary>Web 0.8.5 at phone width · Albums, layers and the playback queue</summary>
<p>Send two photos and a video together. Swipe between items in the gallery, retry an interrupted video download or save the original file.</p>
<p align="center" dir="ltr">
  <img src="docs/screenshots/web-a/0.8.5/album-preview.jpg" width="30%" alt="Three attachments before sending" />
  <img src="docs/screenshots/web-a/0.8.5/album-sent.jpg" width="30%" alt="Album after reopening the chat" />
  <img src="docs/screenshots/web-a/0.8.5/album-video.jpg" width="30%" alt="Video playback in the album" />
</p>
<p>Tap a sticker and pinch to resize it. In the queue, each track keeps its own artwork even when the next track has no cover.</p>
<p align="center" dir="ltr">
  <img src="docs/screenshots/web-a/0.8.5/layers.jpg" width="30%" alt="Pinch to resize a sticker" />
  <img src="docs/screenshots/web-a/0.8.5/music-list.jpg" width="30%" alt="Playback queue with cover art" />
</p>
<p><em>Captured in Chromium at 360 px on a local Node using a test account and synthetic media.</em></p>
</details>

<details>
<summary>Development preview · Contacts on mobile</summary>
<p align="center"><img src="docs/screenshots/web-a/contacts-mobile.png" width="260" alt="Development preview · Contacts on mobile" /></p>
<p>Search by name, address or identity ID. Persian and Arabic variants of ک and ی match the same names. On mobile, Back returns from Add Contact to the list. This Chromium capture uses test accounts on a local Node.</p>
</details>

<details>
<summary>0.8.5 · Voice messages and local transcription on Android and Web</summary>
<h4>Android · Flutter build 76</h4>
<p align="center"><img src="docs/screenshots/development/voice-closed-fa.png" width="330" alt="Three-second voice message" />
<img src="docs/screenshots/development/voice-expanded-fa.png" width="330" alt="Expanded Persian transcript" /></p>
<p align="center"><img src="docs/screenshots/development/voice-fa.gif" width="330" alt="Flutter voice message in both states" /></p>
<p>Flutter rendered the production widgets with a fixture waveform and text. The GIF alternates the two test states. These renders do not measure recognition quality or show a physical phone.</p>
<h4>Web · Persian and English</h4>
<p align="center"><img src="docs/screenshots/web-a/persian-closed.png" width="220" alt="Persian · Voice message" />
<img src="docs/screenshots/web-a/persian-transcript.png" width="220" alt="Persian · Transcript" />
<img src="docs/screenshots/web-a/persian-dark.png" width="220" alt="Persian · Dark theme" /></p>
<p align="center"><img src="docs/screenshots/web-a/english-closed.png" width="220" alt="English · Voice message" />
<img src="docs/screenshots/web-a/english-transcript.png" width="220" alt="English · Transcript" />
<img src="docs/screenshots/web-a/english-dark.png" width="220" alt="English · Dark theme" /></p>
<p align="center"><img src="docs/screenshots/web-a/persian-voice.gif" width="260" alt="Recording and recognizing Persian in Chromium" /></p>
<p>Chromium recorded two human speech samples through a file-fed microphone. TinyASR ran locally. Select →A and choose a language to download the pack. Collapse and reopen a transcript without repeating recognition.</p>
<p>Node 0.10.26 works with the pack installed. Docker builds of 0.10.27 include it by default. <a href="docs/voice-0.8.5.md">Sample sources, integrity and troubleshooting</a> · <a href="docs/security-0.8.5.md">Security limitations</a></p>
</details>
<p align="center">
  <sub>Adapted from <a href="services/loom_server/web/UPSTREAM-NOTICE.md">Telegram Web A</a> UI components — backed exclusively by Loom accounts, formats, MLS groups, and calling services (cannot sign in to Telegram).</sub>
</p>

---

<a id="host-a-home-node"></a>

## <img src="https://api.iconify.design/lucide/server.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; Host a Home Node &amp; Server Downloads

Select the deployment model matching your infrastructure:

| Deployment Tier | Recommended Use Case | Documentation |
| :--- | :--- | :--- |
| <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/sqlite/sqlite-original.svg" width="18" height="18" align="absmiddle" alt="SQLite" />&nbsp; **Standalone (Windows / Linux)** | Lightweight LAN server backed by SQLite and local file storage. Zero Docker or internet required during offline setup. | [English](docs/node-setup.md) · [فارسی](docs/node-setup.fa.md) |
| <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/docker/docker-original.svg" width="18" height="18" align="absmiddle" alt="Docker" />&nbsp; **Full Linux Stack (Docker)** | Production or community server with PostgreSQL, object storage, and the LiveKit group media service. | [Deploy Guide](services/loom_server/deploy/README.md) · [Call Configuration](docs/group-calls.md) |
| <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/linux/linux-original.svg" width="18" height="18" align="absmiddle" alt="Linux" />&nbsp; **Existing Linux Server** | In-place upgrades without rotating or losing the node's cryptographic identity. | [Backup &amp; Rollback](release/node-upgrade.md) · [Node Manager](docs/node-manager.md) |

### <img src="https://api.iconify.design/lucide/hard-drive.svg?color=%234462AA" width="18" height="18" align="absmiddle" alt="" />&nbsp; Offline Standalone Server Packages

Verify each archive against [`SHA256SUMS`](https://github.com/0800x/Loom/releases/download/v0.8.5/SHA256SUMS) before transferring it onto a private or air-gapped network:

| Server OS &amp; Architecture | Standalone Offline Installer / Bundle | Notes |
| :--- | :--- | :--- |
| <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/windows8/windows8-original.svg" width="18" height="18" align="absmiddle" alt="Windows" />&nbsp; **Windows x64** | <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-windows-x64-setup.exe"><img src="https://api.iconify.design/lucide/hard-drive-download.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" /> <b>Node Setup Installer</b> (<code>.exe</code>)</a> | Run setup executable directly |
| <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/linux/linux-original.svg" width="18" height="18" align="absmiddle" alt="Linux" />&nbsp; **Linux amd64** | <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-amd64-offline.zip"><img src="https://api.iconify.design/lucide/file-archive.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <b>Offline Server Bundle</b> (<code>.zip</code>)</a> | Extract &amp; run `setup.sh` on recent `glibc` |
| <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/linux/linux-original.svg" width="18" height="18" align="absmiddle" alt="Linux ARM64" />&nbsp; **Linux arm64** | <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-arm64-offline.zip"><img src="https://api.iconify.design/lucide/file-archive.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <b>Offline Server Bundle</b> (<code>.zip</code>)</a> | Extract &amp; run `setup.sh` on recent `glibc` |

On **Linux**, extract the ZIP into a private directory and execute as your regular user:

```sh
bash setup.sh --web-on
```

- **Web Hosting Toggle:** Pass `--web-off` for native-only access, or press **`W`** inside the LAN console at any time to toggle Loom Web hosting.
- **Addressing &amp; TLS Certificates:** Bind a static LAN IP or local DNS hostname (default HTTPS port: **`7483`**). Distribute **only** `Loom-public.pem` from `Share` and verify its full SHA-256 fingerprint before trusting it on client devices—keep `private.pem` strictly on the server.
- **Scope Note:** The standalone package excludes LiveKit group media and cannot upgrade an existing Docker deployment.

### <img src="https://api.iconify.design/lucide/layers.svg?color=%234462AA" width="18" height="18" align="absmiddle" alt="" />&nbsp; Operator Server Bundles, Node Manager &amp; Upgrade Archives

| Component | Source &amp; Downloadable Server Artifacts |
| :--- | :--- |
| <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/nodejs/nodejs-original.svg" width="17" height="17" align="absmiddle" alt="Node.js" />&nbsp; **[Home Node](services/loom_server)** (`0.10.27`) | <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-amd64-source-bundle.tar.gz"><img src="https://api.iconify.design/lucide/package.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <b>Linux x64</b> (<code>.tar.gz</code>)</a> &nbsp;·&nbsp; <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-arm64-source-bundle.tar.gz"><img src="https://api.iconify.design/lucide/package.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <b>Linux ARM64</b> (<code>.tar.gz</code>)</a> &nbsp;·&nbsp; <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-windows-amd64-source-bundle.zip"><img src="https://api.iconify.design/lucide/file-archive.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" /> <b>Windows</b> (<code>.zip</code>)</a> |
| <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/rust/rust-original.svg" width="17" height="17" align="absmiddle" alt="Rust" />&nbsp; **[Node Manager](tools/loom_node_manager)** (`0.8.21`) | <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-manager-linux-amd64"><img src="https://api.iconify.design/lucide/terminal.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <b>Linux x64</b></a> &nbsp;·&nbsp; <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-manager-linux-arm64"><img src="https://api.iconify.design/lucide/terminal.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <b>Linux ARM64</b></a> &nbsp;·&nbsp; <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-manager-windows-amd64.exe"><img src="https://api.iconify.design/lucide/terminal-square.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" /> <b>Windows</b> (<code>.exe</code>)</a> |
| <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/docker/docker-original.svg" width="17" height="17" align="absmiddle" alt="Docker" />&nbsp; **[Linux Node Upgrade Bundles](release/node-upgrade.md)** | <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-Node-0.10.27-Manager-0.8.21-linux-amd64.zip"><img src="https://api.iconify.design/lucide/arrow-up-circle.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <b>amd64 Upgrade</b> (<code>.zip</code>)</a> &nbsp;·&nbsp; <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-Node-0.10.27-Manager-0.8.21-linux-arm64.zip"><img src="https://api.iconify.design/lucide/arrow-up-circle.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <b>arm64 Upgrade</b> (<code>.zip</code>)</a> |

<a id="upgrade"></a>

<details>
<summary><img src="https://api.iconify.design/lucide/refresh-cw.svg?color=%23087F74" width="16" height="16" align="absmiddle" alt="" />&nbsp; <b>Upgrade a Healthy Linux Docker Node in <code>/opt/loom-node</code></b></summary>

<br />

> [!CAUTION]
> **Keep the node running and back up configuration and data before upgrading.**
> - If stopped, run `loom start` and verify health with `sudo loom doctor`.
> - For a busy lock, inspect `sudo lslocks | grep loom` and wait for the active updater to exit. **Never** delete the lock manually or launch concurrent installs.
> - Confirm the printed rollback path before downloading and inspect the size of `upgrade.zip` in that directory. The pinned command below enforces strict timeouts, shows progress, and verifies SHA-256 integrity.

```bash
sudo bash -c 'set -e; f=$(mktemp); curl -fsSL --connect-timeout 20 --max-time 90 --retry 3 --proto "=https" --proto-redir "=https" https://raw.githubusercontent.com/0800x/Loom/4eec0bd8ee1c97ef7551876970eb7e08f644de55/easy.sh -o "$f"; echo "bedb08f93b7e9d707a9f1009d330eb704b11832cba73af45d49ee1dc531c3989  $f" | sha256sum -c -; bash "$f" upgrade; rm -f "$f"'
```

</details>

---

## <img src="https://api.iconify.design/lucide/wrench.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; Message Flow &amp; Diagnostics

### How Envelopes Move

In **Loom Web**, direct messages are encrypted locally before entering the persistent `IndexedDB` outbox (while an in-memory preview renders immediately in the UI). The Home Node routes opaque envelopes and encrypted attachments, while group cryptography executes inside the local **OpenMLS WebAssembly** module. While **Android Nearby** can opportunistically relay envelopes between nearby phones offline, browser clients require a reachable node while the tab remains open.

### When Delivery Stalls

| Observed Symptom | Diagnostic Steps |
| :--- | :--- |
| <img src="https://api.iconify.design/lucide/clock.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; **Clock icon persists on a web message** | Confirm the node is reachable and keep the browser tab open. Already-encrypted DMs retry from `IndexedDB`; a new recipient or expired device list requires an online key lookup first. |
| <img src="https://api.iconify.design/lucide/paperclip.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; **Text sends, attachments fail** | Check the node upload size limit and available disk storage. Encrypted attachments must complete upload before the message can reference them. |
| <img src="https://api.iconify.design/lucide/folder-x.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; **New browser lacks group history** | Ask a group admin to add the new device to the MLS group. Direct-message history resync cannot reconstruct a missing MLS Welcome. |
| <img src="https://api.iconify.design/lucide/phone-off.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; **Group chat works, calls fail** | Verify the group media service status, `/conference` WebSocket proxy route, and UDP/TCP media ports. See [Group Calls](docs/group-calls.md). |

<p>
  <a href="docs/delivery-v2.md"><img src="https://img.shields.io/badge/Architecture-Delivery_v2-087F74?style=for-the-badge" alt="Delivery Design" /></a>
  <a href="docs/compatibility.md"><img src="https://img.shields.io/badge/Matrix-Compatibility-4462AA?style=for-the-badge" alt="Compatibility" /></a>
</p>

---

<a id="security-boundaries"></a>

## <img src="https://api.iconify.design/lucide/shield-alert.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; Security Boundaries

> [!WARNING]
> **Beta Security Limitations — Use non-critical conversations for testing.**
> - **Audit Status:** Loom has **not** yet received an independent third-party security audit.
> - **Metadata Exposure:** Node operators can observe connection timing and routing metadata.
> - **DM Protocol Properties:** The current direct-message protocol lacks forward secrecy and post-compromise security.
> - **Group State &amp; Media:** MLS groups require a shared Home Node, recovery words cannot restore lost group state, and group calls depend on the optional media service.

| Technical Specification | Document |
| :--- | :--- |
| <img src="https://api.iconify.design/lucide/file-warning.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; **Threat Model** | [docs/threat-model.md](docs/threat-model.md) |
| <img src="https://api.iconify.design/lucide/lock.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; **Operator Security &amp; Operations** | [docs/security-and-operations.md](docs/security-and-operations.md) |
| <img src="https://api.iconify.design/lucide/key-round.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; **MLS Groups v1 Specification** | [docs/groups-mls-v1.md](docs/groups-mls-v1.md) |
| <img src="https://api.iconify.design/lucide/headset.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; **Calling Architecture** | [docs/calling.md](docs/calling.md) |

---

<a id="build-from-source"></a>

## <img src="https://api.iconify.design/lucide/code-2.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; Build from Source

### <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/flutter/flutter-original.svg" width="18" height="18" align="absmiddle" alt="Flutter" />&nbsp; Native Client (`Flutter 3.47.0` + `Rust`)

Use **Flutter `3.47.0`** to match CI. Compiling native cryptographic libraries requires **Rust**; Android builds additionally require **Java**, the **Android SDK**, and **NDK**.

```sh
git clone https://github.com/0800x/Loom.git
cd Loom/apps/loom
flutter pub get
flutter analyze
flutter test
flutter run
```

### <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/nodejs/nodejs-original.svg" width="18" height="18" align="absmiddle" alt="Node.js" />&nbsp; Web Client (`Node.js 24` + `Rust` + `WebAssembly`)

Start from the repository root. Step 1 compiles **OpenMLS** into WebAssembly for browsers—UI-only builds succeed without it, but MLS group operations require the generated `.wasm` artifacts.

```sh
bash scripts/web-mls.sh
cd services/loom_server
npm ci --ignore-scripts
cd web
npm ci --ignore-scripts
npm run build
npm test
```

See the [**Web Development Guide**](services/loom_server/web/README.md) to run against a local Home Node, or execute `bash scripts/validate.sh` from the repository root for the wider test suite.

<details>
<summary><img src="https://api.iconify.design/lucide/folder-tree.svg?color=%23087F74" width="16" height="16" align="absmiddle" alt="" />&nbsp; <b>Full Repository Architecture &amp; CI Workflows</b></summary>

<br />

| Component | Source &amp; Build Workflows |
| :--- | :--- |
| <img src="https://api.iconify.design/lucide/globe.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" />&nbsp; **[Web Client](services/loom_server/web)** | [Web A Source &amp; Adaptations](services/loom_server/web/web-a) |
| <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/flutter/flutter-original.svg" width="15" height="15" align="absmiddle" alt="Flutter" />&nbsp; **[Messenger App](apps/loom)** | [Android Workflow](https://github.com/0800x/Loom/actions/workflows/android.yml) · [Windows / macOS / Linux Workflow](https://github.com/0800x/Loom/actions/workflows/packages.yml) |
| <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/flutter/flutter-original.svg" width="15" height="15" align="absmiddle" alt="Flutter" />&nbsp; **[Node UI](apps/loom_node_ui)** | Flutter source |
| <img src="https://api.iconify.design/lucide/boxes.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" />&nbsp; **[Shared Packages](packages)** | [CI Checks](https://github.com/0800x/Loom/actions/workflows/checks.yml) · [Documentation Index](docs/README.md) |

</details>

---

## <img src="https://api.iconify.design/lucide/git-pull-request.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; Contribute &amp; Support

When filing a [**Bug Report**](https://github.com/0800x/Loom/issues), include your app and node versions, OS/browser platform, network topology, and the minimal steps to reproduce. Always scrub private messages, handles, tokens, recovery words, and private keys from logs.

<p>
  <a href="docs/README.md"><img src="https://img.shields.io/badge/Docs-Full_Index-087F74?style=for-the-badge&logo=readthedocs&logoColor=white" alt="Documentation" /></a>
  <a href="https://t.me/LoomMessanger"><img src="https://img.shields.io/badge/Community-Telegram-4462AA?style=for-the-badge&logo=telegram&logoColor=white" alt="Community" /></a>
  <a href="https://nowpayments.io/donation/loom"><img src="https://img.shields.io/badge/Support-NOWPayments-087F74?style=for-the-badge" alt="Support Loom" /></a>
  <a href="services/loom_server/src/config/project_support.json"><img src="https://img.shields.io/badge/Config-Donation_Destinations-4462AA?style=for-the-badge" alt="Donation Destinations" /></a>
</p>

<details>
<summary><img src="https://api.iconify.design/lucide/wallet.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <b>Optional Support via USDT</b></summary>

<br />

| Network | Project Wallet Address |
| :--- | :--- |
| **BNB Smart Chain (BEP-20)** | `0x5D303A4DF69C5058c70E0ECf3280BDA600824685` |
| **Ethereum (ERC-20)** | `0x5D303A4DF69C5058c70E0ECf3280BDA600824685` |

</details>

---

<div align="center">

Licensed under [**GPL-3.0-only**](LICENSE) &nbsp;·&nbsp; [**Copyright and Third-Party Notices**](COPYRIGHT)

</div>
