# Chat UX: motion system, interactions, decisions

Status: partial and unverified. The Dart/Flutter SDK could not be installed in
this environment (storage.googleapis.com and pub.dev are unreachable), so
nothing here was compiled, run, or screenshotted. Every change was reviewed
line by line and checked with a bracket-balance scan and a parser-error diff
against `main`. Run `flutter analyze` and `flutter test` before trusting it.

## Motion tokens (`LoomMotion`, packages/loom_design/lib/src/loom_tokens.dart)

| Token | Value | Use |
| --- | --- | --- |
| `instant` | 90ms | press feedback, text clear |
| `fast` | 140ms | icon swaps, read pop, scroll-to-bottom appear |
| `base` | 220ms | receive slide, reply strip, swipe pop |
| `emphasizedDuration` | 340ms | scroll to target, route line draw, hero |
| `slow` | 520ms | reserved |
| `typingLoop` | 900ms | typing dots wave |
| `reducedFade` | 100ms | max cross-fade under reduce-motion |
| `standard` | easeOutCubic | general |
| `emphasized` | Cubic(0.2, 0, 0, 1) | entrances, swaps |
| `exit` | easeInCubic | exits |
| `spring` | mass 1, stiffness 420, damping 26 | swipe spring-back, pop |

`LoomMotion.durationOf(context, d, crossFade:)` returns `d`, or zero, or a
≤100ms cross-fade under reduce-motion (platform `disableAnimations` or the app
override). Legacy names (`micro`, `component`, `route`, `choreography`) alias the
new values so existing call sites keep compiling.

`LoomHaptics`: `selection()` (thresholds, toggles), `light()` (lift, send),
`medium()` (destructive). Haptics are not motion, so they stay on under
reduce-motion. The app has no separate haptics toggle to honor.

## Interaction specs (implemented)

- **Swipe to reply** (`LoomSwipeToReply`, loom_messaging.dart)
  - Displayed offset = `72 * (1 - exp(-d / 72))` (`loomRubberBand`), d = finger
    travel toward the reply direction (end edge LTR, start edge RTL).
  - Arms at a displayed offset of 56dp (≈108dp of finger travel). Arming fires
    `LoomHaptics.selection()` and a 1 → 1.15 → 1 pop of the reply affordance.
  - Release at or beyond the threshold calls `onReply`; the message is never
    removed. Release before the threshold does nothing. Both spring back with
    `LoomMotion.spring` (reduce-motion: jump to 0).
  - Affordance: 32dp `primaryContainer` circle, `primaryStrong` reply glyph,
    scale .6 → 1 and alpha fade as the drag approaches the threshold.
  - Disabled (no gesture installed) when `onReply` is null.
- **Read receipt** (`_DeliveryIcon`): the indicator is its own stateful widget.
  A transition into `read` runs a 1 → 1.15 → 1 pop over `base`. Tick changes
  rebuild only this widget.
- **Double-tap quick reaction** (`_QuickTapHost`): the emoji burst starts at the
  tap position, floats up 40dp, scales .4 → 1.4 with `easeOutBack`, and fades
  over 700ms.
- **Route thread** (`LoomRouteThread`, loom_route_thread.dart): 12dp nodes
  joined by a 2dp line that draws top to bottom over 340ms (instant under
  reduce-motion). Steps are passed in by the caller and built only from real
  delivery and transport fields. Failed hops use critical color, a ring shape,
  and an optional retry button (48dp target).
- **Typing indicator**: the wave loop is now `LoomMotion.typingLoop` (900ms),
  static under reduce-motion.

## Decisions

1. **Threshold is on the displayed offset (56dp), not raw finger travel.**
   The spec gives both the rubber-band formula and the 56dp threshold, which
   together imply ~108dp of finger travel. I kept the displayed value so the
   threshold reads in the same units as the affordance.
2. **Double-tap still waits the platform double-tap window, on bubbles without
   `onTap` only.** A `DoubleTapGestureRecognizer` makes single taps wait by the
   framework's double-tap delay. Single taps on links, photos and selection are
   not affected because those bubbles have their own handlers. Removing the wait
   entirely would also remove double-tap, so I kept the existing scheme.
3. **Horizontal-vs-vertical arbitration is delegated to Flutter's gesture arena**
   (the horizontal recognizer loses to a vertical scroll when the vertical
   movement dominates). The exact `dx > 2*dy` rule after 8dp slop is not
   implemented as a custom rule.
4. **`LoomMotion.emphasized` curve changed** from `Cubic(0.2, 0.8, 0.2, 1)` to
   `Cubic(0.2, 0, 0, 1)` to match the spec. Every call site inherits it.
5. **`LoomMotion.spring` is a `SpringDescription`**, driven through
   `AnimationController.animateWith(SpringSimulation(...))`.
6. **Debug-only `kDebugMode` gate** for the Design Lab is in
   `apps/loom/lib/app/dev_surface_policy.dart` (see redesign-decisions.md).

## Not implemented in this pass (open)

These parts of the chat-UX brief are not done. They need a runnable Flutter
environment to build and verify, and were not started rather than stubbed:

- Part 2 layout: inline floating meta, reaction pills overlapping the bubble
  edge, grouping gaps, unread divider, sticky date chip.
- Part 3 send/receive motion, scroll-to-bottom button, opening at first unread,
  message highlight pulse.
- Part 4 long-press lift and blur overlay, reaction bar with magnify, action
  menu, selection mode, media hero, failed-message shake.
- Part 5 header morph, pinned bar, composer attachment tray and mic/send morph,
  voice recording chrome, empty-state art, skeleton loading, offline banner.
- Part 7 chat-list row, and mounting the route thread in a message-info sheet.
  `LoomRouteThread` exists and is tested, but no sheet calls it yet.
- Part 8 desktop hover toolbar and keyboard navigation.
- Chat Motion Lab in the debug Design Lab.
- Goldens, screenshots, the profile-mode frame benchmark, and before/after
  captures.

## Performance notes

- Bubbles already sit behind `RepaintBoundary`. The swipe offset uses
  `Transform.translate` (no layout), and the affordance rebuilds only through
  its own `AnimatedBuilder`.
- The delivery indicator rebuilds alone on tick changes.
- No profile-mode benchmark was run. The 2,000-message frame budget is
  unmeasured.

## Tests added or updated

- `packages/loom_design/test/chat_motion_test.dart` (new): rubber-band math and
  monotonicity, the 108dp threshold point, reduce-motion collapse and cross-fade
  cap, token values, swipe threshold (LTR and RTL loop in
  `message_gesture_test.dart`), reduce-motion reply, route-thread known steps,
  retry, and empty and no-callback cases.
- `packages/loom_design/test/message_gesture_test.dart`: 60dp drag no longer
  replies. The 150dp drag does. Transform check replaces the old
  `AnimatedContainer` lookup.
- `apps/loom/test/chat_layout_ux_test.dart`: drag increased 100dp → 160dp.

None of these tests has been run.
