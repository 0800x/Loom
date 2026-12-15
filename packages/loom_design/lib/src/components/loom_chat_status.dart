import 'package:flutter/material.dart';

import '../loom_glass.dart';
import '../loom_chat_layout.dart';
import '../loom_icons.dart';
import '../loom_theme.dart';
import '../loom_tokens.dart';
import 'loom_component_models.dart';

/// Chat typography that follows the Telegram Android reading rhythm: a 16sp
/// message body, slightly tightened tracking and a line height that keeps
/// multi-line Persian and Latin text comfortable at the same size.
abstract final class LoomChatTypography {
  static const double messageLineHeight = 1.34;
  static const double messageLetterSpacing = -0.1;
  static const double metaLineHeight = 1.2;
}

/// Where the conversation stands right now. The messenger keeps working while
/// offline, so the interface says what will happen to a message instead of
/// silently failing.
enum LoomChatNoticeKind { offline, dtnQueued, info, error }

/// Compact, non-blocking status line for the composer area.
///
/// Used for "offline — messages wait in the DTN outbox" and for the
/// "queued for nearby delivery" confirmation that replaces a failed send.
class LoomChatNotice extends StatelessWidget {
  const LoomChatNotice({
    required this.message,
    this.kind = LoomChatNoticeKind.offline,
    this.detail,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final String message;
  final LoomChatNoticeKind kind;
  final String? detail;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final icon = switch (kind) {
      LoomChatNoticeKind.offline => LoomIcons.offline_bolt_outlined,
      LoomChatNoticeKind.dtnQueued => LoomIcons.wifi_tethering_rounded,
      LoomChatNoticeKind.info => LoomIcons.info_outline_rounded,
      LoomChatNoticeKind.error => LoomIcons.error_outline_rounded,
    };
    final accent = switch (kind) {
      LoomChatNoticeKind.offline => p.textSecondary,
      LoomChatNoticeKind.dtnQueued => p.primary,
      LoomChatNoticeKind.info => p.info,
      LoomChatNoticeKind.error => p.critical,
    };
    final wash = accent.withValues(alpha: .08);
    final surface = p.surfaceElevated;
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
      child: LoomGlassSurface(
        strength: LoomGlassStrength.standard,
        radius: 16,
        liveBackdrop: true,
        tint: Color.alphaBlend(wash, surface),
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(icon, size: 16, color: accent),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    message,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .labelLarge
                        ?.copyWith(
                          color: p.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  if (detail != null)
                    Text(
                      detail!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .labelSmall
                          ?.copyWith(color: p.textSecondary),
                    ),
                ],
              ),
            ),
            if (actionLabel != null && onAction != null)
              TextButton(
                onPressed: onAction,
                child: Text(actionLabel!),
              )
            else
              const SizedBox(width: 4),
          ],
        ),
      ),
    );
  }
}

/// Centered day separator between message groups.
class LoomChatDateDivider extends StatelessWidget {
  const LoomChatDateDivider({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final compact = LoomChatLayoutScope.of(context) == LoomChatDensity.compact;
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 5 : 12),
        child: LoomGlassSurface(
          blur: false,
          radius: LoomRadii.pill,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Text(
            label,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(
                  color: context.loom.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ),
      ),
    );
  }
}

/// Explicit delivery line used under a bubble or inside the message sheet.
///
/// The bubble keeps its compact icon; this row spells the state out for
/// accessibility and for the "did my message actually leave?" moment.
class LoomChatReceiptLine extends StatelessWidget {
  const LoomChatReceiptLine({
    required this.state,
    required this.time,
    this.label,
    super.key,
  });

  final LoomDeliveryState state;
  final String time;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final icon = switch (state) {
      LoomDeliveryState.queued => LoomIcons.schedule_rounded,
      LoomDeliveryState.sending => LoomIcons.sync_rounded,
      LoomDeliveryState.sent => LoomIcons.check_rounded,
      LoomDeliveryState.delivered => LoomIcons.done_all_rounded,
      LoomDeliveryState.read => LoomIcons.done_all_rounded,
      LoomDeliveryState.failed => LoomIcons.error_outline_rounded,
      LoomDeliveryState.none => LoomIcons.check_rounded,
    };
    final color = switch (state) {
      LoomDeliveryState.queued => p.textMuted,
      LoomDeliveryState.sending => p.textMuted,
      LoomDeliveryState.sent => p.textMuted,
      LoomDeliveryState.delivered => p.textMuted,
      LoomDeliveryState.read => LoomTheme.readReceiptBlue,
      LoomDeliveryState.failed => p.critical,
      LoomDeliveryState.none => p.textMuted,
    };
    final fallback = switch (state) {
      LoomDeliveryState.queued => 'Queued',
      LoomDeliveryState.sending => 'Sending',
      LoomDeliveryState.sent => 'Sent',
      LoomDeliveryState.delivered => 'Delivered',
      LoomDeliveryState.read => 'Read',
      LoomDeliveryState.failed => 'Failed',
      LoomDeliveryState.none => '',
    };
    final text = label ?? fallback;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color),
        if (text.isNotEmpty) ...[
          const SizedBox(width: 5),
          Text(
            text,
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: color),
          ),
        ],
        const SizedBox(width: 6),
        Text(
          time,
          style: Theme.of(context)
              .textTheme
              .labelSmall
              ?.copyWith(color: p.textMuted),
        ),
      ],
    );
  }
}

/// Builds the human presence string shown in a conversation header.
///
/// [lastSeenAt] may be null when the Home Node has no presence evidence; the
/// copy then stays honest ("last seen recently") instead of claiming the peer
/// is online.
class LoomPresenceText {
  const LoomPresenceText._();

  static String label(
    BuildContext context, {
    required bool sessionReady,
    required bool online,
    DateTime? lastSeenAt,
  }) {
    if (!sessionReady) {
      return _tr(context, 'offline', 'آفلاین');
    }
    if (online) {
      return _tr(context, 'online', 'آنلاین');
    }
    final seen = lastSeenAt?.toLocal();
    if (seen == null) {
      return _tr(context, 'last seen recently', 'آخرین بازدید به‌تازگی');
    }
    final now = DateTime.now();
    final difference = now.difference(seen);
    if (difference.inSeconds < 60) {
      return _tr(context, 'last seen just now', 'آخرین بازدید همین حالا');
    }
    final localizations = MaterialLocalizations.of(context);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(seen),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    if (DateUtils.isSameDay(seen, now)) {
      return _tr(context, 'last seen at $time', 'آخرین بازدید ساعت $time');
    }
    if (DateUtils.isSameDay(seen, now.subtract(const Duration(days: 1)))) {
      return _tr(
        context,
        'last seen yesterday at $time',
        'آخرین بازدید دیروز ساعت $time',
      );
    }
    final date = localizations.formatMediumDate(seen);
    return _tr(context, 'last seen on $date', 'آخرین بازدید در $date');
  }
}

/// Small localized helper kept local to avoid widening the design package's
/// public surface for a single string family.
String _tr(BuildContext context, String english, String persian) =>
    Localizations.localeOf(context).languageCode == 'fa' ? persian : english;
