part of 'messenger_shell.dart';

class _ConversationDrafts {
  final _text = <String, TextEditingValue>{};
  final galleries = <String, _GalleryDraft>{};
  final scrollOffsets = <String, double>{};
  void dispose() {
    for (final gallery in galleries.values) {
      // Standalone group and profile routes own their drafts. Keep a
      // confirmed batch alive until it settles, even when that route pops.
      final upload = gallery.upload;
      if (gallery.batch.sending && upload != null) {
        unawaited(upload.whenComplete(gallery.dispose));
      } else {
        gallery.dispose();
      }
    }
  }

  final replies = <String, LoomVisibleMessage>{};
  final beforeEdit = <String, TextEditingValue>{};
  final editing = <String, LoomVisibleMessage>{};
  TextEditingValue? operator [](String? id) => _text[id];
  void operator []=(String id, TextEditingValue value) => _text[id] = value;
  TextEditingValue? remove(String id) => _text.remove(id);
}

List<(String, IconData, String)> _conversationManagementItems(
  BuildContext context,
  models.LoomConversation conversation,
  bool archived,
) => [
  (
    'archive',
    LoomIcons.archive_outlined,
    archived
        ? tr(context, 'Unarchive', 'خروج از بایگانی')
        : tr(context, 'Archive', 'بایگانی'),
  ),
  (
    'mute',
    conversation.isMuted
        ? LoomIcons.notifications_none_rounded
        : LoomIcons.notifications_off_outlined,
    conversation.isMuted
        ? tr(context, 'Unmute', 'فعال کردن اعلان‌ها')
        : tr(context, 'Mute', 'بی‌صدا'),
  ),
  (
    'pin',
    LoomIcons.push_pin_outlined,
    conversation.isPinned
        ? tr(context, 'Unpin', 'برداشتن سنجاق')
        : tr(context, 'Pin', 'سنجاق'),
  ),
  (
    'read',
    LoomIcons.done_all,
    tr(context, 'Mark as read', 'علامت‌گذاری خوانده‌شده'),
  ),
  (
    'unread',
    LoomIcons.chat_bubble_outline_rounded,
    tr(context, 'Mark as unread', 'علامت‌گذاری خوانده‌نشده'),
  ),
  if (conversation.kind != models.LoomConversationKind.group)
    (
      'clear',
      LoomIcons.cleaning_services_outlined,
      tr(context, 'Clear local history', 'پاک کردن تاریخچهٔ محلی'),
    ),
  if (conversation.kind != models.LoomConversationKind.group)
    (
      'delete',
      LoomIcons.delete_outline_rounded,
      tr(context, 'Delete chat from this device', 'حذف گفتگو از این دستگاه'),
    ),
];

Future<String?> _conversationContextMenu(
  BuildContext context,
  models.LoomConversation conversation,
  LoomMessagingSessionController messaging, {
  Offset? position,
}) {
  final overlay =
      Navigator.of(context).overlay!.context.findRenderObject()! as RenderBox;
  final origin = LoomOrigin.of(context) ?? const Rect.fromLTWH(16, 16, 1, 1);
  final point = overlay.globalToLocal(position ?? origin.topRight);
  return showLoomAnchoredMenu<String>(
    context: context,
    position: RelativeRect.fromRect(
      point & const Size(1, 1),
      Offset.zero & overlay.size,
    ),
    items: [
      for (final item in [
        (
          'details',
          LoomIcons.person_outline,
          conversation.kind == models.LoomConversationKind.group
              ? tr(context, 'Members and invitations', 'اعضا و دعوت‌ها')
              : tr(context, 'View profile', 'مشاهدهٔ پروفایل'),
        ),
        ..._conversationManagementItems(
          context,
          conversation,
          messaging.isArchived(conversation.id),
        ),
      ])
        PopupMenuItem(
          value: item.$1,
          child: Row(
            children: [
              Icon(item.$2, size: 20),
              const SizedBox(width: 12),
              Flexible(child: Text(item.$3)),
            ],
          ),
        ),
    ],
  );
}

