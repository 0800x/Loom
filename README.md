<div align="center">
<img src="assets/brand/loom-animated.svg" width="72" alt="Loom" />

# Loom

**A messenger for Android and desktop with a server you can run yourself.**

[![0.6.16 Alpha](https://img.shields.io/badge/0.6.16-alpha-087F74)](https://github.com/0800x/Loom/releases/tag/preview-0.6.16-9c54e21be7a4)
[![Checks](https://img.shields.io/github/actions/workflow/status/0800x/Loom/checks.yml?branch=main&label=checks)](https://github.com/0800x/Loom/actions/workflows/checks.yml)
[![Downloads](https://img.shields.io/github/downloads/0800x/Loom/total?color=087F74&label=downloads)](https://github.com/0800x/Loom/releases)
[![Stars](https://img.shields.io/github/stars/0800x/Loom?color=4462AA)](https://github.com/0800x/Loom/stargazers)

[فارسی](README.fa.md)　·　[Android](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-arm64-v8a.apk)　·　[Windows](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-windows-x64-installer.exe)　·　[macOS](https://github.com/0800x/Loom/releases/tag/preview-0.6.16-9c54e21be7a4)　·　[Linux](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-linux-x64.tar.gz)　·　[Node](docs/node-setup.md)　·　[Community](https://t.me/LoomMessanger)

</div>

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

## Download · 0.6.16 Alpha · Build 53

| Device | Package | Signing |
| --- | --- | --- |
| Android | [ARM64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-arm64-v8a.apk) · [ARMv7](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-armeabi-v7a.apk) · [x86_64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-x86_64.apk) | Release signed |
| Windows | [x64 · EXE](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-windows-x64-installer.exe) · [Portable ZIP](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-windows-x64-portable.zip) | Unsigned |
| macOS | [Apple Silicon](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-macos-arm64-adhoc.dmg) · [Intel](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-macos-x64-adhoc.dmg) | Ad hoc, unnotarized |
| Linux | [x64 · tar.gz](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-linux-x64.tar.gz) | Unsigned |

[Other architectures, portable clients and SHA256SUMS](https://github.com/0800x/Loom/releases/tag/preview-0.6.16-9c54e21be7a4)

### Inside the monorepo

| Component | Source and builds |
| --- | --- |
| [Messenger](apps/loom) | [Android](https://github.com/0800x/Loom/actions/workflows/android.yml) · [Windows / macOS / Linux](https://github.com/0800x/Loom/actions/workflows/packages.yml) |
| [Home Node](services/loom_server) · 0.10.13 | [Linux x64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-node-linux-amd64-source-bundle.tar.gz) · [ARM64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-node-linux-arm64-source-bundle.tar.gz) · [Windows](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-node-windows-amd64-source-bundle.zip) |
| [Manager](tools/loom_node_manager) · 0.8.10 | [Linux x64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-manager-linux-amd64) · [ARM64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-manager-linux-arm64) · [Windows](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-manager-windows-amd64.exe) |
| [Node UI](apps/loom_node_ui) | Flutter source |
| [Shared packages](packages) | [CI](https://github.com/0800x/Loom/actions/workflows/checks.yml) · [Docs](docs/README.md) |

**[Upgrade an existing Linux Node](release/node-upgrade.md)** · [amd64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-Node-0.10.13-Manager-0.8.10-linux-amd64.zip) · [arm64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-Node-0.10.13-Manager-0.8.10-linux-arm64.zip)

**Upgrading?** Back up first and install over your existing copy. Recovery words alone cannot restore conversations.

## First conversation

1. Scan a trusted Home Node QR code or enter its address. Confirm the fingerprint with the operator.
2. Keep your recovery material private. Add a contact by QR code or full address.
3. Send a short message and check that it arrives on the second device.

## Try this build

[Desktop player and queue](docs/screenshots/0.6.14/desktop-light-music-player-en.png)

| While you… | Try… |
| --- | --- |
| Contacts | Drag along the right edge to jump between initials, or search by name or address. Scroll up to bring the add button back. |
| Groups | Open a group and tap the handset. Admins can allow all members to start calls. Tap **Join call** to enter with your microphone and camera off. |
| Listen | Select **Settings → Appearance → Top**. The Loom title stays visible during playback. Reopen a chat to play a downloaded song from cache. Open the desktop player and resize the window to reveal the queue. |
| Write | Long-press an animation and choose **Save as GIF**. Send a saved GIF with a draft in progress. Your draft should stay in place. Imported GIFs open in preview first. |
| Talk | Start an audio call from the handset. Open the conversation menu for search and video calls. |
| Share | Switch live sharing on and off over the map. Send a photo with a caption and check its encrypted thumbnail before downloading the original. |

## Before testing

Keep a backup before updating. Recovery material alone cannot restore chat history. Some services still depend on your original Home Node. Nearby delivery depends on available hardware, permissions and a route to the recipient. Calls require a live connection. This alpha has not received an independent security audit.

If a chat crashes or a text stays queued, reopen Loom and copy the sanitized report from **Settings → About Loom**. Include the build number and exact steps. Leave private messages, addresses and recovery material out of public reports. Optional update checks contact GitHub directly.

## Host a Home Node

No server update is required from Node 0.10.13. Earlier nodes need 0.10.13 to let members start group calls. Enable [group media](docs/group-calls.md) separately in Manager 0.8.10. Existing Linux installations need a [one-time upgrade](release/node-upgrade.md) before using `loom update`. Preview tracking is opt-in.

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
