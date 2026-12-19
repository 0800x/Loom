import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/gestures.dart'
    show DragStartBehavior, TapGestureRecognizer;
import 'package:flutter/services.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../loom_breakpoints.dart';
import '../loom_icons.dart';
import '../loom_surface_motion.dart';
import '../loom_chat_layout.dart';
import '../loom_accessibility.dart';
import '../loom_interactions.dart';
import '../loom_theme.dart';
import '../loom_tokens.dart';
import 'loom_component_models.dart';
import 'loom_chat_status.dart';
import 'loom_identity.dart';
import 'loom_links.dart';

class LoomChatRow extends StatelessWidget {
  const LoomChatRow({
    required this.name,
    required this.preview,
    required this.time,
    this.unread = 0,
    this.presence = false,
    this.presenceLabel,
    this.avatar,
    this.selected = false,
    this.muted = false,
    this.pinned = false,
    this.draft = false,
    this.typing = false,
    this.delivery = LoomDeliveryState.none,
    required this.draftLabel,
    required this.typingLabel,
    this.onTap,
    this.onTapWithOrigin,
    super.key,
  });

  final String name;
  final String preview;
  final String time;
  final int unread;
  final bool presence;

  /// Optional presence text ("online", "last seen 14:32") rendered before
  /// the timestamp. [presence] only controls the dot color.
  final String? presenceLabel;
  final Widget? avatar;
  final bool selected;
  final bool muted;
  final bool pinned;
  final bool draft;
  final bool typing;
  final LoomDeliveryState delivery;
  final String draftLabel;
  final String typingLabel;
  final VoidCallback? onTap;
  final ValueChanged<Rect?>? onTapWithOrigin;

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final avatarKey = GlobalKey();
    final previewColor = typing ? p.primaryStrong : p.textSecondary;
    final radius = BorderRadius.circular(LoomRadii.control);
    final compact = LoomChatLayoutScope.of(context) == LoomChatDensity.compact;
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: compact ? 1 : LoomSpacing.xxs / 2,
      ),
      child: Semantics(
        selected: selected,
        child: LoomPressable(
          enabled: onTap != null || onTapWithOrigin != null,
          child: InkWell(
            onTap: onTapWithOrigin != null
                ? () =>
                    onTapWithOrigin!(LoomOrigin.of(avatarKey.currentContext))
                : onTap,
            borderRadius: radius,
            // Selection surface animates per row: repaint scoped to the row.
            child: RepaintBoundary(
              child: AnimatedContainer(
                duration: LoomAccessibility.fromContext(context).reduceMotion
                    ? Duration.zero
                    : LoomMotion.component,
                constraints: BoxConstraints(
                  minHeight: compact ? 58 : LoomSizing.compactRowHeight,
                ),
                padding: EdgeInsets.symmetric(
                  horizontal: LoomSpacing.sm,
                  vertical: compact ? 5 : LoomSpacing.xs,
                ),
                decoration: BoxDecoration(
                  color: selected ? p.primaryContainer : Colors.transparent,
                  borderRadius: radius,
                  border: Border.all(
                    color: selected ? p.borderStrong : Colors.transparent,
                    width: LoomBorders.hairline,
                  ),
                ),
                child: RepaintBoundary(
                  child: Row(
                    children: [
                      KeyedSubtree(
                        key: avatarKey,
                        child: avatar ??
                            LoomAvatar(
                              label: name,
                              size: compact
                                  ? LoomSizing.compactAvatar
                                  : LoomSizing.avatar,
                              presence: presence,
                            ),
                      ),
                      const SizedBox(width: LoomSpacing.sm),
                      Expanded(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                                if (pinned) ...[
                                  Icon(
                                    LoomIcons.push_pin_outlined,
                                    size: LoomIconSize.micro,
                                    color: p.textMuted,
                                  ),
                                  const SizedBox(width: LoomSpacing.xxs),
                                ],
                                if (presenceLabel != null) ...[
                                  LoomPresenceIndicator(
                                    size: 7,
                                    color: presence ? null : p.textMuted,
                                    semanticLabel: presenceLabel,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    presenceLabel!,
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          color: presence
                                              ? p.connectivity
                                              : p.textMuted,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                                Text(
                                  time,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(color: p.textMuted),
                                ),
                              ],
                            ),
                            const SizedBox(height: LoomSpacing.xxs),
                            Row(
                              children: [
                                if (delivery != LoomDeliveryState.none) ...[
                                  _DeliveryIcon(state: delivery),
                                  const SizedBox(width: LoomSpacing.xxs),
                                ],
                                if (draft) ...[
                                  Text(
                                    draftLabel,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: p.critical,
                                          fontWeight: FontWeight.w700,
                                        ),
                                  ),
                                  const SizedBox(width: LoomSpacing.xxs),
                                ],
                                Expanded(
                                  child: Text(
                                    typing ? typingLabel : preview,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(color: previewColor),
                                  ),
                                ),
                                if (muted) ...[
                                  const SizedBox(width: LoomSpacing.xs),
                                  Icon(
                                    LoomIcons.volume_off_outlined,
                                    size: LoomIconSize.compact,
                                    color: p.textMuted,
                                  ),
                                ],
                                if (unread > 0) ...[
                                  const SizedBox(width: LoomSpacing.xs),
                                  Container(
                                    constraints: const BoxConstraints(
                                      minWidth: LoomIconSize.standard,
                                      minHeight: LoomIconSize.standard,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: LoomSpacing.xs,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: muted ? p.textMuted : p.primary,
                                      borderRadius: BorderRadius.circular(
                                        LoomRadii.pill,
                                      ),
                                    ),
                                    child: Text(
                                      unread > 99 ? '99+' : '$unread',
                                      style: TextStyle(
                                        color: p.onPrimary,
                                        fontSize: LoomTypeScale.labelSmall,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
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
        ),
      ),
    );
  }
}

/// Delivery glyph. It is its own widget, so a tick change rebuilds only this
/// indicator. Read receipts pop (1.0 → 1.15 → 1.0) once when they arrive.
class _DeliveryIcon extends StatefulWidget {
  const _DeliveryIcon({required this.state, this.neutral});
  final Color? neutral;
  final LoomDeliveryState state;

  @override
  State<_DeliveryIcon> createState() => _DeliveryIconState();
}

class _DeliveryIconState extends State<_DeliveryIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: LoomMotion.base,
  );

  @override
  void didUpdateWidget(covariant _DeliveryIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.state == LoomDeliveryState.read &&
        oldWidget.state != LoomDeliveryState.read &&
        !LoomAccessibility.fromContext(context).reduceMotion) {
      _pop.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _pop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final state = widget.state;
    final icon = switch (state) {
      LoomDeliveryState.queued => LoomIcons.schedule_rounded,
      LoomDeliveryState.sending => LoomIcons.sync_rounded,
      LoomDeliveryState.sent => LoomIcons.check_rounded,
      LoomDeliveryState.delivered ||
      LoomDeliveryState.read => LoomIcons.done_all_rounded,
      LoomDeliveryState.failed => LoomIcons.error_outline_rounded,
      LoomDeliveryState.none => LoomIcons.check_rounded,
    };
    final color = switch (state) {
      LoomDeliveryState.read => p.readReceipt,
      LoomDeliveryState.failed => p.critical,
      _ => widget.neutral ?? p.textMuted,
    };
    final reduce = LoomAccessibility.fromContext(context).reduceMotion;
    return AnimatedBuilder(
      animation: _pop,
      builder: (context, child) {
        final t = _pop.value;
        final pop = reduce ? 1.0 : 1 + .15 * math.sin(math.pi * t);
        return Transform.scale(scale: pop, child: child);
      },
      child: AnimatedSwitcher(
        duration: LoomMotion.durationOf(context, LoomMotion.fast),
        switchInCurve: LoomMotion.emphasized,
        switchOutCurve: LoomMotion.emphasized,
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.7, end: 1).animate(animation),
            child: child,
          ),
        ),
        child: Icon(
          icon,
          key: ValueKey<LoomDeliveryState>(state),
          size: LoomIconSize.compact,
          color: color,
        ),
      ),
    );
  }
}

class _QuickTapHost extends StatefulWidget {
  const _QuickTapHost({
    required this.child,
    this.onTap,
    this.onQuickTaps,
    this.emojiOf,
  });

  final Widget child;
  final VoidCallback? onTap;
  final ValueChanged<int>? onQuickTaps;
  final String? Function(int tapCount)? emojiOf;

  @override
  State<_QuickTapHost> createState() => _QuickTapHostState();
}

class _QuickTapHostState extends State<_QuickTapHost>
    with SingleTickerProviderStateMixin {
  int _taps = 0;
  Timer? _timer;
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );
  String? _burstEmoji;
  // Where the last tap landed; the burst starts here, not at bubble center.
  Offset _burstAt = Offset.zero;

  @override
  void dispose() {
    _timer?.cancel();
    _burst.dispose();
    super.dispose();
  }

  void _handleTap(Offset position) {
    if (widget.onTap != null) {
      widget.onTap!.call();
      return;
    }
    if (widget.onQuickTaps == null) return;
    _burstAt = position;
    _taps++;
    _timer?.cancel();
    if (_taps >= 3) {
      _fire(3);
      return;
    }
    // Two taps inside this window are a double tap. A slower single tap does
    // nothing — single taps belong to links, photos and selection.
    _timer = Timer(const Duration(milliseconds: 300), () {
      if (_taps >= 2) {
        _fire(_taps);
      } else {
        _taps = 0;
      }
    });
  }

  void _fire(int count) {
    _timer?.cancel();
    _timer = null;
    _taps = 0;
    widget.onQuickTaps?.call(count);
    final emoji = widget.emojiOf?.call(count);
    if (emoji != null) {
      HapticFeedback.selectionClick();
      if (!LoomAccessibility.fromContext(context).reduceMotion) {
        _burstEmoji = emoji;
        _burst.forward(from: 0);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.deferToChild,
      onTapUp: widget.onTap == null && widget.onQuickTaps == null
          ? null
          : (details) => _handleTap(details.localPosition),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          widget.child,
          if (widget.emojiOf != null)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _burst,
                  builder: (context, _) {
                    if (_burst.isDismissed ||
                        _burst.isCompleted ||
                        _burstEmoji == null) {
                      return const SizedBox.shrink();
                    }
                    final t = _burst.value;
                    final scale = 0.4 + 1.0 * Curves.easeOutBack.transform(t);
                    final lift = 40 * Curves.easeOut.transform(t);
                    return SizedBox.expand(
                      child: Stack(
                        clipBehavior: Clip.none,
                        children: [
                          Positioned(
                            left: _burstAt.dx - 28,
                            top: _burstAt.dy - 28,
                            child: Opacity(
                              opacity: (1 - t).clamp(0.0, 1.0),
                              child: Transform.translate(
                                offset: Offset(0, -lift),
                                child: Transform.scale(
                                  scale: scale,
                                  child: Text(
                                    _burstEmoji!,
                                    style: const TextStyle(fontSize: 46),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

_MessageDeliveryPresentation? _deliveryPresentation(String value) {
  const mappings = <String, (LoomDeliveryState, String)>{
    'Queued': (LoomDeliveryState.queued, 'Queued'),
    'Sending': (LoomDeliveryState.sending, 'Sending'),
    'Sent to Home Node': (LoomDeliveryState.sent, 'Sent'),
    'Delivered': (LoomDeliveryState.delivered, 'Delivered'),
    'Read': (LoomDeliveryState.read, 'Read'),
    'Failed': (LoomDeliveryState.failed, 'Failed'),
  };
  for (final entry in mappings.entries) {
    final suffix = ' · ${entry.key}';
    if (!value.endsWith(suffix)) {
      continue;
    }
    return _MessageDeliveryPresentation(
      time: value.substring(0, value.length - suffix.length),
      state: entry.value.$1,
      semanticLabel: entry.value.$2,
    );
  }
  return null;
}

/// Horizontal drag competes normally with the list's vertical recognizer;
/// trigger once on release, mirror for RTL, and never remove the message.
/// Swipe-to-reply travel limit, in displayed dp. The bubble never moves
/// further than this, however far the finger goes.
const double kLoomSwipeLimit = 72;

/// Displayed offset at which a reply arms (haptic tick + pop).
const double kLoomSwipeThreshold = 56;

/// Rubber-band resistance: the displayed offset approaches [limit] smoothly
/// instead of tracking the finger one-to-one. Negative distances give zero.
double loomRubberBand(double distance, {double limit = kLoomSwipeLimit}) {
  if (distance <= 0) return 0;
  return limit * (1 - math.exp(-distance / limit));
}

/// Swipe a bubble toward the reply direction (end edge in LTR, start in RTL)
/// to reply. Vertical scroll wins unless the drag is clearly horizontal; the
/// message is never removed; releasing before the threshold springs back.
class LoomSwipeToReply extends StatefulWidget {
  const LoomSwipeToReply({required this.child, this.onReply, super.key});
  final Widget child;
  final VoidCallback? onReply;
  @override
  State<LoomSwipeToReply> createState() => _LoomSwipeToReplyState();
}

class _LoomSwipeToReplyState extends State<LoomSwipeToReply>
    with TickerProviderStateMixin {
  /// Displayed offset in dp, always positive toward the reply direction.
  double _offset = 0;
  bool _armed = false;
  double? _startX;
  late final AnimationController _settle = AnimationController.unbounded(
    vsync: this,
  )..addListener(() => setState(() => _offset = _settle.value));
  late final AnimationController _pop = AnimationController(
    vsync: this,
    duration: LoomMotion.base,
  );

  @override
  void dispose() {
    _settle.dispose();
    _pop.dispose();
    super.dispose();
  }

  bool get _reduce => LoomAccessibility.fromContext(context).reduceMotion;

  double get _direction =>
      Directionality.of(context) == TextDirection.rtl ? -1 : 1;

  void _springBack() {
    if (_reduce) {
      _settle.stop();
      setState(() => _offset = 0);
      return;
    }
    _settle.value = _offset;
    _settle.animateWith(SpringSimulation(LoomMotion.spring, _offset, 0, 0));
  }

  void _onDragStart(DragStartDetails details) {
    _settle.stop();
    _startX = details.globalPosition.dx;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final distance =
        (details.globalPosition.dx - (_startX ?? details.globalPosition.dx)) *
        _direction;
    final shown = loomRubberBand(distance);
    final nowArmed = shown >= kLoomSwipeThreshold;
    if (nowArmed && !_armed) {
      LoomHaptics.selection();
      if (!_reduce) _pop.forward(from: 0);
    }
    _armed = nowArmed;
    setState(() => _offset = shown);
  }

  void _onDragEnd(DragEndDetails _) {
    final reply = _armed;
    _armed = false;
    _startX = null;
    _springBack();
    if (reply) widget.onReply?.call();
  }

  void _onDragCancel() {
    _armed = false;
    _startX = null;
    _springBack();
  }

  /// Reply affordance behind the bubble. Only this subtree listens to [_pop],
  /// so the pop never rebuilds the message itself.
  Widget _affordance(BuildContext context) {
    return Positioned.directional(
      textDirection: Directionality.of(context),
      start: LoomSpacing.sm,
      top: 0,
      bottom: 0,
      child: AnimatedBuilder(
        animation: _pop,
        builder: (context, _) {
          final p = context.loom;
          final progress = (_offset / kLoomSwipeThreshold).clamp(0.0, 1.0);
          final pop = _reduce ? 1.0 : 1 + .15 * math.sin(math.pi * _pop.value);
          return Center(
            child: Transform.scale(
              scale: (.6 + .4 * progress) * pop,
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  // Alpha fades the affordance in; no Opacity layer.
                  color: p.primaryContainer.withValues(alpha: progress),
                ),
                child: Icon(
                  LoomIcons.reply_rounded,
                  size: 18,
                  color: p.primaryStrong.withValues(alpha: progress),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bubble = Transform.translate(
      offset: Offset(_offset * _direction, 0),
      child: RepaintBoundary(child: widget.child),
    );
    if (widget.onReply == null) return bubble;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onHorizontalDragStart: _onDragStart,
      onHorizontalDragUpdate: _onDragUpdate,
      onHorizontalDragEnd: _onDragEnd,
      onHorizontalDragCancel: _onDragCancel,
      child: Stack(
        children: [
          if (_offset > 0) _affordance(context),
          bubble,
        ],
      ),
    );
  }
}

/// Distinct glyph per route so the Route Thread never relies on color alone.
IconData loomRouteIcon(LoomRouteKind kind) => switch (kind) {
      LoomRouteKind.homeNode => LoomIcons.hub_outlined,
      LoomRouteKind.federation => LoomIcons.route_outlined,
      LoomRouteKind.lan => LoomIcons.lan_outlined,
      LoomRouteKind.nearby => LoomIcons.wifi_tethering_rounded,
    };

class _LinkedMessageText extends StatefulWidget {
  const _LinkedMessageText({
    required this.text,
    required this.selectable,
    this.onLinkTap,
    this.linkColor,
    this.style,
  });
  final String text;
  final bool selectable;
  final TextStyle? style;
  final Color? linkColor;
  final ValueChanged<Uri>? onLinkTap;
  @override
  State<_LinkedMessageText> createState() => _LinkedMessageTextState();
}

class _LinkedMessageTextState extends State<_LinkedMessageText> {
  final _recognizers = <TapGestureRecognizer>[];
  void _clear() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _clear();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _clear();
    final spans = <InlineSpan>[];
    var offset = 0;
    for (final link in loomDetectLinks(widget.text)) {
      spans.add(TextSpan(text: widget.text.substring(offset, link.start)));
      final r = TapGestureRecognizer()
        ..onTap = () => widget.onLinkTap?.call(link.uri);
      _recognizers.add(r);
      spans.add(
        TextSpan(
          text: widget.text.substring(link.start, link.end),
          style: TextStyle(
            color: widget.linkColor,
            decoration: TextDecoration.underline,
          ),
          recognizer: widget.onLinkTap == null ? null : r,
        ),
      );
      offset = link.end;
    }
    spans.add(TextSpan(text: widget.text.substring(offset)));
    final span = TextSpan(style: widget.style, children: spans);
    return widget.selectable ? SelectableText.rich(span) : Text.rich(span);
  }
}