Future<bool> _manageConversation(
  BuildContext context,
  String action,
  models.LoomConversation conversation,
  LoomMessagingSessionController messaging,
) async {
  final id = conversation.id;
  try {
    switch (action) {
      case 'details':
        if (conversation.kind == models.LoomConversationKind.group) {
          await Navigator.push<void>(
            context,
            MaterialPageRoute<void>(
              builder: (_) =>
                  LoomGroupsScreen(initialGroupId: id, managementOnly: true),
            ),
          );
        }
      case 'archive':
        await messaging.setConversationArchived(id, !messaging.isArchived(id));
      case 'pin':
        await messaging.setConversationPinned(id, !conversation.isPinned);
      case 'mute':
        if (conversation.isMuted) {
          await messaging.setConversationMuted(id, false);
        } else {
          final duration = await showDialog<Duration>(
            context: context,
            builder: (dialog) => SimpleDialog(
              title: Text(
                tr(context, 'Mute notifications', 'بی‌صدا کردن اعلان‌ها'),
              ),
              children: [
                for (final option in [
                  (const Duration(hours: 1), tr(context, '1 hour', '۱ ساعت')),
                  (const Duration(hours: 8), tr(context, '8 hours', '۸ ساعت')),
                  (const Duration(days: 2), tr(context, '2 days', '۲ روز')),
                  (
                    Duration.zero,
                    tr(context, 'Until I unmute', 'تا فعال کردن دوباره'),
                  ),
                ])
                  SimpleDialogOption(
                    onPressed: () => Navigator.pop(dialog, option.$1),
                    child: Text(option.$2),
                  ),
              ],
            ),
          );
          if (duration == null || !context.mounted) return true;
          await messaging.setConversationMuted(
            id,
            true,
            until: duration == Duration.zero
                ? null
                : DateTime.now().toUtc().add(duration),
          );
        }
      case 'read':
        await messaging.markConversationRead(id);
      case 'unread':
        await messaging.markConversationUnread(id);
      case 'delete':
        if (!await _confirmLocalDeletion(context, chat: true)) {
          return false;
        }
        await messaging.deleteLocalConversation(id);
      case 'clear':
        final confirmed = await showLoomConfirmDialog(
          context: context,
          title: tr(context, 'Clear local history?', 'پاک کردن تاریخچهٔ محلی؟'),
          message: tr(
            context,
            'Removes messages and pending sends from this device. The chat and contact stay. Copies on other devices remain.',
            'پیام‌ها و ارسال‌های در صف از این دستگاه حذف می‌شوند. گفتگو و مخاطب باقی می‌مانند؛ نسخهٔ دستگاه‌های دیگر حفظ می‌شود.',
          ),
          confirmLabel: tr(context, 'Clear', 'پاک کردن'),
          destructive: true,
        );
        if (confirmed) {
          await messaging.clearLocalConversationHistory(id);
        }
      default:
        return false;
    }
  } catch (_) {
    if (context.mounted) {
      _showComingSoon(
        context,
        tr(
          context,
          'The change could not be saved. Try again.',
          'تغییر ذخیره نشد؛ دوباره تلاش کنید.',
        ),
      );
    }
  }
  return true;
}

class _MessageSelectionHeader extends StatelessWidget {
  const _MessageSelectionHeader({
    required this.count,
    required this.onCancel,
    required this.onCopy,
    required this.onForward,
    this.onSaveGif,
  });
  final int count;
  final VoidCallback onCancel, onCopy, onForward;
  final VoidCallback? onSaveGif;

