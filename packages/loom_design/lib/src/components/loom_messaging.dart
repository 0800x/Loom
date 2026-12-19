import 'dart:async';

import 'package:flutter/material.dart';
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

class _DeliveryIcon extends StatelessWidget {
  const _DeliveryIcon({required this.state, this.neutral});
  final Color? neutral;

  final LoomDeliveryState state;

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final icon = switch (state) {
      LoomDeliveryState.queued => LoomIcons.schedule_rounded,
      LoomDeliveryState.sending => LoomIcons.sync_rounded,
      LoomDeliveryState.sent => LoomIcons.check_rounded,
      LoomDeliveryState.delivered ||
      LoomDeliveryState.read =>
        LoomIcons.done_all_rounded,
      LoomDeliveryState.failed => LoomIcons.error_outline_rounded,
      LoomDeliveryState.none => LoomIcons.check_rounded,
    };
    final color = switch (state) {
      LoomDeliveryState.read => p.readReceipt,
      LoomDeliveryState.failed => p.critical,
      _ => neutral ?? p.textMuted,
    };
    final reduce = LoomAccessibility.fromContext(context).reduceMotion;
    return AnimatedSwitcher(
      duration: reduce ? Duration.zero : LoomMotion.component,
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
    );
  }
}

enum LoomMessagePresentation {
  sticker,
  text,
  voice,
  photo,
  video,
  roundVideo,
  location,
  liveLocation,
}

class LoomMessageBubble extends StatelessWidget {
  const LoomMessageBubble({
    required this.text,
    required this.time,
    required this.mine,
    this.delivery = LoomDeliveryState.none,
    this.deliveryLabel = '',
    this.transportLabel,
    this.routeKind,
    this.routeLabel,
    this.onActions,
    this.onReply,
    this.onTap,
    this.replyLabel = 'Reply',
    this.quotedText,
    this.quotedAuthor,
    this.content,
    this.presentation = LoomMessagePresentation.text,
    this.onQuoteTap,
    this.onLinkTap,
    this.grouped = false,
    this.highlighted = false,
    this.banner,
    this.footer,
    this.editedLabel,
    this.onQuickTaps,
    this.quickReactionEmoji,
    super.key,
  });

  final VoidCallback? onQuoteTap;
  final ValueChanged<Uri>? onLinkTap;
  final bool grouped, highlighted;
  final String text;
  final String time;
  final bool mine;
  final LoomDeliveryState delivery;
  final String deliveryLabel;
  final String? transportLabel;

  /// Route the message traveled (Route Thread glyph in the meta row).
  /// Null hides the glyph — never fabricate a route.
  final LoomRouteKind? routeKind;

  /// Screen-reader label for the route glyph (e.g. "via Home Node").
  final String? routeLabel;
  final VoidCallback? onActions;
  final VoidCallback? onReply;
  final VoidCallback? onTap;
  final String replyLabel;
  final String? quotedText;
  final String? quotedAuthor;
  final Widget? content;
  final LoomMessagePresentation presentation;

  /// Optional line rendered above the quote/text (e.g. a forwarded marker).
  final Widget? banner;

  /// Optional row rendered BELOW the bubble (e.g. reaction chips), aligned
  /// with the bubble side.
  final Widget? footer;

  /// Fires with the tap count (2 = double tap, 3 = triple tap) for quick
  /// reactions. Sits OUTSIDE the link/photo handlers, so taps that land on a
  /// link or an openable attachment still go to the child.
  final ValueChanged<int>? onQuickTaps;

  /// Emoji to burst over the bubble when [onQuickTaps] fires, by tap count.
  /// Return null to skip the burst for a count.
  final String? Function(int tapCount)? quickReactionEmoji;

