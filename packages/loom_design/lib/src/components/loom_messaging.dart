import 'loom_format.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart'
    show DragStartBehavior, TapGestureRecognizer;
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
    final previewColor = typing
        ? p.primaryStrong
        : unread > 0 && !muted
            ? p.textPrimary
            : p.textSecondary;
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
                  vertical: compact ? 6 : 10,
                ),
                decoration: BoxDecoration(
                  color: selected
                      ? p.primaryContainer
                      : pinned
                          ? p.primary.withValues(alpha: .045)
                          : Colors.transparent,
                  borderRadius: radius,
                  border: Border.all(
                    color: Colors.transparent,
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
                                        ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                            fontSize: compact ? 15 : 16),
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
                                      ?.copyWith(
                                          color: unread > 0 && !muted
                                              ? p.primaryStrong
                                              : p.textMuted),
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
                                        ?.copyWith(
                                            color: previewColor,
                                            fontWeight: unread > 0 && !muted
                                                ? FontWeight.w600
                                                : FontWeight.w400),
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
      LoomDeliveryState.read =>
        LoomIcons.done_all_rounded,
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
    this.music = false,
    this.onQuoteTap,
    this.onLinkTap,
    this.grouped = false,
    this.continues = false,
    this.highlighted = false,
    this.messageSize,
    this.corners,
    this.onQuoteSelection,
    this.mouseSelection = false,
    this.quoteLabel = 'Quote',
    this.banner,
    this.footer,
    this.editedLabel,
    this.onQuickTaps,
    this.quickReactionEmoji,
    super.key,
  });

  final VoidCallback? onQuoteTap;
  final ValueChanged<Uri>? onLinkTap;
  final bool grouped, continues, highlighted;
  final double? messageSize, corners;
  final bool mouseSelection;
  final ValueChanged<String>? onQuoteSelection;
  final String quoteLabel;
  final bool music;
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
              presentation == LoomMessagePresentation.video;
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
          final isDesktop = LoomBreakpoints.ofWidth(bounds.maxWidth).index >=
              LoomWindowClass.expanded.index;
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
          // Tight corners join messages on the same side of a run.
          const join = Radius.circular(LoomRadii.bubbleTail);
          final outer = Radius.circular(corners ?? LoomRadii.bubble);
          final radius = BorderRadius.only(
              topLeft: grouped && !mine ? join : outer,
              topRight: grouped && mine ? join : outer,
              bottomLeft: !mine && continues ? join : outer,
              bottomRight: mine && continues ? join : outer);
          final bubbleFill = round || sticker
              ? null
              : mine
                  ? p.bubbleOutgoing
                  : p.bubbleIncoming;

          final voice = presentation == LoomMessagePresentation.voice;
          final metadata = Wrap(
            textDirection: voice ? TextDirection.ltr : null,
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 0,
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
            onQuoteSelection: onQuoteSelection,
            mouseSelection: mouseSelection,
            quoteLabel: quoteLabel,
            onLinkTap: onLinkTap,
            linkColor: overlay || round ? Colors.white : p.primaryStrong,
            selectable: onActions == null && onReply == null && onTap == null,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: foreground,
                  fontSize: messageSize,
                  height: LoomChatTypography.messageLineHeight,
                  letterSpacing: LoomChatTypography.messageLetterSpacing,
                ),
          );
          Widget body;
          if (content == null) {
            // A reply is always above its answer. Keep short messages and
            // their receipts together, wrapping the receipt on narrow screens.
            body = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (banner != null) banner!,
                if (quote != null) quote,
                Wrap(
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 8,
                  runSpacing: 0,
                  children: [
                    if (text.isNotEmpty) messageText,
                    metadata,
                  ],
                ),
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
                  if (music)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(children: [
                        Expanded(child: content!),
                        const SizedBox(width: 4),
                        Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (onActions != null)
                                IconButton(
                                  tooltip: MaterialLocalizations.of(context)
                                      .moreButtonTooltip,
                                  onPressed: onActions,
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints.tightFor(
                                      width: 42, height: 40),
                                  icon: Icon(LoomIcons.more_vert_rounded,
                                      size: 19, color: secondary),
                                ),
                              if (text.isEmpty) metadata,
                            ]),
                      ]),
                    )
                  else if (overlay)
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
                  if (!overlay && (!music || text.isNotEmpty))
                    Padding(
                      padding: voice
                          ? const EdgeInsets.only(right: 4, bottom: 4)
                          : const EdgeInsets.fromLTRB(10, 2, 10, 5),
                      child: Align(
                        alignment: voice
                            ? Alignment.centerRight
                            : AlignmentDirectional.centerEnd,
                        child: metadata,
                      ),
                    ),
                ],
              ),
            );
          }
          return Align(
            alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment:
                  mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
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
                        behavior: HitTestBehavior.translucent,
// Keep the tap target independent of the visible bubble's padding.
                        child: ConstrainedBox(
                            constraints: BoxConstraints(
                                minHeight: onActions != null ||
                                        onReply != null ||
                                        onTap != null
                                    ? LoomSizing.minTouch
                                    : 0),
                            child: Align(
                                widthFactor: 1,
                                heightFactor: 1,
                                child: LoomPressable(
                                  emphasis: highlighted,
                                  child: Container(
                                    key: const ValueKey('loom-bubble-surface'),
                                    constraints: BoxConstraints(
                                      maxWidth: maxWidth,
                                      minHeight: content == null ? 0 : 48,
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
                                            horizontal: compact ? 10 : 12,
                                            vertical: compact ? 4 : 5,
                                          )
                                        : presentation ==
                                                LoomMessagePresentation.voice
                                            ? const EdgeInsets.fromLTRB(
                                                8, 4, 4, 0)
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
                                                color: p.shadow
                                                    .withValues(alpha: .08),
                                                blurRadius: 3,
                                                offset: const Offset(0, 1),
                                              ),
                                            ],
                                    ),
                                    foregroundDecoration: BoxDecoration(
                                      borderRadius: radius,
                                      border: highlighted
                                          ? Border.all(
                                              color: p.primary, width: 2)
                                          : round || sticker || mine
                                              ? null
                                              : Border.all(color: p.border),
                                    ),
                                    clipBehavior: round || sticker
                                        ? Clip.none
                                        : Clip.antiAlias,
                                    child: DefaultTextStyle.merge(
                                      style: TextStyle(color: foreground),
                                      child: IconTheme.merge(
                                        data: IconThemeData(color: foreground),
                                        child: body,
                                      ),
                                    ),
                                  ),
                                ))),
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
  /// Two taps this close in time and space form a double tap (raw pointer
  /// timing, not a delayed recognizer, so a single tap is never held back).
  static const Duration _window = Duration(milliseconds: 250);
  static const double _maxGap = 40;

  int _run = 0;
  DateTime? _lastTime;
  Offset? _lastPosition;
  late final AnimationController _burst = AnimationController(
    vsync: this,
    duration: LoomMotion.burst,
  );
  String? _burstEmoji;
  Offset _burstAt = Offset.zero;

  @override
  void dispose() {
    _burst.dispose();
    super.dispose();
  }

  /// The first tap runs its own action (link, photo, selection) at once. A
  /// second tap inside the window reacts instead and does not run that
  /// action again; a third tap inside the window fires the triple reaction.
  void _handleTapUp(TapUpDetails details) {
    final now = DateTime.now();
    final last = _lastTime;
    final lastAt = _lastPosition;
    final inRun = _run > 0 &&
        last != null &&
        lastAt != null &&
        now.difference(last) <= _window &&
        (details.localPosition - lastAt).distance <= _maxGap;
    _run = inRun ? _run + 1 : 1;
    _lastTime = now;
    _lastPosition = details.localPosition;
    if (_run == 1 || widget.onQuickTaps == null) {
      widget.onTap?.call();
      return;
    }
    _burstAt = details.localPosition;
    _fire(_run >= 3 ? 3 : 2);
    if (_run >= 3) _run = 0;
  }

  void _fire(int count) {
    widget.onQuickTaps?.call(count);
    final emoji = widget.emojiOf?.call(count);
    if (emoji != null) {
      LoomHaptics.selection();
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
          : _handleTapUp,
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
                    final scale = 0.4 + 1.0 * LoomMotion.overshoot.transform(t);
                    final lift = 40 * LoomMotion.standard.transform(t);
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

/// Swipe-to-reply displayed travel limit (dp). The bubble never moves further
/// than this, however far the finger goes.
const double kLoomSwipeLimit = 80;

/// Raw finger travel (dp) at which a reply arms: haptic tick and pop. At this
/// point the bubble displays about 44dp (see [loomRubberBand]).
const double kLoomSwipeThreshold = 64;

/// Duration of the spring-back after release.
const Duration kLoomSwipeSettle =
    Duration(milliseconds: 260); // spec: 260ms swipe settle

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

  /// Raw finger travel in dp (drives the affordance and the threshold).
  double _raw = 0;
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
      setState(() {
        _offset = 0;
        _raw = 0;
      });
      return;
    }
    _settle.value = _offset;
    _settle.animateTo(
      0,
      duration: LoomMotion.durationOf(context, kLoomSwipeSettle),
      curve: LoomMotion.standard,
    );
  }

  void _onDragStart(DragStartDetails details) {
    _settle.stop();
    _startX = details.globalPosition.dx;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final distance =
        (details.globalPosition.dx - (_startX ?? details.globalPosition.dx)) *
            _direction;
    _raw = distance < 0 ? 0 : distance;
    final shown = loomRubberBand(distance);
    final nowArmed = _raw >= kLoomSwipeThreshold;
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
    _raw = 0;
    _startX = null;
    _springBack();
    if (reply) widget.onReply?.call();
  }

  void _onDragCancel() {
    _armed = false;
    _raw = 0;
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
          final progress = (_raw / kLoomSwipeThreshold).clamp(0.0, 1.0);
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
    required this.mouseSelection,
    required this.onQuoteSelection,
    required this.quoteLabel,
    this.onLinkTap,
    this.linkColor,
    this.style,
  });
  final String text;
  final bool selectable;
  final bool mouseSelection;
  final ValueChanged<String>? onQuoteSelection;
  final String quoteLabel;
  final TextStyle? style;
  final Color? linkColor;
  final ValueChanged<Uri>? onLinkTap;
  @override
  State<_LinkedMessageText> createState() => _LinkedMessageTextState();
}

