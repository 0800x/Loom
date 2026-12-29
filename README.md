<div align="center">
<img src="assets/brand/png/loom-app-icon-1024.png" width="72" alt="Loom" />

# Loom

**A messenger you can run on your own network.**

[![0.8.3 Beta](https://img.shields.io/badge/0.8.3-beta-087F74)](https://github.com/0800x/Loom/releases/tag/v0.8.3)
[![Checks](https://img.shields.io/github/actions/workflow/status/0800x/Loom/checks.yml?branch=main&label=checks)](https://github.com/0800x/Loom/actions/workflows/checks.yml)
[![Downloads](https://img.shields.io/github/downloads/0800x/Loom/total?color=087F74&label=downloads)](https://github.com/0800x/Loom/releases)
[![Stars](https://img.shields.io/github/stars/0800x/Loom?color=4462AA)](https://github.com/0800x/Loom/stargazers)

[Download](#download)　·　[Open in a browser](#loom-web)　·　[Host a node](#host-a-home-node)　·　[Build](#build-from-source)　·　[فارسی](README.fa.md)

</div>

Two phones on the same Wi-Fi can exchange messages through a laptop running Loom, even if the router has lost its internet connection. Give the laptop a stable local address and keep it awake. To reach someone outside that network, you need a route to their node.

<p align="center">
  <img src="docs/screenshots/web-a/loom-desktop.jpg" width="72%" alt="Conversation in Loom Web with the dark theme" />
  <img src="docs/screenshots/web-a/loom-mobile.jpg" width="20%" alt="The same conversation at phone width in light mode" />
</p>

<sub>Loom Web on main · Two test accounts exchanging encrypted messages through a local Home Node.</sub>

<a id="download"></a>

## Download · 0.8.3 Beta · Build 74

**In development on main** · [Web 0.8.4](services/loom_server/web/README.md#084-development-on-main) adds inline recording review, photo zoom, multiple attachment selection and optional on-device Persian and English speech. The downloads below are for 0.8.3.

| Device | Package | Signing |
| --- | --- | --- |
| Android | [ARM64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-arm64-v8a.apk) · [ARMv7](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-armeabi-v7a.apk) · [x86_64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-x86_64.apk) | Release signed |
| Windows | [x64 · EXE](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-windows-x64-installer.exe) · [Portable ZIP](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-windows-x64-portable.zip) | Unsigned |
| macOS | [Apple Silicon](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-macos-arm64-adhoc.dmg) · [Intel](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-macos-x64-adhoc.dmg) | Ad hoc, unnotarized |
| Linux | [x64 · tar.gz](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-linux-x64.tar.gz) | Unsigned |

[All release files](https://github.com/0800x/Loom/releases/tag/v0.8.3) · [SHA256SUMS](https://github.com/0800x/Loom/releases/download/v0.8.3/SHA256SUMS)

**Updating an existing client?** Install over the existing copy and keep its data. Your recovery words restore your identity. They cannot reconstruct missing message history or lost group state.

## What works in this beta

| Area | Available today | Limits |
| --- | --- | --- |
| Messaging | Encrypted direct messages, MLS groups and queued delivery | A device receipt confirms delivery. Node acceptance alone does not. |
| Media | Voice and video recording, photo editing and local video trimming | Codec support varies by browser. |
| Connectivity | A reachable Home Node works on a LAN without internet | No browser DTN radio transport or closed-app push. |
| Calls | Automated signaling tests passed | Live audio and video between physical devices still need verification. |

[Implementation and test report](IMPLEMENTATION_STATUS.md) · [Upgrade an existing Node](#upgrade) · [Browser installation](#loom-web)

## First conversation

1. Ask the operator for the node address or QR code. Check the fingerprint with them through another trusted channel.
2. Create an account and keep the 24 recovery words somewhere private. A full Loom address looks like `@sam:chat.example.org`.
3. Add a contact by address. Send a message, then take the recipient offline and send another. When they reconnect, check the message on their device. A node accepting an envelope and a device receiving it are separate events.

<p align="center">
  <img src="docs/screenshots/0.6.14/dark-conversation.png" width="30%" alt="Conversation on Android" />
  <img src="docs/screenshots/0.6.14/gallery.png" width="30%" alt="Choosing media" />
  <img src="docs/screenshots/0.6.14/oled-settings.png" width="30%" alt="Settings in the OLED theme" />
</p>

<sub>Flutter interface from the 0.6.14 gallery, with fictional accounts.</sub>

## Loom Web

<img src="docs/screenshots/web-a/navigation.gif" align="right" width="178" alt="Opening a conversation, going back and changing the theme" />

**Web 0.8.3** · [Implementation status](IMPLEMENTATION_STATUS.md) · [Upstream sources](services/loom_server/web/UPSTREAM-NOTICE.md)

Open a chat and use Back to return to the list. Use the same gesture to leave a settings page. In the search field, press ↓ to move focus to the first result.

Select the microphone or camera to start recording. Drag left to cancel or up to lock. Review the clip before sending. For supported videos, drag the timeline handles to trim the clip in your browser. Playback controls depend on browser support.

Under **Settings → Security & data**, you can install the app when the browser offers it, enable generic message alerts while the page is running, or select a local voice for reading messages. Alerts contain no sender or message text. Closed-app push is unavailable.

<br clear="right" />

Open **Try Loom in your browser** on a trusted node, or visit `https://your-node/web/`. The operator must enable browser access. Use the browser’s install option to keep the PWA on your home screen. The server supplies the code that handles your keys, so choose the operator carefully.

| In the current source | Where to find it |
| --- | --- |
| Accounts | Main menu → Add account. Up to four remembered sessions use separate browser databases. Switching reloads the page. Only the open session runs in that tab. |
| History | Scroll up in a direct chat to load older local messages. Search inside a group covers the most recent 500 messages retained by this browser. |
| Groups | Main menu → New group. Members need an MLS device on the same node. Open the group header for members, invite links, requests and call permissions. An admin using a native client completes approved MLS invitations. |
| Calls | Start voice or video from a chat header. On a node with group media enabled, open Group call to start or join a room. Participants enter muted with video off. |
| Local settings | Settings → Appearance for chat colors, wallpaper and motion. Security & data for the browser passcode. Data and storage for the queue and history resync. |

<p align="center">
  <img src="docs/screenshots/web-a/group.jpg" width="48%" alt="Group chat" />
  <img src="docs/screenshots/web-a/player.jpg" width="48%" alt="Music player" />
</p>

The browser client adapts components from [Telegram Web A](services/loom_server/web/UPSTREAM-NOTICE.md). Accounts, message formats, group membership and calls use Loom services. It cannot sign in to Telegram.

## Host a Home Node

| Deployment | Pick this when | Instructions |
| --- | --- | --- |
| Standalone Windows or Linux | You want a small LAN server with SQLite and file storage. No Docker or internet downloads during offline setup. | [English](docs/node-setup.md) · [فارسی](docs/node-setup.fa.md) |
| Full Linux deployment | You need the group media service, PostgreSQL and object storage. | [Deployment](services/loom_server/deploy/README.md) · [Call configuration](docs/group-calls.md) |
| Existing Linux server | You need to upgrade without replacing the node identity. | [Backup and rollback](release/node-upgrade.md) · [Manager](docs/node-manager.md) |

<a id="upgrade"></a>

### Upgrade a healthy Linux Docker Node in /opt/loom-node

**Keep the Node running.** Back up configuration and data first. If stopped, run `loom start` and confirm health with `sudo loom doctor`. For a busy lock, inspect `sudo lslocks | grep loom`. Wait for the updater to exit. Never remove the lock or start a concurrent install.

The rollback path prints before download. Older scripts download silently. Check the size of `upgrade.zip` in that directory. The command below shows progress and times out stalled transfers. Retry after the previous process exits.

```bash
sudo bash -c 'set -e; f=$(mktemp); curl -fsSL --connect-timeout 20 --max-time 90 --retry 3 --proto "=https" --proto-redir "=https" https://raw.githubusercontent.com/0800x/Loom/d1c1b0804e5b8dd4255324668fdf76f05d1c5ff5/easy.sh -o "$f"; echo "17442e3d9de286cd6e51883bc58244ef21ee6f3bd78a983e90310681bf7ba95f  $f" | sha256sum -c -; bash "$f" upgrade; rm -f "$f"'
```

### Offline installation

[Windows x64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-windows-x64-setup.exe) · [Linux amd64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-linux-amd64-offline.zip) · [Linux arm64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-linux-arm64-offline.zip)

Check the archive against the release `SHA256SUMS` before moving it onto the private network. On Windows run the installer. On Linux extract the ZIP into a private directory on a recent glibc system and run this as your regular user.

```sh
bash setup.sh --web-on
```

Use `--web-off` for native clients only. In the LAN console press **W** to change web hosting. The standalone package does not include LiveKit and cannot upgrade a Docker installation.

Choose a stable IP or a name your local DNS can resolve. The default HTTPS port is **7483**. Transfer only `Loom-public.pem` from Share. Compare the entire SHA-256 fingerprint with the operator before importing it. Keep `private.pem` on the server. Browsers have their own certificate trust settings.

### When delivery stalls

| Symptom | First check |
| --- | --- |
| A clock stays on a web message | Check that the node is reachable. Keep the tab open. An already encrypted direct message can retry from IndexedDB. A new recipient or expired device list may require an online key lookup first. |
| Text works but an attachment fails | Check the node upload limit and storage. The encrypted file must finish uploading before the message can reference it. |
| A new browser has no group history | Ask an admin to add this device to the MLS group. Resyncing direct messages cannot recreate a missing MLS Welcome. |
| Group chat works but calls fail | Check the group media service, the `/conference` WebSocket route and media ports. See [group calls](docs/group-calls.md). |

Android Nearby can forward messages opportunistically between compatible devices. The browser retries through a reachable node while the app runs. It cannot relay through nearby phones or guarantee delivery while closed. [Delivery design](docs/delivery-v2.md) · [Compatibility](docs/compatibility.md)

## Security boundaries

**Beta limitations.** Loom has no independent security audit. Operators can observe timing and routing metadata. The current direct-message protocol lacks forward secrecy and post-compromise security. MLS groups require a shared node, and recovery words cannot recover lost group state. Group calls require the optional media service. Use non-critical conversations for testing.

[Threat model](docs/threat-model.md) · [Operator guide](docs/security-and-operations.md) · [MLS groups](docs/groups-mls-v1.md) · [Calling](docs/calling.md)

### How messages move

The browser encrypts direct messages before they enter the persistent outbox. The UI can display a temporary in-memory preview while encryption finishes. The node routes envelopes and encrypted attachments. Browser groups use the local OpenMLS WebAssembly module. Browser delivery needs a reachable node.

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

For the web client start at the repository root with Node.js 24 and Rust. The first step builds OpenMLS for browsers. A UI-only build can succeed without it, but group operations need the generated WebAssembly files.

```sh
bash scripts/web-mls.sh
cd services/loom_server
npm ci --ignore-scripts
cd web
npm ci --ignore-scripts
npm run build
npm test
```

See the [web development guide](services/loom_server/web/README.md) for running against a local node. Use `bash scripts/validate.sh` at the repository root for the wider suite.

<details>
<summary>Source map and operator downloads</summary>

| Component | Source and builds |
| --- | --- |
| [Web client](services/loom_server/web) | [Web A source and adaptations](services/loom_server/web/web-a) |
| [Messenger](apps/loom) | [Android](https://github.com/0800x/Loom/actions/workflows/android.yml) · [Windows / macOS / Linux](https://github.com/0800x/Loom/actions/workflows/packages.yml) |
| [Home Node](services/loom_server) · 0.10.26 | [Linux x64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-linux-amd64-source-bundle.tar.gz) · [ARM64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-linux-arm64-source-bundle.tar.gz) · [Windows](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-windows-amd64-source-bundle.zip) |
| [Manager](tools/loom_node_manager) · 0.8.21 | [Linux x64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-manager-linux-amd64) · [ARM64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-manager-linux-arm64) · [Windows](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-manager-windows-amd64.exe) |
| [Node UI](apps/loom_node_ui) | Flutter source |
| [Shared packages](packages) | [CI](https://github.com/0800x/Loom/actions/workflows/checks.yml) · [Docs](docs/README.md) |

**[Upgrade an existing Linux Node](release/node-upgrade.md)** · [amd64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-Node-0.10.26-Manager-0.8.21-linux-amd64.zip) · [arm64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-Node-0.10.26-Manager-0.8.21-linux-arm64.zip)

</details>

## Contribute

[Report a bug](https://github.com/0800x/Loom/issues) with the app and node versions, platform, network route, and the shortest steps that reproduce it. Remove private messages, addresses and tokens from logs. Never share recovery words or private keys.

[Documentation](docs/README.md) · [Community](https://t.me/LoomMessanger) · [Support Loom](https://nowpayments.io/donation/loom) · [Donation destinations](services/loom_server/src/config/project_support.json)

<details>
<summary>Optional support via USDT</summary>

| Network | Project wallet |
| --- | --- |
| BNB Smart Chain (BEP-20) | `0x5D303A4DF69C5058c70E0ECf3280BDA600824685` |
| Ethereum (ERC-20) | `0x5D303A4DF69C5058c70E0ECf3280BDA600824685` |

</details>

[GPL-3.0-only](LICENSE) · [Copyright and third-party notices](COPYRIGHT)
