# Loom color system (2026 redesign)

Identity: **white + one emerald**. White dominates light surfaces. Emerald
`#0B7D57` is the only brand color: primary actions, selection, outgoing bubbles,
links, focus, active navigation, and read receipts. Teal (`connectivity`) marks
presence and connectivity, never green. Dark and OLED use green-tinted neutrals.

Source of truth: `packages/loom_design/lib/src/loom_theme.dart` (`LoomTheme.lightPalette`,
`LoomTheme.darkPalette`, `LoomTheme.oledPalette`). The terminal and node page
mirror these values (`tools/loom_node_manager/theme.go`, `services/loom_server/src/http/landing_page.ts`).

## Token table

| Token | Light | Dark | OLED |
|---|---|---|---|
| background | #FFFFFF | #0D1512 | #000000 |
| surface | #FFFFFF | #131C18 | #070A09 |
| surfaceMuted | #F3F6F4 | #1A2420 | #0E1311 |
| surfaceElevated | #FFFFFF | #212D28 | #151B18 |
| textPrimary | #101814 | #EDF4F0 | #F1F7F3 |
| textSecondary | #4A5A52 | #A6B8AF | #A9BAB1 |
| textMuted | #5F6F67 | #81958B | #84988E |
| border | #101814 @10% | #FFFFFF @9% | #FFFFFF @10% |
| borderStrong | #101814 @20% | #FFFFFF @18% | #FFFFFF @20% |
| primary | #0B7D57 | #3FCB8E | #3FCB8E |
| primaryStrong | #086646 | #7FE3B5 | #7FE3B5 |
| primaryContainer | #DDF3E8 | #14382B | #0F2E23 |
| onPrimaryContainer | #06402B | #C9F2DF | #C9F2DF |
| onPrimary | #FFFFFF | #04221A | #04221A |
| secondary | #1F5C45 | #8FD9B8 | #8FD9B8 |
| connectivity (online) | #0E7C95 | #4FD1E8 | #4FD1E8 |
| success | #2E7D4F | #6FD39A | #6FD39A |
| warning | #9A5B00 | #E5AE4E | #E5AE4E |
| critical | #C2413B | #F2736B | #F2736B |
| info | #2F5F9E | #8DB4E8 | #8DB4E8 |
| routeNearby | #7A5AB8 | #BCA6F0 | #BCA6F0 |
| bubbleOutgoing | #D9F2E6 | #1C5A43 | #174D39 |
| onBubbleOutgoing | #0F1F18 | #F0FAF5 | #F0FAF5 |
| bubbleIncoming | #FFFFFF + 1px border | #1A2420 | #111614 |
| onBubbleIncoming | #101814 | #EDF4F0 | #EDF4F0 |
| shadow | #0E1A14 | #000000 | #000000 |
| scrim | #0A1410 @32% | #040A07 @55% | #000000 @62% |

Derived: `readReceipt` = primary; `online` = connectivity; `routeColor(HomeNode)` = primary,
Federation = info, LAN = connectivity, Nearby = routeNearby.

Avatar palette: 8 entries per theme (`avatarBackgrounds` / `avatarForegrounds`), chosen
deterministically from the user id. No blue default, no warm tones.

## Usage rules

- Green is never the only signal: pair it with an icon, shape, or label.
  Delivery: Queued (clock + outline), Accepted (one tick), Delivered (two ticks,
  textSecondary), Read (two ticks, primary), Failed (critical + retry icon).
- Success is distinct from brand green and always carries a check icon.
- Presence dot: teal with a 2dp `surface` ring.
- Focus ring: primary 2dp. Selection: primaryContainer. Ripple: primary at 10–12%.
- Fixed exceptions (not themed): photo/video/camera overlays use black and white
  scrims, the QR code stays black on white, and the call stage uses the dark palette.

## Contrast report

Computed with the WCAG 2.x relative-luminance formula (script run during the redesign).
Body text requires 4.5:1. Icons and graphics require 3:1.

| Pair | Light | Dark | OLED |
|---|---|---|---|
| textPrimary / background | 18.06 | 16.59 | 19.34 |
| textSecondary / surface | 7.30 | 8.37 | 9.79 |
| textMuted / surfaceMuted | 4.88 | 5.01 | 6.13 |
| onPrimary / primary | 5.14 | 8.12 | 8.12 |
| primaryStrong / primaryContainer | 6.02 | 8.32 | 9.45 |
| onBubbleOutgoing / bubbleOutgoing | 14.47 | 7.60 | 9.13 |
| onBubbleIncoming / bubbleIncoming | 18.06 | 14.27 | 16.37 |
| primaryStrong / bubbleOutgoing | 5.93 | 5.23 | 6.29 |
| primary / surface | 5.14 | 8.40 | 9.60 |
| critical / surface | 5.11 | 6.16 | 7.04 |
| warning / surface | 5.43 | 8.70 | 9.94 |
| info / surface | 6.46 | 8.14 | 9.30 |
| connectivity / surface | 4.84 | 9.63 | 11.00 |
| success / surface | 5.05 | 9.49 | 10.85 |

All pairs pass. `palette_contract_test.dart` asserts the same thresholds.