class _LinkedMessageTextState extends State<_LinkedMessageText> {
  final _shown = <int>{};
  @override
  void didUpdateWidget(_LinkedMessageText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.text != oldWidget.text) _shown.clear();
  }

  static final _strong = RegExp(r'[A-Za-zÀ-ɏͰ-ԯא-תء-يٱ-ۓەۺ-ۼ]');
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
    void add(String text, {TextStyle? style, Uri? url, VoidCallback? tap}) {
      TapGestureRecognizer? r;
      if (tap != null || (url != null && widget.onLinkTap != null)) {
        r = TapGestureRecognizer()
          ..onTap = tap ?? () => widget.onLinkTap?.call(url!);
        _recognizers.add(r);
      }
      spans.add(
        TextSpan(
          text: text,
          style: url == null
              ? style
              : TextStyle(
                  color: widget.linkColor,
                  decoration: TextDecoration.underline,
                ),
          recognizer: r,
        ),
      );
    }

    void plain(String text) {
      var start = 0;
      for (final link in loomDetectLinks(text)) {
        add(text.substring(start, link.start));
        add(text.substring(link.start, link.end), url: link.uri);
        start = link.end;
      }
      add(text.substring(start));
    }

    var offset = 0;
    for (final m in loomMarks.allMatches(widget.text)) {
      plain(widget.text.substring(offset, m.start));
      offset = m.end;
      final mark = m[1];
      if (mark == null) {
        final uri = Uri.tryParse(m[4]!);
        if (uri != null && uri.host.isNotEmpty && uri.userInfo.isEmpty) {
          add(m[3]!, url: uri);
        } else {
          add(m[0]!);
        }
        continue;
      }
      if (mark == '||' && !_shown.contains(m.start)) {
        add(
          '••••••',
          style: TextStyle(
            backgroundColor:
                (widget.linkColor ?? Theme.of(context).colorScheme.primary)
                    .withValues(alpha: .28),
          ),
          tap: () => setState(() => _shown.add(m.start)),
        );
        continue;
      }
      final style = switch (mark) {
        '**' => const TextStyle(fontWeight: FontWeight.bold),
        '__' => const TextStyle(fontStyle: FontStyle.italic),
        '++' => const TextStyle(decoration: TextDecoration.underline),
        '~~' => const TextStyle(decoration: TextDecoration.lineThrough),
        '>>' => TextStyle(color: widget.linkColor, fontStyle: FontStyle.italic),
        '``' || '^^' => TextStyle(
            fontFamily: 'monospace',
            backgroundColor:
                (widget.linkColor ?? Theme.of(context).colorScheme.primary)
                    .withValues(alpha: .13),
          ),
        _ => null,
      };
      add(
        mark == '>>'
            ? '┃ ${m[2]}'
            : mark == '^^'
                ? '\n${m[2]}\n'
                : m[2]!,
        style: style,
      );
    }
    plain(widget.text.substring(offset));
    final span = TextSpan(style: widget.style, children: spans);
    // Resolve the first strong character independently of the app language.
    final first = _strong.firstMatch(widget.text)?.group(0);
    final direction = first == null
        ? Directionality.of(context)
        : first.codeUnitAt(0) >= 0x0590
            ? TextDirection.rtl
            : TextDirection.ltr;
    // Keep link recognizers and the system mouse selection menu together.
    if (widget.mouseSelection && _recognizers.isNotEmpty) {
      return SelectionArea(child: Text.rich(span, textDirection: direction));
    }
    final quote = widget.onQuoteSelection;
    if (quote != null) {
      return SelectableText(
        span.toPlainText(),
        style: widget.style,
        textDirection: direction,
        contextMenuBuilder: (context, editable) {
          final value = editable.textEditingValue;
          final range = value.selection;
          return AdaptiveTextSelectionToolbar.buttonItems(
            anchors: editable.contextMenuAnchors,
            buttonItems: [
              ...editable.contextMenuButtonItems,
              if (range.isValid && !range.isCollapsed)
                ContextMenuButtonItem(
                  label: widget.quoteLabel,
                  onPressed: () {
                    editable.hideToolbar();
                    quote(range.textInside(value.text));
                  },
                ),
            ],
          );
        },
      );
    }
    return widget.selectable
        ? SelectableText.rich(span, textDirection: direction)
        : Text.rich(span, textDirection: direction);
  }
}