  /// Localized "edited" marker shown next to the timestamp.
  final String? editedLabel;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, bounds) {
          final p = context.loom;
          final compact =
              LoomChatLayoutScope.of(context) == LoomChatDensity.compact;
          final receipt = mine && delivery != LoomDeliveryState.none
              ? _MessageDeliveryPresentation(
                  time: time,
                  state: delivery,
                  semanticLabel: deliveryLabel,
                )
              : mine
                  ? _deliveryPresentation(time)
                  : null;
          final sticker = presentation == LoomMessagePresentation.sticker;
          final round = presentation == LoomMessagePresentation.roundVideo;
          final framed = presentation == LoomMessagePresentation.photo ||
              presentation == LoomMessagePresentation.video ||
              presentation == LoomMessagePresentation.location;
          final overlay =
              (framed || round) && text.isEmpty && quotedText == null;
          final foreground = sticker
              ? p.textPrimary
              : overlay || round
                  ? Colors.white
                  : mine
                      ? p.onBubbleOutgoing
                      : p.onBubbleIncoming;
          final secondary = foreground.withValues(alpha: .78);
          // 78% of the pane on mobile; 65% capped at 520dp on desktop.
          final isDesktop = LoomBreakpoints.ofWidth(bounds.maxWidth) ==
                  LoomWindowClass.expanded ||
              LoomBreakpoints.ofWidth(bounds.maxWidth) ==
                  LoomWindowClass.ultraWide;
          final maxWidth = (bounds.maxWidth * (isDesktop ? .65 : .78))
              .clamp(
                0.0,
                isDesktop
                    ? 520.0
                    : presentation == LoomMessagePresentation.voice
                        ? 300.0
                        : LoomSizing.messageMax,
              )
              .toDouble();
          // Directional corners: the small corner sits on the sender side
          // and mirrors automatically in RTL. Grouped bubbles (first/middle
          // of a run) also get the small corner on the join side at the top;
          // the last bubble of a run keeps only the bottom small corner.
          // No speech-bubble tail anywhere.
          final radius = mine
              ? BorderRadiusDirectional.only(
                  topStart: const Radius.circular(LoomRadii.bubble),
                  topEnd: Radius.circular(
                    grouped ? LoomRadii.bubbleTail : LoomRadii.bubble,
                  ),
                  bottomStart: const Radius.circular(LoomRadii.bubble),
                  bottomEnd: const Radius.circular(LoomRadii.bubbleTail),
                )
              : BorderRadiusDirectional.only(
                  topStart: Radius.circular(
                    grouped ? LoomRadii.bubbleTail : LoomRadii.bubble,
                  ),
                  topEnd: const Radius.circular(LoomRadii.bubble),
                  bottomStart: const Radius.circular(LoomRadii.bubbleTail),
                  bottomEnd: const Radius.circular(LoomRadii.bubble),
                );
          // Explicit palette fills: outgoing is the tonal green bubble,
          // incoming is white (light) with a 1px border.
          final bubbleFill = round || sticker
              ? null
              : mine
                  ? p.bubbleOutgoing
                  : p.bubbleIncoming;
          final reduceMotion =
              LoomAccessibility.fromContext(context).reduceMotion;
          final metadata = Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 2,
            children: [
              if (routeKind != null)
                Tooltip(
                  message: routeLabel ?? routeKind!.name,
                  child: Semantics(
                    label: routeLabel ?? routeKind!.name,
                    child: ExcludeSemantics(
                      child: Icon(
                        loomRouteIcon(routeKind!),
                        size: 12,
                        color: secondary,
                      ),
                    ),
                  ),
                ),
              if (transportLabel != null)
                Tooltip(
                  message: transportLabel!,
                  child: Icon(
                    LoomIcons.wifi_tethering_rounded,
                    size: 12,
                    color: secondary,
                  ),
                ),
              if (editedLabel != null)
                Text(
                  editedLabel!,
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: secondary),
                ),
              Text(
                receipt?.time ?? time,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: secondary,
                  fontWeight: FontWeight.w500,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (receipt != null)
                Tooltip(
                  message: receipt.semanticLabel,
                  child: Semantics(
                    label: receipt.semanticLabel,
                    child: ExcludeSemantics(
                      child: _DeliveryIcon(
                        state: receipt.state,
                        neutral: secondary,
                      ),
                    ),
                  ),
                ),
              if (receipt != null &&
                  (receipt.state == LoomDeliveryState.queued ||
                      receipt.state == LoomDeliveryState.failed))
                Text(
                  receipt.semanticLabel,
                  style: Theme.of(context)
                      .textTheme
                      .labelSmall
                      ?.copyWith(color: secondary),
                ),
            ],
          );
          final quote = quotedText == null
              ? null
              : InkWell(
                  onTap: onQuoteTap,
                  borderRadius: BorderRadius.circular(4),
                  child: Container(
                    width: content == null ? null : double.infinity,
                    constraints: const BoxConstraints(minHeight: 38),
                    margin: const EdgeInsets.only(bottom: 6),
                    padding: const EdgeInsetsDirectional.only(
                      start: 10,
                      top: 3,
                      bottom: 3,
                    ),
                    decoration: BoxDecoration(
                      // A slim reply marker keeps the quoted text readable
                      // without rendering a second card inside the message.
                      border: BorderDirectional(
                        start: BorderSide(
                          color: p.primary,
                          width: 3,
                        ),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (quotedAuthor != null)
                          Text(
                            quotedAuthor!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(
                                  color: p.primaryStrong,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        Text(
                          quotedText!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: p.textSecondary),
                        ),
                      ],
                    ),
                  ),
                );
          final messageText = _LinkedMessageText(
            text: text,
            onLinkTap: onLinkTap,
            linkColor: overlay || round ? Colors.white : p.primaryStrong,
            selectable: onActions == null && onReply == null && onTap == null,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: foreground,
                  height: LoomChatTypography.messageLineHeight,
                  letterSpacing: LoomChatTypography.messageLetterSpacing,
                ),
          );
          Widget body;
          if (content == null) {
            body = Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 8,
              runSpacing: 4,
              children: [
                if (banner != null) banner!,
                if (quote != null) quote,
                if (text.isNotEmpty) messageText,
                metadata,
              ],
            );
          } else {
            final contentWidth = maxWidth
                .clamp(
                  0.0,
                  sticker
                      ? 180.0
                      : round
                          ? 240.0
                          : 340.0,
                )
                .toDouble();
            body = SizedBox(
              width: contentWidth,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (banner != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
                      child: DefaultTextStyle.merge(
                        style: Theme.of(context).textTheme.labelSmall,
                        child: banner!,
                      ),
                    ),
                  if (quote != null)
                    Padding(padding: const EdgeInsets.all(8), child: quote),
                  if (overlay)
                    Stack(
                      children: [
                        content!,
                        Positioned(
                          left: 8,
                          right: 8,
                          bottom: round ? 12 : 8,
                          child: Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: .5),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: metadata,
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    content!,
                  if (text.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 7, 10, 0),
                      child: messageText,
                    ),
                  if (!overlay)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 2, 10, 5),
                      child: Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: metadata,
                      ),
                    ),
                ],
              ),
            );
          }
          final isRtl =
              Directionality.of(context) == TextDirection.rtl;
          return Align(
            alignment: mine
                ? AlignmentDirectional.centerEnd
                : AlignmentDirectional.centerStart,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: mine
                  ? (isRtl ? CrossAxisAlignment.start : CrossAxisAlignment.end)
                  : (isRtl ? CrossAxisAlignment.end : CrossAxisAlignment.start),
              children: [
                Semantics(
                  customSemanticsActions: onReply == null
                      ? null
                      : {CustomSemanticsAction(label: replyLabel): onReply!},
                  child: LoomSwipeToReply(
                    onReply: onReply,
                    child: _QuickTapHost(
                      onTap: onTap,
                      onQuickTaps: onQuickTaps,
                      emojiOf: quickReactionEmoji,
                      child: GestureDetector(
                        onLongPress: onActions,
                        onSecondaryTap: onActions,
                        child: LoomPressable(
                          emphasis: highlighted,
                          child: AnimatedContainer(
                            duration: reduceMotion
                                ? Duration.zero
                                : LoomMotion.component,
                            curve: LoomMotion.standard,
                            constraints: BoxConstraints(
                              maxWidth: maxWidth,
                              minHeight:
                                  onActions != null || onReply != null ? 48 : 0,
                            ),
                            margin: EdgeInsets.only(
                              top: grouped
                                  ? 2
                                  : compact
                                      ? 2
                                      : 8,
                              bottom: 2,
                            ),
                            padding: content == null
                                ? EdgeInsets.symmetric(
                                    horizontal: compact ? 12 : 14,
                                    vertical: compact ? 6 : 10,
                                  )
                                : presentation == LoomMessagePresentation.voice
                                    ? const EdgeInsets.fromLTRB(10, 6, 6, 0)
                                    : EdgeInsets.zero,
                            decoration: BoxDecoration(
                              color: round || sticker
                                  ? Colors.transparent
                                  : bubbleFill,
                              borderRadius: radius,
                              boxShadow: round || sticker
                                  ? null
                                  : [
                                      BoxShadow(
                                        color: p.shadow.withValues(alpha: .08),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                            ),
                            foregroundDecoration: BoxDecoration(
                              borderRadius: radius,
                              border: highlighted
                                  ? Border.all(color: p.primary, width: 2)
                                  : round || sticker
                                      ? null
                                      : delivery == LoomDeliveryState.queued
                                          ? Border.all(color: p.textMuted)
                                          : mine
                                              ? null
                                              : Border.all(color: p.border),
                            ),
                            clipBehavior:
                                round || sticker ? Clip.none : Clip.antiAlias,
                            child: DefaultTextStyle.merge(
                              style: TextStyle(color: foreground),
                              child: IconTheme.merge(
                                data: IconThemeData(color: foreground),
                                child: body,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                if (footer != null) footer!,
              ],
            ),
          );
        },
      );
}

final class _MessageDeliveryPresentation {
  const _MessageDeliveryPresentation({
    required this.time,
    required this.state,
    required this.semanticLabel,
  });

  final String time;
  final LoomDeliveryState state;
  final String semanticLabel;
}

/// Counts quick successive taps on a message bubble and reports the count
/// (2 = double tap, 3 = triple tap). Uses a plain tap recognizer joined in
/// the same gesture arena, so deeper handlers — links, photo viewers,
/// selectable text — keep winning their taps.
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

  @override
  void dispose() {
    _timer?.cancel();
    _burst.dispose();
    super.dispose();
  }

  void _handleTap() {
    if (widget.onTap != null) {
      widget.onTap!.call();
      return;
    }
    if (widget.onQuickTaps == null) return;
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
          : (_) => _handleTap(),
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
                    final scale = 0.4 + 1.05 * Curves.easeOutBack.transform(t);
                    return Center(
                      child: Opacity(
                        opacity: (1 - Curves.easeIn.transform(t)).clamp(0, 1),
                        child: Transform.translate(
                          offset: Offset(0, -26 * Curves.easeOut.transform(t)),
                          child: Transform.scale(
                            scale: scale,
                            child: Text(
                              _burstEmoji!,
                              style: const TextStyle(fontSize: 46),
                            ),
                          ),
                        ),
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
class LoomSwipeToReply extends StatefulWidget {
  const LoomSwipeToReply({required this.child, this.onReply, super.key});
  final Widget child;
  final VoidCallback? onReply;
  @override
  State<LoomSwipeToReply> createState() => _LoomSwipeToReplyState();
}

class _LoomSwipeToReplyState extends State<LoomSwipeToReply> {
  double _offset = 0;
  bool _dragging = false;
  bool _armed = false;
  double? _origin;
  double get _direction =>
      Directionality.of(context) == TextDirection.rtl ? -1 : 1;
  void _reset() => setState(() {
        _offset = 0;
        _armed = false;
        _dragging = false;
        _origin = null;
      });
  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        dragStartBehavior: DragStartBehavior.down,
        onHorizontalDragStart: widget.onReply == null
            ? null
            : (details) => setState(() {
                  _dragging = true;
                  _origin = details.globalPosition.dx;
                }),
        onHorizontalDragUpdate: widget.onReply == null
            ? null
            : (details) {
                final next = ((details.globalPosition.dx -
                            (_origin ?? details.globalPosition.dx)) *
                        _direction)
                    .clamp(0.0, 72.0);
                if (next >= 52 && !_armed) {
                  _armed = true;
                  HapticFeedback.selectionClick();
                }
                if (next < 52) {
                  _armed = false;
                }
                setState(() => _offset = next);
              },
        onHorizontalDragEnd: widget.onReply == null
            ? null
            : (_) {
                final reply = _armed;
                _reset();
                if (reply) {
                  widget.onReply?.call();
                }
              },
        onHorizontalDragCancel: widget.onReply == null ? null : _reset,
        child: Stack(
          alignment: AlignmentDirectional.centerStart,
          children: [
            if (_offset > 0)
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 12),
                child: Opacity(
                  opacity: (_offset / 52).clamp(0.0, 1.0),
                  child: Icon(LoomIcons.reply_rounded,
                      color: context.loom.primary),
                ),
              ),
            AnimatedContainer(
              duration: _dragging ||
                      LoomAccessibility.fromContext(context).reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 160),
              curve: Curves.easeOut,
              transform: Matrix4.translationValues(_offset * _direction, 0, 0),
              child: RepaintBoundary(child: widget.child),
            ),
          ],
        ),
      );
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
