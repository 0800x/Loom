# Loom 0.6.2 — Alpha Preview

Loom 0.6.2 is the current alpha snapshot. It focuses on the conversation surface: message bubbles, chat typography, delivery receipts, presence and last-seen copy, and the offline/DTN send path.

## 0.6.2 updates

- Rebuilt the message bubble reading rhythm: 16sp body text with tuned line height and tracking, a reserved metadata baseline, tabular timestamps, and a quieter secondary tone that keeps time and receipts legible on both bubble tints.
- Outgoing bubbles now carry a hairline primary-tinted outline so they stay distinct from the wallpaper on light and dark surfaces; incoming bubbles keep the softer neutral outline.
- Delivery states are explicit: clock for queued, rotating sync for sending, single check for sent, double check for delivered, blue double check for read, and a critical-toned error mark for failed. The bubble keeps the compact icon and the new `LoomChatReceiptLine` spells the same state out for accessibility and for the message sheet.
- Chat rows accept an optional presence label, so the list can show "online" or "last seen 14:32" next to the timestamp instead of a bare green dot.
- Added `LoomChatNotice`, a compact composer-area status line for "offline — messages wait in the DTN outbox" and "queued for nearby delivery". It replaces silent failure copy with an explanation of what happens next.
- Added `LoomChatDateDivider`, a reusable centered day separator matching the bubble geometry.
- Fixed group sending while the Home Node is unreachable: the encrypted MLS frame and its local history payload are staged durably before delivery is attempted, so a transport failure no longer reports "message not sent". The frame stays in the outbox and is retried by the next drain; protocol and epoch errors still surface for recovery.
- Synchronized product metadata to app version `0.6.2+37` so signed Android builds can update installations of the prior build with the same protected signing key.

> **Release status:** Alpha preview for testing. This is not a stable release or an independent security audit. Keep recovery exports and do not rely on alpha builds for critical communications.

## Chat and presence

- Presence copy now distinguishes a fresh online peer, a peer seen within the last minute, a peer seen earlier today, yesterday, or on an earlier date, and an offline session. The header no longer claims a peer is online when the session itself is offline.
- Presence dots accept an explicit color, so idle and offline states do not reuse the online green.
- Message time uses tabular figures and a medium weight, so consecutive timestamps align instead of jittering.
- The quoted-message accent, forwarded marker, grouped-bubble corners and media-overlay caption colors are preserved, with the caption now inheriting the bubble foreground instead of the page text color.

## Messaging, MLS and offline delivery

- Group frames remain durable across transport failures: `LoomGroupSession.send` stages the encrypted frame and its sealed local history, then attempts delivery without converting an unreachable Home Node into a send failure.
- The next `drain` retries staged frames, so reconnecting or reaching a gateway flushes the outbox without duplicate plaintext.
- Protocol errors (epoch conflicts, receipt mismatches, membership loss) still fail loudly so the group can recover or resynchronize.

## Build and signing status

Artifact filenames and manifests identify platform, architecture and signing mode. Android release builds use the existing protected production keystore through the `loom-release-signing` environment; the pipeline never creates or replaces that key. Unsigned-engineering APKs are not installable as-is. Windows and Linux desktop packages are unsigned. macOS packages are ad-hoc signed and are not Developer ID signed or notarized. Do not interpret a successful compile as a production signing or independent security-audit result.

Keep identity and recovery backups before upgrading. See the README and compatibility documentation before connecting older installations.
