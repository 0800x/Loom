<div align="center">
<img src="assets/brand/png/loom-app-icon-1024.png" width="72" alt="Loom" />

# Loom

**A messenger for Android and desktop with a server you can run yourself.**

[![0.7.9 Beta](https://img.shields.io/badge/0.7.9-beta-087F74)](https://github.com/0800x/Loom/releases/tag/preview-0.7.9-7d57844cb646)
[![Checks](https://img.shields.io/github/actions/workflow/status/0800x/Loom/checks.yml?branch=main&label=checks)](https://github.com/0800x/Loom/actions/workflows/checks.yml)
[![Downloads](https://img.shields.io/github/downloads/0800x/Loom/total?color=087F74&label=downloads)](https://github.com/0800x/Loom/releases)
[![Stars](https://img.shields.io/github/stars/0800x/Loom?color=4462AA)](https://github.com/0800x/Loom/stargazers)

[فارسی](README.fa.md)　·　[Android](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-arm64-v8a.apk)　·　[Windows](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-windows-x64-installer.exe)　·　[macOS](https://github.com/0800x/Loom/releases/tag/preview-0.7.9-7d57844cb646)　·　[Linux](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-linux-x64.tar.gz)　·　[Node](docs/node-setup.md)　·　[Community](https://t.me/LoomMessanger)

</div>

**Loom Web** · Enable browser access on a trusted Node to show “Try Loom in your browser” on its homepage. Open `/web/` over HTTPS. Browser access and the Donate button are off by default.

**Install the messenger** · [Client downloads](#download) and [first conversation](#first-conversation)

**Run a new server** · [LAN or public Home Node](docs/node-setup.md) and [group calls](docs/group-calls.md)

**Update a server** · [Linux upgrade and rollback](release/node-upgrade.md)

<p align="center">
  <a href="docs/screenshots/0.6.14/music-header.png"><img src="docs/screenshots/0.6.14/music-header.png" width="32%" alt="Music in Chats" /></a>
  <a href="docs/screenshots/0.6.14/dark-conversation.png"><img src="docs/screenshots/0.6.14/dark-conversation.png" width="32%" alt="Conversation" /></a>
  <a href="docs/screenshots/0.6.14/contacts.png"><img src="docs/screenshots/0.6.14/contacts.png" width="32%" alt="Search contacts" /></a>
  <br/>
  <a href="docs/screenshots/0.6.14/live-location.png"><img src="docs/screenshots/0.6.14/live-location.png" width="32%" alt="Live duration selector" /></a>
  <a href="docs/screenshots/0.6.14/gallery.png"><img src="docs/screenshots/0.6.14/gallery.png" width="32%" alt="Gallery picker" /></a>
  <a href="docs/screenshots/0.6.14/oled-settings.png"><img src="docs/screenshots/0.6.14/oled-settings.png" width="32%" alt="OLED settings" /></a>
</p>

Flutter previews with fictional accounts and an illustrated map.

When your connection drops, Loom keeps outgoing messages on your device. A reachable Home Node can hold them while your contact is offline. A clock marks a pending message. Look for a receipt from the destination to confirm delivery.

<a id="download"></a>

## Download · 0.7.9 Beta · Build 66

| Device | Package | Signing |
| --- | --- | --- |
| Android | [ARM64](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-arm64-v8a.apk) · [ARMv7](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-armeabi-v7a.apk) · [x86_64](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-x86_64.apk) | Release signed |
| Windows | [x64 · EXE](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-windows-x64-installer.exe) · [Portable ZIP](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-windows-x64-portable.zip) | Unsigned |
| macOS | [Apple Silicon](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-macos-arm64-adhoc.dmg) · [Intel](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-macos-x64-adhoc.dmg) | Ad hoc, unnotarized |
| Linux | [x64 · tar.gz](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-linux-x64.tar.gz) | Unsigned |

[Other architectures, portable clients and SHA256SUMS](https://github.com/0800x/Loom/releases/tag/preview-0.7.9-7d57844cb646)

**Host on your network**　[Windows x64 server setup](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-node-windows-x64-setup.exe) · [Linux x64](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-node-linux-amd64-easy.tar.gz) · [Linux ARM64](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-node-linux-arm64-easy.tar.gz) · [Quick start](#host-a-home-node)

### Inside the monorepo

| Component | Source and builds |
| --- | --- |
| [Messenger](apps/loom) | [Android](https://github.com/0800x/Loom/actions/workflows/android.yml) · [Windows / macOS / Linux](https://github.com/0800x/Loom/actions/workflows/packages.yml) |
| [Home Node](services/loom_server) · 0.10.23 | [Linux x64](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-node-linux-amd64-source-bundle.tar.gz) · [ARM64](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-node-linux-arm64-source-bundle.tar.gz) · [Windows](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-node-windows-amd64-source-bundle.zip) |
| [Manager](tools/loom_node_manager) · 0.8.19 | [Linux x64](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-manager-linux-amd64) · [ARM64](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-manager-linux-arm64) · [Windows](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-manager-windows-amd64.exe) |
| [Node UI](apps/loom_node_ui) | Flutter source |
| [Shared packages](packages) | [CI](https://github.com/0800x/Loom/actions/workflows/checks.yml) · [Docs](docs/README.md) |

**[Upgrade an existing Linux Node](release/node-upgrade.md)** · [amd64](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-Node-0.10.23-Manager-0.8.19-linux-amd64.zip) · [arm64](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-Node-0.10.23-Manager-0.8.19-linux-arm64.zip)

**Upgrading?** Back up first and install over your existing copy. Recovery words alone cannot restore conversations.

## First conversation

1. Scan a trusted Home Node QR code or enter its address. Confirm the fingerprint with the operator.
2. Keep your recovery material private. Add a contact by QR code or full address.
3. Send a short message and check that it arrives on the second device.

## Try this build

[Desktop player and queue](docs/screenshots/0.6.14/desktop-light-music-player-en.png)

| While you… | Try… |
| --- | --- |
| Profile | On Android and iOS, choose an album and preview the circular photo inside Loom. |
| Lock | Enter four or six digits on the circular keypad. Retry a wrong PIN without returning to biometrics. |
| Group calls | Tap Join on a live banner to enter that call with the microphone and camera off. [Media setup and troubleshooting](docs/group-calls.md) |
| Desktop | Drag the chat divider to resize. Double-click to reset. Ctrl or Command + K opens search. Ctrl or Command + N starts a chat. Ctrl or Command + comma opens Settings. |
| Appearance | Pick one of eight colour themes. Each changes the display mode and accent while keeping the wallpaper. Preview chat tabs in Settings → Chat Folders. |
| Contacts | Drag along the right edge to jump between initials, or search by name or address. Scroll up to bring the add button back. |
| Groups | Open a group and tap the handset. Admins can allow all members to start calls. Tap **Join call** to enter with your microphone and camera off. |
| Listen | Select **Settings → Appearance → Top**. The Loom title stays visible during playback. Reopen a chat to play a downloaded song from cache. Open the desktop player and resize the window to reveal the queue. |
| Write | Long-press an animation and choose **Save as GIF**. Send a saved GIF with a draft in progress. Your draft should stay in place. Imported GIFs open in preview first. |
| Talk | Start an audio call from the handset. Open the conversation menu for search and video calls. |
| Share | Switch live sharing on and off over the map. Send a photo with a caption and check its encrypted thumbnail before downloading the original. |

## Before testing

Keep a backup before updating. Recovery material alone cannot restore chat history. Some services still depend on your original Home Node. Nearby delivery depends on available hardware, permissions and a route to the recipient. Calls require a live connection. This beta has not received an independent security audit.

If a chat crashes or a text stays queued, reopen Loom and copy the sanitized report from **Settings → About Loom**. Include the build number and exact steps. Leave private messages, addresses and recovery material out of public reports. Optional update checks contact GitHub directly.

## Host a Home Node

### Private network · Home Node 0.10.23

For a family or small team on the same reachable network. The package includes Node.js, SQLite, file storage and a local HTTPS certificate generator. No Docker, public domain or online certificate service is required. Download before an outage. Without a network path to the host, delivery still has to wait.

**Windows x64** · [Run the server installer](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-node-windows-x64-setup.exe), then open **Loom Home Node → Loom Manager**. The installer is unsigned. Compare the download's SHA-256 with [the release checksums](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/SHA256SUMS) before running it.

**Linux x64 or ARM64** · On a recent glibc system with Bash, curl, tar and coreutils, run as your normal user. The helper checks the release hash, tests HTTPS and starts the server.

```bash
bash -c 'set -e; f=$(mktemp); curl -fsSL --retry 3 --proto "=https" --proto-redir "=https" https://raw.githubusercontent.com/0800x/Loom/preview-0.7.9-7d57844cb646/easy.sh -o "$f"; echo "4f5ae1efa11161ce28d615a1891d37f946c78b4c443c2349de1df414dbada3e0  $f" | sha256sum -c -; bash "$f" easy; rm -f "$f"' && "$HOME/.local/bin/loom-easy"
```

For an offline installation, verify the Linux archive against the checksums in advance and unpack it into an empty private folder. From that folder run `./node --experimental-strip-types easy.mjs`.

1. Choose a stable private IPv4 address. Reserve it on your router. Allow TCP 7483 only from trusted devices on your private network. Keep the console open.
2. Enter the displayed address in Loom, e.g. `192.168.1.20:7483`. Select **Import local HTTPS certificate**, transfer only **Loom-public.pem**, and compare the entire SHA-256 fingerprint with the operator over a trusted channel. Confirm only a match. Never share private.pem or install system-wide trust.
3. Register from the client. Press **P** and Enter in the console, verify the request, then enter `a 1` to approve the first request or `r 1` to reject it. **I** shows connection details. **Q** shuts down.
4. To update, stop first and back up the entire data folder including keys. Run the new installer or the new Linux command with the same account. Restart on Linux with `~/.local/bin/loom-easy`. State lives in `%LOCALAPPDATA%\LoomNodeData` or `~/.local/share/loom-node-easy`. Before expiry, stop the server, choose **Renew certificate** or run `~/.local/bin/loom-easy --renew`, then repeat verification on each client.

### Operator controls

| Task | Windows and Linux LAN console | Linux Docker Manager |
| --- | --- | --- |
| Review registrations | P | Registration |
| Inspect user uploads | U · latest 500 accounts | Users · select a row |
| Set maximum encrypted file size | L · 1–2048 MiB, restart with Q and reopen | Storage · choose a preset and confirm |
| Check group calls | Requires the full deployment | Calls → Check group media service |

Upload counters start at Node 0.10.15. They count accepted encrypted file bytes and files per account. They exclude older files, downloads and message traffic. Retries that create another upload also count. No file names or per-file ownership index are added. Proxy and client limits can be lower.

### Existing Linux Docker server · Manager 0.8.19

For federation and [group media](docs/group-calls.md), use the full deployment. The LAN edition runs in the foreground with registration approval and calls and federation disabled. It creates a separate node and does not migrate Docker accounts.

Use the following **one-command upgrade** with or without preview tracking on a healthy /opt/loom-node installation with Docker Compose v2, curl, unzip or Python 3, flock and sha256sum. Close Manager, back up data and configuration, and expect a brief restart. Keep the printed folder for [rollback](release/node-upgrade.md).

```bash
sudo bash -c 'set -e; f=$(mktemp); curl -fsSL --retry 3 --proto "=https" --proto-redir "=https" https://raw.githubusercontent.com/0800x/Loom/preview-0.7.9-7d57844cb646/easy.sh -o "$f"; echo "4f5ae1efa11161ce28d615a1891d37f946c78b4c443c2349de1df414dbada3e0  $f" | sha256sum -c -; bash "$f" upgrade; rm -f "$f"'
```

The command leaves channel policy unchanged. To opt in to future previews on an existing publisher-policy setup with Python 3 and the standard CLI, replace `upgrade;` with `upgrade-track;` before running. For manual approval, use the [step-by-step checks](release/node-upgrade.md).

[Linux installation and upgrades](docs/node-setup.md) · [Node Manager](docs/node-manager.md) · [Deployment reference](services/loom_server/deploy/README.md)

<a id="persian-home-node-guide"></a>

**[راهنمای کامل فارسی نصب سرور، تنظیم دامنه، میرورهای ایران و به‌روزرسانی](docs/node-setup.fa.md)**

<details>
<summary>Delivery routes and security limits</summary>

## Architecture

| Route | Availability |
| --- | --- |
| Home Node | Queues encrypted envelopes for recipient devices |
| Federation | Direct messages between compatible nodes that permit the route |
| Local network | Requires verified device information |
| Android Nearby | Opportunistic forwarding between compatible devices. Delivery is confirmed separately. |

**Beta limitations.** Loom has no independent security audit. Operators can observe timing and routing metadata. The current direct-message protocol lacks forward secrecy and post-compromise security. MLS groups require a shared node, and recovery words cannot recover lost group state. Group calls require the optional media service. Use non-critical conversations for testing.

[Delivery and compatibility guide](docs/messenger-guide.md) · [Protocol compatibility](docs/compatibility.md)

</details>

## Build from source

Use Flutter 3.47.0 to match CI. Native libraries require Rust. Android also needs Java, the SDK and NDK.

```sh
git clone https://github.com/0800x/Loom.git
cd Loom/apps/loom
flutter pub get
flutter analyze
flutter test
flutter run
```

Run `bash scripts/validate.sh` from the repository root for the full suite. See the [toolchain and repository map](docs/messenger-guide.md#build-from-source) and [Android signing guide](docs/android-release-signing.md).

[Documentation](docs/README.md) · [Report a bug](https://github.com/0800x/Loom/issues) · [Traffic for maintainers](https://github.com/0800x/Loom/graphs/traffic)

### Optional project support

[Support Loom](https://nowpayments.io/donation/loom) · [Configured destinations](services/loom_server/src/config/project_support.json)

- USDT · BNB Smart Chain (BEP-20)  `0x5D303A4DF69C5058c70E0ECf3280BDA600824685`
- USDT · Ethereum (ERC-20)  `0x5D303A4DF69C5058c70E0ECf3280BDA600824685`

[GPL-3.0-only](LICENSE) · [Copyright and third-party notices](COPYRIGHT)

## Offline standalone node

[Windows x64](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-node-windows-x64-setup.exe) · [Linux amd64](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-node-linux-amd64-offline.zip) · [Linux arm64](https://github.com/0800x/Loom/releases/download/preview-0.7.9-7d57844cb646/Loom-0.7.9-node-linux-arm64-offline.zip)

Run the Windows installer or extract the Linux ZIP on a recent glibc system and run `bash setup.sh` as a regular user. Keep the process running. This SQLite node works without Docker or online downloads. It does not include LiveKit or upgrade a Docker installation.

Choose your LAN address on first launch. To include a hostname, enter e.g. `192.168.1.20 loom.home.arpa` and point local DNS to that IP. The server generates a one-year certificate. Use a trusted USB drive to transfer only `Loom-public.pem` from Share. Never share `private.pem`. Select **Import local HTTPS certificate** in Loom and compare the entire SHA-256 fingerprint with the server console before accepting. Use the same HTTPS host and port (default 7483).
