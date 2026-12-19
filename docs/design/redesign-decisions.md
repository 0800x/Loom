# Loom visual redesign: decisions and status

## Branch
The session branch is `arena/9114245d-loom`, not `main`. The working agreement for this
session requires all work to stay on that branch, so the redesign is committed there.
Merging to `main` is left to the user.

## Environment limits
- The sandbox has no Flutter SDK and no Go toolchain, and pub.dev and storage.googleapis.com
  are unreachable. Dart analysis, tests, and golden regeneration therefore run only on GitHub
  Actions (`.github/workflows/design-check.yml`). Nothing in this file is "proven" unless a
  green CI run on the branch HEAD says so.
- Logs and artifacts of CI runs are not always downloadable from the sandbox. Each analyze
  run publishes `ci-reports/analyze-test.txt` back to the branch through
  `scripts/ci-report-push.sh`.
- No device or emulator. Screenshots come from the CI capture job.

## Part 0: audit classification
- (a) palette: `loom_theme.dart` (all tokens), `loom_tokens.dart`, `appearance_panel.dart` preview.
- (b) migrated to tokens: bubbles, delivery and read receipts (`readReceiptBlue` removed),
  avatars (blue/warm defaults removed), settings tiles (Telegram rainbow → one style),
  connectivity pill, call controls, navigation selection, dialog, glass sheen, surface
  motion barrier, location and cache warnings (amber → `warning`), wallpapers, onboarding gradient,
  landing page, TUI.
- (c) fixed exceptions (kept): `Colors.white` / `Colors.black` on photo, video, camera,
  gallery, image editor, and call-stage overlays. Also the glass `ShaderMask` alpha
  gradient (a mask, not a color) and the QR code black on white.

## Part 1: palette
- Values follow the spec exactly. Contrast checks all pass (see `color-system.md`).
  No lightness shifts were needed.
- `ColorScheme` is built explicitly; `fromSeed` is removed. The accent overrides `primary` directly.
- `readReceiptBlue` is removed. Read receipts use `primary`.

## Part 2: chat
- Bubble geometry: radius 20, sender-side corner 6 via `BorderRadiusDirectional`, no tail.
  Grouped bubbles get the small join-side corner. Max width 78% mobile, and 65% capped at 520dp
  on expanded/ultra-wide windows.
- Outgoing bubble = `bubbleOutgoing` with no border. Incoming = white (or `bubbleIncoming`) with a 1px `border`.
- Links use `primaryStrong` (overlay bubbles keep white).
- Queued messages use a solid `textMuted` outline plus the clock icon. **Dashed outline is
  deferred:** I removed the custom dashed `BoxBorder` after reviewing its API against Flutter.
- Not done in this pass: header/composer restyle to the spec, route-status chip, unread
  divider styling, skeletons, and the typing-indicator restyle (it already uses primary).

## Part 3: Route Thread
- Added the `LoomRouteKind` enum, `routeColor()`, a per-message route glyph slot in the meta row,
  and `loomRouteIcon()` (distinct icons per route). The glyph appears only when the caller passes a
  real route. Nothing is fabricated.
- **Not done:** the Route bottom sheet timeline and the chat-list connectivity chip. These need
  transport data wired from the messaging layer.

## Part 4: wallpapers
- `loom-doodles.png` is removed, along with its pubspec entry.
- New procedural `LoomThreadPattern` (warp / weave / knots) via `CustomPainter`, at 6% alpha.
- Styles: `weave` (default), `warp`, `knots`, `solid`, `gradient`, `photo`.
  OLED resolves weave to solid.
- Legacy ids migrate in `LoomWallpaper.fromJson`: pattern→weave, plain→solid, the color ramps→gradient.
  Tests updated.

## Part 5: logo
- Generated the mark with the image tool. Prompt matches the spec, and the mark is green on white.
  Variants were derived by ImageMagick recoloring of the generated master:
  `assets/brand/png/loom-mark-green-1024.png`, `loom-mark-white-on-green-1024.png`,
  `loom-mark-on-dark-1024.png`, `loom-mark-mono-1024.png`, `loom-app-icon-1024.png`,
  `favicon-16/32/48.png`.
