# Chat UX

This file records the chat interaction specs as implemented, the decisions
taken where the brief was ambiguous, and what remains open. Status words are
exact: **CI-verified** means a green GitHub Actions run on the branch HEAD
proved it; **wired** means the code path is connected but has not been
exercised by a green run yet; **open** means not done.

## Geometry (4dp grid)

- Chat horizontal padding 12; group gap 2; gap between groups 10; date chips
  16 from the surrounding content.
- Bubble max width 80% of the pane on mobile, and 65% capped at
  `LoomSizing.messageMax` (600) on desktop.
- Bubble radius 20 with a 6dp tail (`LoomRadii.bubble`, `LoomRadii.bubbleTail`).
- Outgoing bubbles stay on the same physical edge in LTR and RTL.

## Motion and haptics

- Durations, curves, and springs come from `LoomMotion` (90 / 140 / 220 / 340 /
  520ms; `emphasized` = Cubic(0.2, 0, 0, 1); spring mass 1, stiffness 420,
  damping 26). Colors come from `LoomPalette`. Haptics come from `LoomHaptics`.
- Exempt literals, each documented in the source:
  - Repeating loops keep their period as a literal: recording pulse 850ms,
    playback loops 900ms and 1800ms, the interactions pulse 1800ms, and the
    location status pulse 1600ms.
  - `kLoomSwipeSettle` is 260ms, as the spec requires.
  - Staggered entrances are composites (`280 + 35·order`) and stay literal.
  - The hold-to-record long-press threshold is 200ms. It is a gesture
    threshold, not an animation, so it is not a motion token.
- Reduce-motion is honored through `LoomAccessibility` and
  `LoomMotion.durationOf`. Haptics stay on under reduce-motion because they
  are not motion.
- `LoomHaptics`: `selection()` (thresholds, toggles, picker ticks), `light()`
  (lift, send), `medium()` (destructive).

## Interaction specs

- **Swipe to reply** (`LoomSwipeToReply`, `loom_messaging.dart`) — *CI-verified*
  (`message_gesture_test.dart`, `chat_motion_test.dart`).
  - Raw finger travel toward the reply edge (end edge LTR, start edge RTL) is
    `d`. Displayed offset = `80 · (1 − exp(−d / 80))`, capped at 80.
  - The threshold fires at **64dp of raw travel**, which is about 44dp of
    displayed offset. Crossing it fires `LoomHaptics.selection()` and a pop of
    the reply affordance.
  - Horizontal intent: the drag starts after 8dp of slop and only counts as a
    swipe when `dx > 2·dy`. Vertical scroll keeps the gesture.
  - Release at or beyond the threshold calls `onReply`. The message is never
    removed. Both paths settle with `LoomMotion.spring` over 260ms; under
    reduce-motion the offset jumps to 0.
- **Double tap and triple tap** (`_QuickTapHost`, `loom_messaging.dart`) —
  *CI-verified* (`quick_reactions_test.dart`).
  - Raw `Listener` events detect the second and third tap: 250ms window, taps
    less than 40dp apart.
  - The first tap fires its action **immediately**. It does not wait for a
    possible second tap.
  - A recognized double tap fires the quick reaction at the tap position and
    suppresses the second tap's action. Triple tap is supported and reports
    tap count 3.
  - Taps on links, photos, and selection still reach their own handlers.
- **Read receipt** (`_DeliveryIcon`) — *CI-verified* as part of the layout
  suite. A transition into `read` runs a 1 → 1.15 → 1 pop over `base`. Tick
  changes rebuild only this widget.
- **Quick-reaction burst**: floats up 40dp, scales .4 → 1.4 with
  `LoomMotion.overshoot`, fades over `LoomMotion.burst` (700ms).
- **Failed-message shake** (`LoomShake`, `loom_chat_affordances.dart`) —
  *CI-verified* (`chat_affordances_test.dart`). Three decaying swings of 8dp
  over `base`. Skipped entirely under reduce-motion; the failure still reads
  from the icon and the label.
- **Reaction picker** (`LoomReactionPicker`) — *CI-verified*. A tap picks the
  reaction under the finger. A horizontal drag highlights the reaction under
  the finger, with a selection haptic on each change, and picks it on release.
  Dragging off the row picks nothing.
- **Long-press overlay** (`showLoomMessageOverlay`) — *CI-verified* as a
  component. Reactions above the message preview, the action list below, and
  the palette scrim behind them. Choosing an action or reaction closes the
  overlay and then calls back. Destructive actions use the critical color.
- **Message info** (`showLoomMessageInfoSheet`) — *CI-verified* as a
  component; *wired* into the message action list as "Message info". It shows
  only real record fields: the creation time, and for the sender the stored
  delivery state (queued, sending, sent, delivered, read, or not delivered).
  No route hop is invented. `LoomRouteThread` is mounted here, so it now has a
  caller. A message with no known steps shows the empty label instead.
