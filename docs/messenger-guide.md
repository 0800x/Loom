# Loom messenger reference

## How messages travel

Messages are encrypted on the sending device and placed in a persistent local
outbox before delivery. The Home Node stores and routes encrypted envelopes;
authorized recipient devices decrypt their own messages. Attachments are
encrypted before upload, and their keys travel inside the encrypted message.

| Route | What it does | Important limit |
| --- | --- | --- |
| Home Node | Authenticated delivery and synchronization for an account | The operator can observe operational metadata, not decrypt properly end-to-end encrypted message content |
| Federation | Routes encrypted direct messages between compatible Home Nodes | Each operator controls trust; both directions must permit the peer |
| Local network | Delivers over a verified local route | Requires compatible devices and verified device information |
| Android Nearby | Stores, carries and forwards encrypted packets during compatible encounters | A carrier holding a packet is not proof that the recipient received it |

An intermediate node or carrier accepting a packet is not the same as recipient
delivery. A signed recipient receipt can return over a later route. Fully
offline read receipts are not implemented.

### Federation

A user can keep an account on one Home Node and message a user on another.
An address such as <code>ethan@chat.example.net</code> identifies the remote domain for
discovery. Loom fetches signed <code>/.well-known/loom/server</code> metadata over HTTPS,
checks the endpoint and node identity, and applies the operator's trust policy
before routing an authenticated encrypted envelope.

A valid signature establishes a node identity; it does not mean that you should
automatically trust that node. In **Trusted** mode, inspect and approve the peer
fingerprint in Node Manager. For two-way conversations, both nodes must permit
the connection. Federation does not currently provide cross-node MLS group
membership in this alpha.

### Groups and calls

MLS group membership and invitations currently use a shared Home Node. New
members do not automatically receive earlier group history. Account recovery
does not restore a lost MLS ratchet state.

Voice and video use authenticated signaling and live WebRTC media, with TURN
when configured. Group calls use the optional media service. Calls cannot be
stored in the delayed message outbox or carried by Nearby.

## Security and compatibility notes

- Loom does not promise anonymity. A Home Node operator can see operational
  metadata such as account activity, timing and routing.
- The shipping direct-message scheme, **Loom-Direct-v1**, uses per-device
  sealed boxes. It does not currently provide a ratchet, forward secrecy or
  post-compromise security. The experimental session provider v2 is not enabled
  for production sends.
- MLS groups currently require a shared Home Node. Account recovery does not
  restore lost group ratchet state.
- Nearby delivery is opportunistic. Carrier custody is not recipient delivery.
- The alpha protocol namespace is not wire-compatible with earlier namespaces.
  Upgrade participating clients and nodes together. Conversation history and
  MLS state are not automatically converted.
- The 24-word recovery entropy-to-Ed25519 derivation is unchanged; restoring
  the same words preserves the public key and fingerprint. Keep the recovery
  kit secure and do not share it with an operator or support volunteer.

See [compatibility](compatibility.md), [architecture notes](architecture-v2.md)
and the [deployment reference](../services/loom_server/deploy/README.md).

## Build from source

From the repository root:

```bash
git clone https://github.com/0800x/Loom.git
cd Loom/apps/loom
flutter pub get
flutter analyze
flutter test
flutter run
```

Flutter 3.44+ and Dart 3.12+ are required. Native cryptographic libraries
require Rust. Android builds also need the Android SDK, NDK and Java.

For the repository-wide pre-merge checks (client, server, protocol packages,
native libraries and Node Manager), run `bash scripts/validate.sh` from the root.
It also runs the real Node deployment fixture and requires Docker, SQLite
headers, Rust, Go, Node.js and the Flutter/Dart toolchains. The smaller
`flutter analyze` and `flutter test` commands above are for app-only iteration.

| Target | Architecture | Packaging / status |
| --- | --- | --- |
| Android client | ARMv7, ARM64, x86_64 | Separate APKs; optional universal APK through the build script |
| Windows client | x64 | ZIP and installer workflows |
| Linux client | x64 | Application bundle; see [runtime dependencies](../release/linux-runtime.md) |
| macOS client | Intel x64, Apple Silicon arm64 | App ZIP and DMG; ad-hoc signed, not notarized |
| Linux Home Node | amd64, arm64 | Manual Node bundles and terminal manager builds. The installer uses published container images. |

Build and signing state is tracked in the [artifact matrix](../release/ARTIFACT-MATRIX.md).
Physical-device background delivery, radio support, media playback and
cross-network calling still need validation on actual devices and networks.

### Android build on Windows

From the repository root:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\build-android.ps1
```

The script builds `armeabi-v7a`, `arm64-v8a` and `x86_64`. Keep the existing
release keystore for future updates. Missing release credentials do not fall
back to debug signing. See [Android signing](android-release-signing.md).

## Repository map

| Path | Contents |
| --- | --- |
| `apps/loom` | Flutter messenger |
| `apps/loom_node_ui` | Desktop Node management UI |
| `packages/loom_*` | Shared UI, storage, transport and cryptographic packages |
| `services/loom_server` | Node runtime, deployment and server APIs |
| `tools/loom_node_manager` | Terminal Home Node manager |
| `native` | Native cryptographic implementations |
| `docs` | Protocol, deployment, client and operator documentation |