- In-app PNGs: `loom_logo_light.png` (emerald), `loom_logo.png` (mint, dark), `loom_launcher.png`.
  The server favicon uses the app icon. `icon.png` and `assets/brand/loom-logo.png` are also replaced.
- The generated mark is raster and is not identical to the old vector geometry. The source SVG
  `loom-mark.svg` now uses white on `#0B7D57`. Running the script regenerates the native icons from it.
- Persian text is not in any generated image.
- **Not done:** `scripts/generate-client-icons.cjs` still rasterizes the SVG with sharp
  (not run here). Run `node scripts/generate-client-icons.cjs` after `npm i sharp`.
  Android launcher colors are updated to `#0B7D57` background and white foreground.

## Part 6–7: node UI and page
- `loom_node_ui` uses `LoomTheme` tokens, so it inherits the palette.
- Landing page: CSS variables on `:root`, a `prefers-color-scheme: dark` block guarded by
  `:root:not([data-theme="light"])`, and `:root[data-theme="dark"]`. Theme-color is `#FFFFFF`, with a dark
  variant `#0D1512`. Shadows are tinted with the shadow token. The landing test asserts the new values.

## Part 8: TUI
- `theme.go` uses the new palette and `NO_COLOR` support: selection uses reverse video, and
  badges keep their text. Hex colors are downsampled by lipgloss to 16 colors.
- **Not done:** status glyphs (● ▲ ✕ ✓) in the rendered labels. Glyphs require touching each call site.

## Part 9–10
- Directional geometry for bubbles, quote bars, and overlays. Shared typography keeps Vazirmatn.
  Line height is 1.55 for body, a compromise between the Persian and Latin targets.
- Design Lab is already excluded from release builds (`dev_surface_policy.dart`). The
  "debug only" label sits behind that flag.
- Not done: 200% type audit, 48dp target audit, and desktop chrome restyle.

## Status (current)

Proven by CI on the branch (see the run links in the final summary):
- `flutter analyze --fatal-infos` and all tests pass for `apps/loom`, `packages/loom_design`,
  and the other Dart packages (analyze-test job).
- Captures, the Linux desktop build, and the Android APK build pass (captures, linux-desktop,
  android-apk jobs).
- The security hygiene workflow passes (validate-security-config, repository_audit, chaos_node).
- Banned legacy colors: no occurrence in the repository (`palette_contract_test` enforces this
  for source files, and the test list is stored reversed so it cannot match itself).
- Motion: durations, curves, and springs come from `LoomMotion`. Exempt literals are listed in
  `docs/design/chat-ux.md`.

Done in code and covered by tests, verified by CI:
- Swipe to reply at 64dp raw, displayed offset capped at 80, 260ms settle.
- Double tap with raw Listener events, first tap not delayed.
- New components in `loom_chat_affordances.dart`: date chip, unread divider, scroll badge,
  failed-message shake, reaction picker (tap and drag), long-press overlay, message info sheet,
  connectivity row. Tests in `chat_affordances_test.dart`, including 200% text scale on 320dp.
- Message info is reachable from the message action list and shows only stored delivery
  state and creation time.
- The jump-to-latest control uses the new scroll badge.

Not done (open items, stated plainly):
- The unread divider and the long-press overlay are built but not mounted in the message list
  or on bubbles.
- Media Hero, header morph, pinned bar, composer attachment tray, voice recording chrome, empty,
  loading, and offline states, and the chat-list connectivity row are not mounted.
- `LoomChatRow`, desktop hover toolbar, and keyboard navigation are not built.
- The 2,000-message frame benchmark and the "Chat Motion Lab" in Design Lab are not built.
- Screens that still use `Colors.white` or `Colors.black` are the photo, video, and call
  overlays (accepted exception class).
- `scripts/generate-client-icons.cjs` still needs `npm i sharp` before it can run.

Git: all work is on `arena/9114245d-loom`. Nothing was merged or pushed to `main` by direct
commit. Merge is handled in the final step, using a pull request.
