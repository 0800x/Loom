<div align="center">
<img src="assets/brand/loom-animated.svg" width="72" alt="Loom" />

# Loom

**A messenger for Android and desktop with a server you can run yourself.**

[![0.6.12 Alpha](https://img.shields.io/badge/0.6.12-alpha-087F74)](https://github.com/0800x/Loom/releases/tag/preview-0.6.12-dcd0d7dff925)
[![Checks](https://img.shields.io/github/actions/workflow/status/0800x/Loom/checks.yml?branch=main&label=checks)](https://github.com/0800x/Loom/actions/workflows/checks.yml)
[![Downloads](https://img.shields.io/github/downloads/0800x/Loom/total?color=087F74&label=downloads)](https://github.com/0800x/Loom/releases)
[![Stars](https://img.shields.io/github/stars/0800x/Loom?color=4462AA)](https://github.com/0800x/Loom/stargazers)

[فارسی](README.fa.md)　·　[Android APK](https://github.com/0800x/Loom/releases/download/preview-0.6.12-dcd0d7dff925/Loom-0.6.12-arm64-v8a.apk)　·　[All platforms](https://github.com/0800x/Loom/releases/tag/preview-0.6.12-dcd0d7dff925)　·　[Host a Node](docs/node-setup.md)　·　[Community](https://t.me/LoomMessanger)

</div>

<p align="center">
  <img src="docs/screenshots/0.6.12/mobile-music-header-en.png" width="31%" alt="Music controls in Chats" />
  <img src="docs/screenshots/0.6.12/mobile-dark-conversation-en.png" width="31%" alt="Conversation in dark mode" />
  <img src="docs/screenshots/0.6.12/mobile-player-en.png" width="31%" alt="Expanded player" />
</p>

<p align="center"><sub>Chats, conversation and player · Flutter test previews · <a href="docs/screenshots/0.6.12">Gallery</a></sub></p>

When your connection drops, Loom keeps outgoing messages on your device. A reachable Home Node can hold them while your contact is offline. A clock marks a pending message. Look for a receipt from the destination to confirm delivery.

## Download · 0.6.12 Alpha · Build 49

| Device | Package | Signing |
| --- | --- | --- |
| Android | [ARM64 · APK](https://github.com/0800x/Loom/releases/download/preview-0.6.12-dcd0d7dff925/Loom-0.6.12-arm64-v8a.apk) | Release signed |
| Windows | [x64 · EXE](https://github.com/0800x/Loom/releases/download/preview-0.6.12-dcd0d7dff925/Loom-0.6.12-windows-x64-installer.exe) | Unsigned |
| macOS | [Apple Silicon](https://github.com/0800x/Loom/releases/download/preview-0.6.12-dcd0d7dff925/Loom-0.6.12-macos-arm64-adhoc.dmg) · [Intel](https://github.com/0800x/Loom/releases/download/preview-0.6.12-dcd0d7dff925/Loom-0.6.12-macos-x64-adhoc.dmg) | Ad hoc, unnotarized |
| Linux | [x64 · tar.gz](https://github.com/0800x/Loom/releases/download/preview-0.6.12-dcd0d7dff925/Loom-0.6.12-linux-x64.tar.gz) | Unsigned |

[Other architectures, portable clients and SHA256SUMS](https://github.com/0800x/Loom/releases/tag/preview-0.6.12-dcd0d7dff925)

**Upgrading?** Back up first and install over your existing copy. Recovery words alone cannot restore conversations.

## First conversation

1. Scan a trusted Home Node QR code or enter its address. Confirm the fingerprint with the operator.
2. Keep your recovery material private. Add a contact by QR code or full address.
3. Send a short message and check that it arrives on the second device.

## Try this build

| While you… | Try… |
| --- | --- |
| Listen | Select **Settings → Appearance → Top** to put the track in the Chats header. Compact reduces the height while keeping the available width. Tap the title for the full player. |
| Write | Insert an emoji and delete it with one tap. Send a saved GIF with a draft in progress. Your draft should stay in place. Imported GIFs open in preview first. |
| Talk | Start an audio call from the handset. Open the conversation menu for search and video calls. |
| Share | Pick a local track, edit a photo or open a shared location in your maps app. |

## Before testing

Keep a backup before updating. Recovery material alone cannot restore chat history. Some services still depend on your original Home Node. Nearby delivery depends on available hardware, permissions and a route to the recipient. Calls require a live connection. This alpha has not received an independent security audit.

If a chat crashes or a text stays queued, reopen Loom and copy the sanitized report from **Settings → About Loom**. Include the build number and exact steps. Leave private messages, addresses and recovery material out of public reports. Optional update checks contact GitHub directly.

## Host a Home Node

No server upgrade is required for this client. Node 0.10.12 and Manager 0.8.10 remain compatible. Existing Linux installations need a [one-time upgrade](release/node-upgrade.md) before using `loom update`. Preview tracking is opt-in.

A Home Node handles account discovery, encrypted message queues and synchronization. One node can serve a group. Two operators can enable federation for direct messages by approving each other’s nodes.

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

**Alpha limitations.** Loom has no independent security audit. Operators can observe timing and routing metadata. The current direct-message protocol lacks forward secrecy and post-compromise security. MLS groups require a shared node, and recovery words cannot recover lost group state. Group calls require the optional media service. Use non-critical conversations for testing.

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
