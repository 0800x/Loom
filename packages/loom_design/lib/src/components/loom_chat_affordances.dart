import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../loom_accessibility.dart';
import '../loom_icons.dart';
import '../loom_theme.dart';
import '../loom_tokens.dart';
import 'loom_route_thread.dart';

/// Pill label that marks the day of the messages below it. Callers place it
/// with a 16dp gap (chat spec: date chips 16).
class LoomStickyDateChip extends StatelessWidget {
  const LoomStickyDateChip({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    return Semantics(
      header: true,
      label: label,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: p.surfaceElevated,
          borderRadius: BorderRadius.circular(LoomRadii.pill),
          border: Border.all(color: p.border),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: LoomSpacing.sm,
            vertical: LoomSpacing.xxs,
          ),
          child: Text(
            label,
            style: Theme.of(
              context,
            ).textTheme.labelMedium?.copyWith(color: p.textSecondary),
          ),
        ),
      ),
    );
  }
}

/// Hairline with a label that separates read history from unread messages.
class LoomUnreadDivider extends StatelessWidget {
  const LoomUnreadDivider({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final style = Theme.of(
      context,
    ).textTheme.labelMedium?.copyWith(color: p.primary);
    return Semantics(
      label: label,
      container: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: LoomSpacing.xs),
        child: Row(
          children: [
            Expanded(child: Divider(color: p.primary, thickness: 1)),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: LoomSpacing.sm),
              child: Text(label, style: style),
            ),
            Expanded(child: Divider(color: p.primary, thickness: 1)),
          ],
        ),
      ),
    );
  }
}

/// Floating jump-to-latest control. Fades and scales in with
/// [LoomMotion.fast] when [visible]; under reduce-motion it only cross-fades.
/// The badge keeps a 48dp touch target.
class LoomScrollToBottomBadge extends StatelessWidget {
  const LoomScrollToBottomBadge({
    required this.visible,
    required this.onPressed,
    required this.semanticsLabel,
    this.unreadCount = 0,
    super.key,
  });

  final bool visible;
  final VoidCallback onPressed;
  final String semanticsLabel;

  /// Messages that arrived while the list was scrolled away; shown as a dot
  /// count when positive.
  final int unreadCount;

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final duration = LoomMotion.durationOf(
      context,
      LoomMotion.fast,
      crossFade: true,
    );
    final label =
        unreadCount > 0 ? '$semanticsLabel, $unreadCount' : semanticsLabel;
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: duration,
        curve: LoomMotion.standard,
        child: AnimatedScale(
          scale: visible ? 1 : .8,
          duration: duration,
          curve: LoomMotion.emphasized,
          child: Semantics(
            button: true,
            label: label,
            excludeSemantics: true,
            child: Material(
              color: p.surfaceElevated,
              shape: CircleBorder(side: BorderSide(color: p.border)),
              elevation: 0,
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: onPressed,
                child: SizedBox.square(
                  dimension: LoomSizing.minTouch,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(LoomIcons.keyboard_arrow_down_rounded,
                          color: p.textPrimary),
                      if (unreadCount > 0)
                        Positioned(
                          top: LoomSpacing.xxs,
                          right: LoomSpacing.xxs,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: p.primary,
                              borderRadius:
                                  BorderRadius.circular(LoomRadii.pill),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: LoomSpacing.xxs,
                              ),
                              child: Text(
                                '$unreadCount',
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: p.onPrimary),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Failed-message affordance: a short horizontal shake over
/// [LoomMotion.base] each time [shake] turns true. Under reduce-motion the
/// shake is skipped entirely; the failure state still reads from the icon and
/// label.
class LoomShake extends StatefulWidget {
  const LoomShake({required this.child, this.shake = false, super.key});

  final Widget child;
  final bool shake;

  @override
  State<LoomShake> createState() => _LoomShakeState();
}

class _LoomShakeState extends State<LoomShake>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: LoomMotion.base,
  );

  @override
  void initState() {
    super.initState();
    if (widget.shake) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _run());
    }
  }

  @override
  void didUpdateWidget(covariant LoomShake oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.shake && !oldWidget.shake) _run();
  }

