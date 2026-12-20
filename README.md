<div align="center">
<img src="assets/brand/loom-logo.png" width="82" alt="Loom" />

# Loom

A messenger for Android and desktop. Bring your own Home Node.

[![0.6.11 Alpha](https://img.shields.io/badge/0.6.11-alpha-087F74?style=flat-square)](https://github.com/0800x/Loom/releases/tag/preview-0.6.11-9c5b7e7956b0)
[![Checks](https://img.shields.io/github/actions/workflow/status/0800x/Loom/checks.yml?branch=main&style=flat-square&label=checks)](https://github.com/0800x/Loom/actions/workflows/checks.yml)
[![Android](https://img.shields.io/github/actions/workflow/status/0800x/Loom/android.yml?branch=main&style=flat-square&label=Android)](https://github.com/0800x/Loom/actions/workflows/android.yml)
[![Release downloads](https://img.shields.io/github/downloads/0800x/Loom/total?style=flat-square&label=release%20downloads&color=087F74)](https://github.com/0800x/Loom/releases)
[![GPL v3 only](https://img.shields.io/badge/license-GPL--3.0--only-445465?style=flat-square)](LICENSE)

[فارسی](README.fa.md) · [Downloads](https://github.com/0800x/Loom/releases) · [Host a Node](docs/node-setup.md) · [Documentation](docs/README.md) · [Community](https://t.me/LoomMessanger)

</div>

## 0.6.11 Alpha · Build 48

[Android ARM64](https://github.com/0800x/Loom/releases/download/preview-0.6.11-9c5b7e7956b0/Loom-0.6.11-arm64-v8a.apk) · [Windows](https://github.com/0800x/Loom/releases/download/preview-0.6.11-9c5b7e7956b0/Loom-0.6.11-windows-x64-installer.exe) · [macOS Apple Silicon](https://github.com/0800x/Loom/releases/download/preview-0.6.11-9c5b7e7956b0/Loom-0.6.11-macos-arm64-adhoc.dmg) · [macOS Intel](https://github.com/0800x/Loom/releases/download/preview-0.6.11-9c5b7e7956b0/Loom-0.6.11-macos-x64-adhoc.dmg) · [Linux](https://github.com/0800x/Loom/releases/download/preview-0.6.11-9c5b7e7956b0/Loom-0.6.11-linux-x64.tar.gz) · [All packages](https://github.com/0800x/Loom/releases/tag/preview-0.6.11-9c5b7e7956b0)

If your connection drops, Loom keeps outgoing messages in a local queue. A Home Node can accept a message while the recipient is offline. On Android, compatible nearby devices can also carry encrypted packets. A clock means the message is waiting. A relay accepting a packet does not confirm delivery to the recipient.

<p align="center">
  <img src="docs/screenshots/0.6.11/mobile-light-chats-en.png" width="31%" alt="Conversation list in light mode" />
  <img src="docs/screenshots/0.6.11/mobile-dark-conversation-en.png" width="31%" alt="Conversation with a patterned background in dark mode" />
  <img src="docs/screenshots/0.6.11/mobile-gallery-en.png" width="31%" alt="Attachment gallery with floating toolbar" />
</p>

*Flutter previews from the 0.6.11 test suite. [Browse the gallery](docs/screenshots/0.6.11).*

## Your first conversation

1. Install the ARM64 APK on most Android phones. For desktop, choose a package matching your CPU. Windows and Linux builds are unsigned. The macOS DMGs are signed ad hoc and have not been notarized.
2. Scan a trusted server QR code or enter its address. Confirm the fingerprint with the operator. Save your recovery material somewhere private.
3. Add a contact by QR code or full address. Send a short message and confirm it arrived before relying on the connection.

## Try this build

| In Loom | What to try |
| --- | --- |
| Messages | Tap the smile next to your draft, insert emoji and switch to saved GIFs. Return to the keyboard without losing your text. |
| Calls | Tap the handset beside the menu. Search and video calls are in the conversation menu. |
| Appearance | Preview the compact or full music bar, choose its position and change the accent. Compare the glass effects over a photo. |
| Contacts | Filter by initial or start a call from the list on wider phones. |
| Music | Play a tagged MP3 or FLAC with embedded artwork. Tap the bar to expand the player. |

## Before testing

Keep a backup before updating. Recovery material alone cannot restore chat history. Some services still depend on your original Home Node. Nearby delivery depends on available hardware, permissions and a route to the recipient. Calls require a live connection. This alpha has not received an independent security audit.

If a chat crashes or a text stays queued, reopen Loom and copy the sanitized report from **Settings → About Loom**. Include the build number and exact steps. Leave private messages, addresses and recovery material out of public reports. Optional update checks contact GitHub directly.

## Host a Home Node

Node 0.10.12 remains compatible. Manager 0.8.10 adds a command-line updater. Existing Linux installations need a [one-time upgrade](release/node-upgrade.md) before using `loom update`. Preview tracking is opt-in.

A Home Node handles account discovery, encrypted message queues and synchronization. One node can serve a group. Two operators can enable federation for direct messages by approving each other’s nodes.

[Linux installation and upgrades](docs/node-setup.md) · [Node Manager](docs/node-manager.md) · [Deployment reference](services/loom_server/deploy/README.md)

<a id="persian-home-node-guide"></a>

**[راهنمای کامل فارسی نصب سرور، تنظیم دامنه، میرورهای ایران و به‌روزرسانی](docs/node-setup.fa.md)**

## Architecture

| Route | Availability |
| --- | --- |
| Home Node | Queues encrypted envelopes for recipient devices |
| Federation | Direct messages between compatible nodes that permit the route |
| Local network | Requires verified device information |
| Android Nearby | Opportunistic forwarding between compatible devices. Delivery is confirmed separately. |

**Alpha limitations.** Loom has no independent security audit. Operators can observe timing and routing metadata. The current direct-message protocol lacks forward secrecy and post-compromise security. MLS groups require a shared node, and recovery words cannot recover lost group state. Group calls require the optional media service. Use non-critical conversations for testing.

[Delivery and compatibility guide](docs/messenger-guide.md) · [Protocol compatibility](docs/compatibility.md)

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

### Optional project support

[Support Loom](https://nowpayments.io/donation/loom) · [Configured destinations](services/loom_server/src/config/project_support.json)

- USDT · BNB Smart Chain (BEP-20)  `0x5D303A4DF69C5058c70E0ECf3280BDA600824685`
- USDT · Ethereum (ERC-20)  `0x5D303A4DF69C5058c70E0ECf3280BDA600824685`

[GPL-3.0-only](LICENSE) · [Copyright and third-party notices](COPYRIGHT)
