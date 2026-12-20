<div align="center">
  <img src="assets/brand/loom-logo.png" width="92" alt="Loom" />

# Loom

**A messenger for Android and desktop with a server you can run yourself.**

[![Alpha 0.6.9](https://img.shields.io/badge/alpha-0.6.9-087F74?style=flat-square)](https://github.com/0800x/Loom/releases/tag/preview-0.6.9-2fff51066836)
[![Checks](https://img.shields.io/github/actions/workflow/status/0800x/Loom/checks.yml?branch=main&style=flat-square&label=checks)](https://github.com/0800x/Loom/actions/workflows/checks.yml)
[![Android](https://img.shields.io/github/actions/workflow/status/0800x/Loom/android.yml?branch=main&style=flat-square&label=Android)](https://github.com/0800x/Loom/actions/workflows/android.yml)
[![Release downloads](https://img.shields.io/github/downloads/0800x/Loom/total?style=flat-square&label=release%20downloads&color=087F74)](https://github.com/0800x/Loom/releases)
[![Stars](https://img.shields.io/github/stars/0800x/Loom?style=flat-square)](https://github.com/0800x/Loom/stargazers)
[![Last commit](https://img.shields.io/github/last-commit/0800x/Loom/main?style=flat-square)](https://github.com/0800x/Loom/commits/main)
[![GPL v3 only](https://img.shields.io/badge/license-GPL--3.0--only-445465?style=flat-square)](LICENSE)

[فارسی](README.fa.md) · [Android builds](https://github.com/0800x/Loom/actions/workflows/android.yml) · [Run a server](docs/node-setup.md) · [Docs](docs/README.md) · [Community](https://t.me/LoomMessanger)

</div>

Loom keeps encrypted messages in a local outbox while you’re disconnected. When a route becomes available, your device can send them through a Home Node, a verified local connection or a compatible nearby Android device. Voice and video calls need a live connection.

## Testing 0.6.9+46

[Download 0.6.9 Alpha](https://github.com/0800x/Loom/releases/tag/preview-0.6.9-2fff51066836) · [Release notes](release/DRAFT.md) · [Test evidence and limitations](release/0.6.9-progress.md). Screenshots below show 0.6.7.

If a chat closes, reopen Loom and use **Settings → About Loom → Copy diagnostic report**. Share only the sanitized report. Keep app data intact. Automatic GitHub checks require opt-in again after upgrading and reveal your IP to GitHub.

## Screenshots

<p align="center">
  <img src="docs/screenshots/loom-current/mobile-light-chats-en.png" width="31%" alt="Conversation list in light mode" />
  <img src="docs/screenshots/loom-current/mobile-dark-conversation-en.png" width="31%" alt="Conversation with a patterned background in dark mode" />
  <img src="docs/screenshots/loom-current/mobile-call-en.png" width="31%" alt="Audio call with microphone, speaker and end controls" />
</p>

### Inside 0.6.7

| In a conversation | What to try |
| --- | --- |
| Updates | Settings → About Loom checks public GitHub releases, including previews. Automatic checks run twice daily by default and can be disabled. Android uses system notifications, desktop shows an in-app alert. Downloads are manual. |
| Offline sends | A clock marks queued messages. Retry deadlines survive restarts. Nearby follows a productive transfer with another round and rotates discovery across available radios. A route to a compatible peer or server is still required. |
| Profiles and folders | Pull down for the full photo and quick actions. The active folder has an underline. Drag folders in settings to reorder them. |
| Uploads | Selected media appears in chat while it uploads. Tap failed items to retry. Local previews last for the current session. |
| Accounts | Long-press the profile card in Settings to switch accounts. Use Back from the new account’s welcome screen to return. |
| Navigation | Swipe horizontally to move between sections when there are no custom folders. |
| Setup | Choose an existing identity or create one. Enter a display name, username and password in separate steps. |
| Search | The chat header expands into the search field. Close search to bring back the contact name without losing your draft. |
| Music | Open Attach → Music to search on-device audio on Android. Review a track before sending. |
| Photos and videos | Tap a thumbnail to preview it. Use the circles to choose several items in order, then tap the count to review your selection and add a multiline caption or emoji. |
| Location | Choose a pin manually without GPS or share your current position for 15, 30 or 60 minutes. Keep Loom open during live sharing. Open shared locations with your preferred maps app. The options menu includes coordinates and map settings. |
| Video notes | Tap the microphone to switch modes. Hold the camera and slide up to lock recording. Review the circular preview before sending. |
| Calls | Audio calls start on the earpiece on supported Android phones. Bring a voice message to your ear for private playback and proximity blanking. Drag your local preview out of the way. On larger displays, tap it to enlarge it. |
| Appearance | Preview the accent, wallpaper and glass effects in light, dark or OLED mode. English and Persian layouts support mixed-direction messages. |

<details>
<summary>Desktop, attachments and profiles</summary>

![Desktop chat](docs/screenshots/loom-current/desktop-light-conversation-en.png)

<p align="center">
  <img src="docs/screenshots/loom-current/mobile-oled-onboarding-en.png" width="31%" alt="Welcome screen" />
  <img src="docs/screenshots/loom-current/mobile-gallery-en.png" width="31%" alt="Attachment gallery showing the test screenshots" />
  <img src="docs/screenshots/loom-current/mobile-dark-profile-en.png" width="31%" alt="Profile in dark mode" />
</p>
</details>

[0.6.7 renders](https://github.com/0800x/Loom/actions/runs/50608233874) · [Screenshot gallery](docs/screenshots/loom-current) · [Capture record](docs/screenshots/loom-current/provenance.json) · [Release notes](release/DRAFT.md)

Flutter rendered these screens from production widgets with fictional accounts. The conversation fixtures disable live blur. Camera, location and network behavior require device testing.

## Get started

1. Download [Loom-0.6.9-arm64-v8a.apk](https://github.com/0800x/Loom/releases/download/preview-0.6.9-2fff51066836/Loom-0.6.9-arm64-v8a.apk) for most recent Android phones or select your architecture from [all downloads](https://github.com/0800x/Loom/releases/tag/preview-0.6.9-2fff51066836). Back up your recovery kit before updating from build 42 to 43.
2. Scan a trusted Home Node QR code or enter its address. Confirm the fingerprint with the operator if it changes.
3. Create or restore an identity. Keep the recovery words offline. Add a contact by address and send a test message.

The [build checks](https://github.com/0800x/Loom/actions/runs/50608233874) cover [the signed revision](https://github.com/0800x/Loom/commit/c2e92698ee4fde807143478318e835a951ebdfad). Verify the APK against the included `SHA256SUMS`.

[Public releases](https://github.com/0800x/Loom/releases) and [desktop packages](release/ARTIFACT-MATRIX.md) have separate availability. The download badge counts GitHub Release assets across versions. It excludes Actions artifacts and does not measure active users.

## Host a Home Node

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