  void _run() {
    if (!mounted) return;
    if (LoomAccessibility.fromContext(context).reduceMotion) return;
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          final t = _controller.value;
          // Three decaying swings across the animation, starting and ending at 0.
          final dx = (t == 0 || t >= 1)
              ? 0.0
              : math.sin(t * math.pi * 6) * 8 * (1 - t);
          return Transform.translate(offset: Offset(dx, 0), child: child);
        },
      );
}

/// Width of one reaction slot in [LoomReactionPicker]; equal to the 48dp touch
/// target minimum minus the 4dp breathing room on each side.
const double kLoomReactionSlot = 44;

/// Row of quick reactions. A tap picks the reaction under the finger. A
/// horizontal drag highlights the reaction under the finger (with a selection
/// haptic on each change) and picks it on release.
class LoomReactionPicker extends StatefulWidget {
  const LoomReactionPicker({
    required this.reactions,
    required this.onSelected,
    this.semanticsLabel,
    super.key,
  });

  final List<String> reactions;
  final ValueChanged<String> onSelected;
  final String? semanticsLabel;

  @override
  State<LoomReactionPicker> createState() => _LoomReactionPickerState();
}

class _LoomReactionPickerState extends State<LoomReactionPicker> {
  int? _highlight;

  int? _indexAt(double dx) {
    final index = (dx / kLoomReactionSlot).floor();
    if (index < 0 || index >= widget.reactions.length) return null;
    return index;
  }