  @override
  Widget build(BuildContext context) => Container(
    height: 56,
    padding: const EdgeInsets.symmetric(horizontal: 6),
    decoration: BoxDecoration(
      color: context.loom.surfaceElevated.withValues(alpha: .96),
      borderRadius: BorderRadius.circular(24),
      border: Border.all(color: context.loom.border.withValues(alpha: .55)),
      boxShadow: [
        BoxShadow(
          color: context.loom.shadow.withValues(alpha: .18),
          blurRadius: 18,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Row(
      children: [
        IconButton(
          onPressed: onCancel,
          tooltip: tr(context, 'Cancel selection', 'لغو انتخاب'),
          icon: const Icon(LoomIcons.close_rounded),
        ),
        Expanded(
          child: Text(
            tr(context, '$count selected', '$count انتخاب‌شده'),
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        if (onSaveGif != null)
          IconButton(
            tooltip: tr(context, 'Save as GIF', 'ذخیره به‌عنوان گیف'),
            onPressed: onSaveGif,
            icon: const Icon(LoomIcons.gif_box_outlined),
          ),
        IconButton(
          onPressed: onForward,
          tooltip: tr(context, 'Forward selected', 'فوروارد موارد انتخاب‌شده'),
          icon: const Icon(LoomIcons.ios_share_rounded),
        ),
        IconButton(
          onPressed: onCopy,
          tooltip: tr(context, 'Copy selected', 'کپی موارد انتخاب‌شده'),
          icon: const Icon(LoomIcons.copy_outlined),
        ),
      ],
    ),
  );
}

const _quickReactions = <String>['👍', '👎', '❤️', '😂', '😮', '😢', '🙏'];

Future<String?> _chooseMessageAction(
  BuildContext context,
  LoomVisibleMessage message, {
  Rect? origin,
  required bool canDeleteForEveryone,
  required bool canEdit,
}) {
  final actions = <({String value, IconData icon, String label})>[];
  if (message.readable) {
    actions
      ..add((
        value: 'reply',
        icon: LoomIcons.reply_rounded,
        label: tr(context, 'Reply', 'پاسخ'),
      ))
      ..add((
        value: 'forward',
        icon: LoomIcons.ios_share_rounded,
        label: tr(context, 'Forward', 'فوروارد'),
      ));
  }
  if (message.readable) {
    actions.add((
      value: 'info',
      icon: LoomIcons.info_outline_rounded,
      label: tr(context, 'Message info', 'اطلاعات پیام'),
    ));
  }
  if (canEdit) {
    actions.add((
      value: 'edit',
      icon: LoomIcons.edit_outlined,
      label: tr(context, 'Edit', 'ویرایش'),
    ));
  }
  if (canDeleteForEveryone) {
    actions.add((
      value: 'deleteEveryone',
      icon: LoomIcons.delete_outline_rounded,
      label: tr(context, 'Delete for everyone', 'حذف برای همه'),
    ));
  }
  if (message.record.protocolVersion != models.loomGroupProtocol) {
    actions.add((
      value: 'delete',
      icon: LoomIcons.delete_outline_rounded,
      label: tr(context, 'Delete from this device', 'حذف از این دستگاه'),
    ));
  }
  if (message.readable) {
    if (_isGifMessage(message)) {
      actions.add((
        value: 'saveGif',
        icon: LoomIcons.gif_box_outlined,
        label: tr(context, 'Save as GIF', 'ذخیره به‌عنوان گیف'),
      ));
    }
    actions.add((
      value: 'selectMessage',
      icon: LoomIcons.check_circle_rounded,
      label: tr(context, 'Select message', 'انتخاب پیام'),
    ));
    if (message.content.text.isNotEmpty) {
      actions
        ..add((
          value: 'copy',
          icon: LoomIcons.copy_outlined,
          label: tr(context, 'Copy text', 'کپی متن'),
        ))
        ..add((
          value: 'select',
          icon: LoomIcons.text_fields,
          label: tr(context, 'Select text', 'انتخاب متن'),
        ));
    }
  }
  // Put destructive actions after sharing, selection and editing actions.
  final destructive = actions
      .where((a) => a.value.startsWith('delete'))
      .toList();
  actions.removeWhere((a) => a.value.startsWith('delete'));
  actions.addAll(destructive);
  return showGeneralDialog<String>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: .30),
    transitionDuration: LoomAccessibility.fromContext(context).reduceMotion
        ? Duration.zero
        : LoomMotion.fast,
    pageBuilder: (context, animation, secondaryAnimation) {
      final safe = MediaQuery.paddingOf(context);
      return CustomSingleChildLayout(
        delegate: _MessageContextMenuLayout(
          origin: origin,
          safeTop: safe.top + 12,
          safeBottom: safe.bottom + 12,
        ),
        child: Material(
          type: MaterialType.transparency,
          child: LoomGlassSurface(
            strength: LoomGlassStrength.strong,
            radius: 22,
            liveBackdrop: true,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360, maxHeight: 560),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (message.readable)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: LoomGlassSurface(
                          radius: 28,
                          liveBackdrop: false,
                          tint: context.loom.surfaceElevated,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(
                            children: [
                              for (final emoji in _quickReactions)
                                Expanded(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(24),
                                    onTap: () =>
                                        Navigator.pop(context, 'react:$emoji'),
                                    child: SizedBox(
                                      height: 46,
                                      child: Center(
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            emoji,
                                            style: const TextStyle(
                                              fontSize: 24,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    if (message.content.text.trim().isEmpty)
                      Padding(
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          12,
                          2,
                          12,
                          6,
                        ),
                        child: Text(
                          _messageActionPreview(context, message),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.labelSmall
                              ?.copyWith(color: context.loom.textSecondary),
                        ),
                      ),
                    for (final action in actions)
                      InkWell(
                        borderRadius: BorderRadius.circular(13),
                        onTap: () => Navigator.pop(context, action.value),
                        child: SizedBox(
                          height: 46,
                          child: Row(
                            children: [
                              const SizedBox(width: 10),
                              Icon(
                                action.icon,
                                size: 20,
                                color: action.value.startsWith('delete')
                                    ? context.loom.critical
                                    : context.loom.textPrimary,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  action.label,
                                  style: Theme.of(context).textTheme.bodyMedium
                                      ?.copyWith(
                                        color: action.value.startsWith('delete')
                                            ? context.loom.critical
                                            : context.loom.textPrimary,
                                      ),
                                ),
                              ),
                            ],
                          ),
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
    transitionBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(
          opacity: animation,
          child: ScaleTransition(
            scale: Tween<double>(begin: .94, end: 1).animate(
              CurvedAnimation(parent: animation, curve: LoomMotion.standard),
            ),
            child: child,
          ),
        ),
  );
}

String _messageActionPreview(BuildContext context, LoomVisibleMessage message) {
  final kind = message.content.attachment?['kind'];
  return switch (kind) {
    'image' => tr(context, 'Photo', 'عکس'),
    'video' => tr(context, 'Video', 'ویدیو'),
    'video_note' => tr(context, 'Video message', 'پیام ویدیویی'),
    'audio' =>
      message.content.attachment?['music'] == true
          ? tr(context, 'Music', 'موسیقی')
          : tr(context, 'Voice message', 'پیام صوتی'),
    _ => tr(context, 'Message', 'پیام'),
  };
}

class _MessageContextMenuLayout extends SingleChildLayoutDelegate {
  const _MessageContextMenuLayout({
    required this.origin,
    required this.safeTop,
    required this.safeBottom,
  });
  final Rect? origin;
  final double safeTop, safeBottom;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints(
        maxWidth: math.min(312.0, constraints.maxWidth - 24),
        maxHeight: constraints.maxHeight - safeTop - safeBottom,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final source = origin;
    if (source == null) {
      return Offset(
        (size.width - childSize.width) / 2,
        (size.height - childSize.height) / 2,
      );
    }
    final left = (source.center.dx - childSize.width / 2)
        .clamp(12.0, size.width - childSize.width - 12)
        .toDouble();
    var top = source.top - childSize.height - 10;
    if (top < safeTop) top = source.bottom + 10;
    top = top
        .clamp(safeTop, size.height - safeBottom - childSize.height)
        .toDouble();
    return Offset(left, top);
  }

  @override
  bool shouldRelayout(covariant _MessageContextMenuLayout oldDelegate) =>
      oldDelegate.origin != origin ||
      oldDelegate.safeTop != safeTop ||
      oldDelegate.safeBottom != safeBottom;
}

Future<void> _showDeliveryGuide(BuildContext context) =>
    showLoomActionSheet<void>(
      context: context,
      title: tr(context, 'Message status', 'وضعیت پیام'),
      builder: (context) => Column(
        children: [
          ListTile(
            leading: Icon(LoomIcons.check, color: context.loom.textMuted),
            title: Text(tr(context, 'Sent', 'ارسال‌شده')),
            subtitle: Text(
              tr(
                context,
                'Accepted by your Home Node.',
                'گرهٔ اصلی شما پیام را پذیرفته است.',
              ),
            ),
          ),
          ListTile(
            leading: Icon(LoomIcons.done_all, color: context.loom.textMuted),
            title: Text(tr(context, 'Delivered', 'دریافت‌شده')),
            subtitle: Text(
              tr(
                context,
                'Received by a recipient device.',
                'دستگاه گیرنده پیام را دریافت کرده است.',
              ),
            ),
          ),
          ListTile(
            leading: Icon(LoomIcons.done_all, color: context.loom.info),
            title: Text(tr(context, 'Read', 'خوانده‌شده')),
          ),
          ListTile(
            leading: Icon(
              LoomIcons.wifi_tethering,
              color: context.loom.primary,
            ),
            title: Text(tr(context, 'Nearby route', 'مسیر نزدیک')),
            subtitle: Text(
              tr(
                context,
                'Shows the route, not whether the person has read the message.',
                'مسیر انتقال را نشان می‌دهد؛ به معنی خواندن پیام نیست.',
              ),
            ),
          ),
        ],
      ),
    );

Future<bool> _confirmLocalDeletion(
  BuildContext context, {
  bool chat = false,
}) async =>
    await showLoomActionSheet<bool>(
      context: context,
      title: tr(
        context,
        chat ? 'Delete chat?' : 'Delete message?',
        chat ? 'حذف گفتگو؟' : 'حذف پیام؟',
      ),
      subtitle: tr(
        context,
        'Removed from this device only. Copies on the server and other devices remain. Pending local sends are cancelled; a send already in progress may complete.',
        'فقط از این دستگاه حذف می‌شود؛ نسخهٔ سرور و دستگاه‌های دیگر باقی می‌ماند. ارسال‌های در صف لغو می‌شوند؛ ارسال در حال انجام ممکن است کامل شود.',
      ),
      builder: (context) => Row(
        children: [
          Expanded(
            child: TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr(context, 'Cancel', 'انصراف')),
            ),
          ),
          Expanded(
            child: FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(tr(context, 'Delete', 'حذف')),
            ),
          ),
        ],
      ),
    ) ??
    false;

/// Conversation picker for forwarding. Returns the target conversation id or
/// null when cancelled. Includes Saved Messages, direct chats and groups.
Future<List<String>?> _forwardMessagePicker(
  BuildContext context,
  LoomMessagingSessionController messaging,
) {
  final chosen = <String>{};
  var filter = '';
  final all = messaging.conversations
      .where((c) => !messaging.isPeerBlocked(c.peerAddress))
      .toList();
  final saved = all
      .where((c) => c.kind == models.LoomConversationKind.self)
      .firstOrNull;
  if (saved != null) {
    all.remove(saved);
    all.insert(0, saved);
  }
  return showModalBottomSheet<List<String>>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => StatefulBuilder(
      builder: (context, update) {
        final theme = Theme.of(context);
        final query = filter.trim().toLowerCase();
        final savedName = tr(context, 'Saved Messages', 'پیام‌های ذخیره‌شده');
        final targets = all
            .where(
              (c) =>
                  query.isEmpty ||
                  '${c.title} ${c.peerAddress} ${c == saved ? savedName : ""}'
                      .toLowerCase()
                      .contains(query),
            )
            .toList();
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(context).bottom,
          ),
          child: FractionallySizedBox(
            heightFactor: .88,
            child: SafeArea(
              top: false,
              child: Column(
                children: [
                  ListTile(
                    title: Text(
                      tr(context, 'Forward to', 'فوروارد به'),
                      style: theme.textTheme.titleLarge,
                    ),
                    trailing: CloseButton(
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: TextField(
                      onChanged: (v) => update(() => filter = v),
                      decoration: InputDecoration(
                        prefixIcon: const Icon(LoomIcons.search_rounded),
                        filled: true,
                        border: const OutlineInputBorder(
                          borderRadius: BorderRadius.all(Radius.circular(28)),
                          borderSide: BorderSide.none,
                        ),
                        hintText: tr(
                          context,
                          'Search chats or addresses',
                          'جستجوی گفتگو یا آدرس',
                        ),
                        isDense: true,
                      ),
                    ),
                  ),
                  Expanded(
                    child: targets.isEmpty
                        ? Center(
                            child: Text(
                              tr(context, 'No matches', 'نتیجه‌ای پیدا نشد'),
                            ),
                          )
                        : GridView.builder(
                            keyboardDismissBehavior:
                                ScrollViewKeyboardDismissBehavior.onDrag,
                            padding: const EdgeInsets.all(10),
                            gridDelegate:
                                SliverGridDelegateWithMaxCrossAxisExtent(
                                  maxCrossAxisExtent: 112,
                                  mainAxisExtent:
                                      76 +
                                      MediaQuery.textScalerOf(
                                        context,
                                      ).scale(30),
                                ),
                            itemCount: targets.length,
                            itemBuilder: (context, index) {
                              final c = targets[index];
                              final name = c == saved
                                  ? savedName
                                  : c.title ??
                                        tr(context, 'Conversation', 'گفتگو');
                              final active = chosen.contains(c.id);
                              return Semantics(
                                selected: active,
                                button: true,
                                child: InkWell(
                                  borderRadius: BorderRadius.circular(18),
                                  onTap: () => update(() {
                                    if (!chosen.add(c.id)) chosen.remove(c.id);
                                  }),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Stack(
                                        children: [
                                          if (c == saved)
                                            const CircleAvatar(
                                              radius: 26,
                                              child: Icon(
                                                LoomIcons
                                                    .bookmark_border_rounded,
                                              ),
                                            )
                                          else
                                            LoomAvatar(label: name, size: 52),
                                          if (active ||
                                              c.kind ==
                                                  models
                                                      .LoomConversationKind
                                                      .group)
                                            PositionedDirectional(
                                              end: 0,
                                              bottom: 0,
                                              child: CircleAvatar(
                                                radius: 11,
                                                backgroundColor: active
                                                    ? theme.colorScheme.primary
                                                    : theme
                                                          .colorScheme
                                                          .surfaceContainerHighest,
                                                child: Icon(
                                                  active
                                                      ? LoomIcons.check
                                                      : LoomIcons
                                                            .groups_outlined,
                                                  size: 14,
                                                  color: active
                                                      ? theme
                                                            .colorScheme
                                                            .onPrimary
                                                      : theme
                                                            .colorScheme
                                                            .onSurface,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        name,
                                        textAlign: TextAlign.center,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.labelMedium,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                  if (chosen.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: () =>
                              Navigator.pop(context, chosen.toList()),
                          child: Text(
                            tr(
                              context,
                              'Send to ${chosen.length} chats',
                              'ارسال به ${chosen.length} گفتگو',
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}

/// Compact reaction chips under a bubble. Each chip shows the emoji and the
/// number of senders; the caller's own reaction is highlighted.
class _MessageReactionChips extends StatelessWidget {
  const _MessageReactionChips({
    required this.reactions,
    required this.ownAddress,
    this.onTap,
  });

  final List<LoomReactionEntry> reactions;
  final String? ownAddress;
  final ValueChanged<String>? onTap;

  @override
  Widget build(BuildContext context) {
    final own = ownAddress?.toLowerCase();
    final grouped = <String, int>{};
    var ownEmoji = '';
    for (final reaction in reactions) {
      grouped[reaction.emoji] = (grouped[reaction.emoji] ?? 0) + 1;
      if (own != null && reaction.sender.toLowerCase() == own) {
        ownEmoji = reaction.emoji;
      }
    }
    final entries = grouped.entries.toList(growable: false);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: Wrap(
        spacing: 5,
        runSpacing: 4,
        children: [
          for (final entry in entries)
            LoomStaggerReveal(
              key: ValueKey<String>(entry.key),
              duration: LoomMotion.base,
              offset: 6,
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: onTap == null ? null : () => onTap!(entry.key),
                child: AnimatedContainer(
                  duration: LoomAccessibility.fromContext(context).reduceMotion
                      ? Duration.zero
                      : LoomMotion.fast,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: entry.key == ownEmoji
                        ? context.loom.primary.withValues(alpha: .18)
                        : context.loom.surfaceElevated.withValues(alpha: .82),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: entry.key == ownEmoji
                          ? context.loom.primary.withValues(alpha: .55)
                          : context.loom.border.withValues(alpha: .4),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(entry.key, style: const TextStyle(fontSize: 14)),
                      if (entry.value > 1) ...[
                        const SizedBox(width: 3),
                        Text(
                          '${entry.value}',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Typing row shown above the composer while peers are actively typing.
class _TypingIndicator extends StatefulWidget {
  const _TypingIndicator({required this.peers});

  final Map<String, DateTime> peers;

  @override
  State<_TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<_TypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _clock = AnimationController(
    vsync: this,
    duration: LoomMotion.typingLoop,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncClock();
  }

  @override
  void didUpdateWidget(covariant _TypingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncClock();
  }

  /// The clock only runs while someone is actually typing; an idle indicator
  /// must stay still so background tabs and tests never spin forever.
  void _syncClock() {
    final shouldRun =
        widget.peers.isNotEmpty &&
        !LoomAccessibility.fromContext(context).reduceMotion;
    if (shouldRun && !_clock.isAnimating) {
      _clock.repeat();
    } else if (!shouldRun && _clock.isAnimating) {
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.peers.isEmpty) {
      return const SizedBox.shrink();
    }
    final names = widget.peers.keys.toList(growable: false);
    final label = names.length == 1
        ? tr(
            context,
            '${names.first} is typing…',
            '${names.first} در حال نوشتن…',
          )
        : names.length == 2
        ? tr(context, 'Two people are typing…', 'دو نفر در حال نوشتن…')
        : tr(context, 'Several people are typing…', 'چند نفر در حال نوشتن…');
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 2),
      child: Row(
        children: [
          SizedBox(
            height: 14,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++) ...[
                  if (i > 0) const SizedBox(width: 3),
                  _TypingDot(
                    clock: _clock,
                    index: i,
                    color: context.loom.primary,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(
                context,
              ).textTheme.labelSmall?.copyWith(color: context.loom.textMuted),
            ),
          ),
        ],
      ),
    );
  }
}

class _TypingDot extends StatelessWidget {
  const _TypingDot({
    required this.clock,
    required this.index,
    required this.color,
  });

  final Animation<double> clock;
  final int index;
  final Color color;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: clock,
    builder: (context, _) {
      final wave = math.sin((clock.value - index * 0.18) * 2 * math.pi);
      return Container(
        width: 5,
        height: 5,
        decoration: BoxDecoration(
          color: color.withValues(alpha: .35 + .55 * (wave * .5 + .5)),
          shape: BoxShape.circle,
        ),
      );
    },
  );
}