- **Latest-messages badge** (`LoomScrollToBottomBadge`) — *CI-verified* as a
  component; *wired* to the existing jump-to-latest control. It keeps the
  existing show threshold (scroll offset above 160) and the same scroll logic,
  and adds a 48dp target and a count badge.
- **Date chip** (`LoomStickyDateChip`) — *CI-verified* as a component. The
  message list already shows day labels; the chip styling now comes from the
  component.
- **Unread divider** (`LoomUnreadDivider`) — *CI-verified* as a component;
  *open* in the message list. It needs a list-index mapping for the reversed
  list. The conversation's `unreadCount` exists, but a safe mapping has not
  been wired.
- **Connectivity row** (`LoomConnectivityRow`) — *CI-verified* as a component,
  with a live region for screen readers. Its use in the chat list is *open*.
- **Route thread** (`LoomRouteThread`) — *CI-verified*. 12dp nodes joined by a
  2dp line that draws top to bottom over 340ms (instant under reduce-motion).
  Failed hops use the critical color, a ring shape, and an optional retry
  button with a 48dp target.
- **Typing indicator**: the wave loop is `LoomMotion.typingLoop` (900ms),
  static under reduce-motion.

## Decisions

1. **Swipe threshold on raw finger travel (64dp), displayed offset capped at
   80.** This supersedes the earlier 72 / 56 model and the ~108dp travel note.
   The brief specifies the formula `80·(1 − exp(−raw/80))` and the raw
   threshold, so the threshold is defined on the finger, not on the displayed
   offset.
2. **Double tap does not delay the first tap.** The earlier platform
   double-tap recognizer made every single tap wait the framework's double-tap
   window. The raw `Listener` approach removes that delay. The cost is that
   the first tap has already fired when a second tap arrives. A double tap
   therefore suppresses the second action and adds only the reaction.
3. **Horizontal-vs-vertical arbitration uses the explicit `dx > 2·dy` rule
   after 8dp of slop**, in addition to Flutter's gesture arena.
4. **`LoomMotion.emphasized` is `Cubic(0.2, 0, 0, 1)`.** Every call site
   inherits it.
5. **`LoomMotion.spring` is a `SpringDescription`**, driven through
   `AnimationController.animateWith(SpringSimulation(...))`.
6. **Design Lab is debug-only** (`kDebugMode`), gated in
   `apps/loom/lib/app/dev_surface_policy.dart`.
7. **Message info shows only stored fields.** The brief's route thread needs
   real hop data. The record has a delivery state and a creation time, and no
   per-hop history, so the sheet shows those and nothing else.
8. **The existing jump-to-latest control is kept** and restyled with the new
   badge component, instead of adding a second control.

## Not done (open)

These items are in the brief but are not complete. Each is listed here
because it is not verified by CI yet, or was not started.

- Unread divider mounted in the list (see above).
- Long-press overlay mounted on bubbles (the component exists; the bubble
  long-press still opens the existing action sheet).
- Media Hero, selection-mode polish, and the failed-message shake on real
  failed bubbles.
- Header morph, pinned bar, composer attachment tray, voice recording chrome,
  empty and loading states, offline banner, and chat-list connectivity row.
- Desktop hover toolbar and keyboard navigation.
- Chat Motion Lab in the debug Design Lab.
- The 2,000-message frame benchmark on CI.

## Tests

- `packages/loom_design/test/chat_motion_test.dart`: rubber-band math and
  monotonicity, the 64dp raw threshold, reduce-motion collapse, token values,
  route-thread known steps, retry, and empty and no-callback cases.
- `packages/loom_design/test/chat_affordances_test.dart`: date chip, unread
  divider, scroll badge (hidden and visible, with count), failed-message shake
  (and reduce-motion skip), reaction picker (tap, drag, drag off the row),
  overlay (action and reaction), message info (real steps only, and the empty
  state), connectivity live region, and a 320dp, 200% text-scale overflow
  check.
- `packages/loom_design/test/message_gesture_test.dart`: LTR and RTL swipe
  threshold at 64dp raw, with a short drag that does not reply.
- `apps/loom/test/quick_reactions_test.dart`: double tap reports two and bursts
  the heart; triple tap reports two then three immediately; a slow single tap
  reports nothing; a selection tap takes precedence over quick reactions; and
  long-press actions still work alongside quick taps.
- `apps/loom/test/chat_layout_ux_test.dart`: a 160dp raw drag crosses the 64dp
  threshold and replies once.
- `apps/loom/test/recording_lifecycle_test.dart`: the hold-to-record threshold
  is 200ms again. A LoomMotion migration had changed it to 220ms and broke this
  test.

Goldens are generated on the CI Linux runner through the `update-goldens`
mode of `design-check.yml`, and captures are committed by `commit-captures`.
Their status is recorded in `docs/design/redesign-decisions.md`.