  void _setHighlight(int? next) {
    if (next == _highlight) return;
    setState(() => _highlight = next);
    if (next != null) LoomHaptics.selection();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final reduce = LoomAccessibility.fromContext(context).reduceMotion;
    return Semantics(
      container: true,
      label: widget.semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (details) {
          final index = _indexAt(details.localPosition.dx);
          if (index != null) widget.onSelected(widget.reactions[index]);
        },
        onHorizontalDragStart: (details) =>
            _setHighlight(_indexAt(details.localPosition.dx)),
        onHorizontalDragUpdate: (details) =>
            _setHighlight(_indexAt(details.localPosition.dx)),
        onHorizontalDragEnd: (_) {
          final index = _highlight;
          setState(() => _highlight = null);
          if (index != null) widget.onSelected(widget.reactions[index]);
        },
        onHorizontalDragCancel: () => setState(() => _highlight = null),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: p.surfaceElevated,
            borderRadius: BorderRadius.circular(LoomRadii.pill),
            border: Border.all(color: p.border),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: LoomSpacing.xxs),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < widget.reactions.length; i++)
                  AnimatedScale(
                    scale: _highlight == i ? 1.25 : 1,
                    duration: reduce ? Duration.zero : LoomMotion.fast,
                    curve: LoomMotion.emphasized,
                    child: SizedBox(
                      width: kLoomReactionSlot,
                      height: kLoomReactionSlot,
                      child: Center(
                        child: Text(
                          widget.reactions[i],
                          style: const TextStyle(fontSize: 24),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One row of the message action list shown under the overlay.
@immutable
class LoomMessageOverlayAction {
  const LoomMessageOverlayAction({
    required this.label,
    required this.icon,
    required this.onSelected,
    this.destructive = false,
  });

  final String label;
  final IconData icon;
  final VoidCallback onSelected;

  /// Destructive actions use the critical color.
  final bool destructive;
}

/// Long-press overlay: reactions above the message [preview], the action list
/// below it. The scrim uses the palette scrim. Picking a reaction or an action
/// closes the overlay first and then calls back.
Future<void> showLoomMessageOverlay(
  BuildContext context, {
  required Widget preview,
  required List<String> reactions,
  required ValueChanged<String> onReact,
  required List<LoomMessageOverlayAction> actions,
  required String closeLabel,
}) {
  LoomHaptics.light();
  final p = context.loom;
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: closeLabel,
    barrierColor: p.scrim,
    transitionDuration: LoomMotion.durationOf(
      context,
      LoomMotion.fast,
      crossFade: true,
    ),
    pageBuilder: (dialogContext, _, __) {
      final dp = dialogContext.loom;
      // InkWell rows need a Material ancestor; the dialog route has none.
      return Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(LoomSpacing.md),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: LoomReactionPicker(
                        reactions: reactions,
                        onSelected: (emoji) {
                          Navigator.of(dialogContext).pop();
                          onReact(emoji);
                        },
                      ),
                    ),
                    const SizedBox(height: LoomSpacing.md),
                    preview,
                    const SizedBox(height: LoomSpacing.md),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: dp.surfaceElevated,
                        borderRadius: BorderRadius.circular(LoomRadii.surface),
                        border: Border.all(color: dp.border),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final action in actions)
                            InkWell(
                              onTap: () {
                                Navigator.of(dialogContext).pop();
                                action.onSelected();
                              },
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: LoomSizing.minTouch,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: LoomSpacing.md,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        action.icon,
                                        color: action.destructive
                                            ? dp.critical
                                            : dp.textSecondary,
                                      ),
                                      const SizedBox(width: LoomSpacing.sm),
                                      Expanded(
                                        child: Text(
                                          action.label,
                                          style: TextStyle(
                                            color: action.destructive
                                                ? dp.critical
                                                : dp.textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (transitionContext, animation, _, child) {
      final reduce =
          LoomAccessibility.fromContext(transitionContext).reduceMotion;
      final fade =
          CurvedAnimation(parent: animation, curve: LoomMotion.standard);
      if (reduce) return FadeTransition(opacity: fade, child: child);
      return FadeTransition(
        opacity: fade,
        child: ScaleTransition(
          scale: Tween<double>(begin: .96, end: 1).animate(
            CurvedAnimation(parent: animation, curve: LoomMotion.emphasized),
          ),
          child: child,
        ),
      );
    },
  );
}

/// Message details: the real delivery and route steps for one message. Callers
/// build [steps] only from known delivery state; this sheet never invents hops.
Future<void> showLoomMessageInfoSheet(
  BuildContext context, {
  required String title,
  required List<LoomRouteStep> steps,
  String? emptyLabel,
}) =>
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final p = sheetContext.loom;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              LoomSpacing.md,
              0,
              LoomSpacing.md,
              LoomSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(sheetContext).textTheme.titleMedium?.copyWith(
                        color: p.textPrimary,
                      ),
                ),
                const SizedBox(height: LoomSpacing.md),
                if (steps.isEmpty)
                  Text(
                    emptyLabel ?? '',
                    style: TextStyle(color: p.textSecondary),
                  )
                else
                  LoomRouteThread(steps: steps),
              ],
            ),
          ),
        );
      },
    );

/// Chat-list row shown while the connection is not healthy. The dot uses the
/// connectivity color when online and the warning color otherwise; the label
/// carries the meaning. The row is a live region so screen readers hear
/// changes.
class LoomConnectivityRow extends StatelessWidget {
  const LoomConnectivityRow({
    required this.label,
    required this.online,
    this.detail,
    super.key,
  });

  final String label;
  final bool online;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final theme = Theme.of(context);
    return Semantics(
      liveRegion: true,
      label: detail == null ? label : '$label. $detail',
      child: Container(
        constraints: const BoxConstraints(minHeight: LoomSizing.minTouch),
        padding: const EdgeInsets.symmetric(
          horizontal: LoomSpacing.md,
          vertical: LoomSpacing.xs,
        ),
        decoration: BoxDecoration(
          color: p.surfaceMuted,
          borderRadius: BorderRadius.circular(LoomRadii.control),
          border: Border.all(color: p.border),
        ),
        child: Row(
          children: [
            Container(
              width: LoomSpacing.xs,
              height: LoomSpacing.xs,
              decoration: BoxDecoration(
                color: online ? p.connectivity : p.warning,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: LoomSpacing.sm),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: p.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (detail != null)
                    Text(
                      detail!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: p.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
