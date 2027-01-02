import '../../media/presentation/document_picker.dart';
import 'group_sender.dart';
import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/services.dart';
import 'package:loom_design/loom_design.dart';
import 'package:loom_models/loom_models.dart';
import 'package:loom_protocol/loom_protocol.dart';
import 'package:flutter/material.dart';

import '../../../app/loom_strings.dart';
import '../application/groups_controller.dart';
import '../../messaging/application/messaging_session_controller.dart';
import 'group_join_screen.dart';
import 'group_create_screen.dart';
import 'group_photo_editor.dart';
import 'group_avatar.dart';
import 'group_attachment.dart';
import 'group_info_surface.dart';
import 'group_requests_screen.dart';
import '../../home/presentation/messenger_shell.dart';

Future<String?> showLoomNewGroup(BuildContext context) {
  final groups = LoomGroupsScope.of(context);
  return Navigator.of(context).push<String>(
    MaterialPageRoute<String>(
      builder: (_) => LoomGroupCreateScreen(groups: groups),
    ),
  );
}

class LoomGroupsScreen extends StatefulWidget {
  const LoomGroupsScreen({
    this.initialGroupId,
    this.managementOnly = false,
    super.key,
  });
  final bool managementOnly;
  final String? initialGroupId;
  @override
  State<LoomGroupsScreen> createState() => _LoomGroupsScreenState();
}

class _LoomGroupsScreenState extends State<LoomGroupsScreen>
    with WidgetsBindingObserver {
  LoomGroupsController? _groups;
  String? _selected;
  bool _opened = false;
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _entering = <String>{};
  bool _uploading = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selected = widget.initialGroupId;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_opened) return;
    _opened = true;
    final groups = LoomGroupsScope.of(context);
    _groups = groups;
    if (!widget.managementOnly) groups.setActiveGroup(_selected);
    _text.text = _selected == null ? '' : groups.draft(_selected!);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(groups.open());
    });
  }

  @override
  void dispose() {
    if (!widget.managementOnly) _groups?.setActiveGroup(null);
    WidgetsBinding.instance.removeObserver(this);
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.managementOnly) return;
    _groups?.setActiveGroup(
      state == AppLifecycleState.resumed ? _selected : null,
    );
  }

  void _select(LoomGroupsController groups, String id) {
    if (_selected != null) groups.saveDraft(_selected!, _text.text);
    groups.setActiveGroup(id);
    _entering.clear();
    setState(() {
      _selected = id;
      _text.text = groups.draft(id);
    });
  }

  Future<void> _send(LoomGroupsController groups) async {
    final id = _selected, text = _text.text;
    if (id == null || groups.busy || text.trim().isEmpty) return;
    groups.saveDraft(id, text);
    final previous =
        groups.messages[id]?.map((m) => m.operationId).toSet() ?? <String>{};
    final sent = await groups.send(id, text);
    if (!mounted) return;
    if (sent) {
      _entering.addAll(
        (groups.messages[id] ?? [])
            .where(
              (m) =>
                  m.senderDeviceId == groups.ownDeviceId &&
                  !previous.contains(m.operationId),
            )
            .map((m) => m.operationId),
      );
      if (_selected == id && _text.text == text) _text.clear();
      setState(() {});
    }
    _focus.requestFocus();
  }

  Future<void> _create(LoomGroupsController groups) async {
    final id = await showLoomNewGroup(context);
    if (mounted && id != null) _select(groups, id);
  }

  Future<void> _members(LoomGroupsController groups, LoomGroupState group) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) =>
              LoomGroupsScreen(initialGroupId: group.id, managementOnly: true),
        ),
      );

  Future<bool> _confirm(String title, String detail, String action) =>
      showLoomConfirmDialog(
        context: context,
        title: title,
        message: detail,
        confirmLabel: action,
        destructive: true,
      );

  /// Self-removal from the group. MLS models leaving as a member-list
  /// update without this device; history stays readable (read-only).
  Future<void> _leaveGroup(
    LoomGroupsController groups,
    LoomGroupState group,
  ) async {
    if (groups.busy) return;
    final owner = group.members.any(
      (m) => m.deviceId == groups.ownDeviceId && m.role == 'owner',
    );
    final confirmed = await _confirm(
      owner
          ? tr(context, 'Delete this group?', 'این گروه حذف شود؟')
          : tr(context, 'Leave this group?', 'از این گروه خارج می‌شوید؟'),
      owner
          ? tr(
              context,
              'The group continues for other members, but you leave it and lose its history on this device.',
              'گروه برای بقیه ادامه پیدا می‌کند، اما شما خارج می‌شوید و تاریخچه‌اش روی این دستگاه از دست می‌رود.',
            )
          : tr(
              context,
              'You will stop receiving group messages. Your existing history remains.',
              'دیگر پیام‌های گروه را دریافت نمی‌کنید؛ تاریخچهٔ فعلی باقی می‌ماند.',
            ),
      owner
          ? tr(context, 'Delete and leave', 'حذف و خروج')
          : tr(context, 'Leave', 'خروج'),
    );
    if (!confirmed || !mounted) return;
    final members = group.members
        .where((m) => m.deviceId != groups.ownDeviceId)
        .toList();
    if (members.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              'You are the only member. Invite someone before leaving, or export what you need.',
              'شما تنها عضو هستید. قبل از خروج کسی را دعوت کنید یا اطلاعات لازم را ذخیره کنید.',
            ),
          ),
        ),
      );
      return;
    }
    final ok = await groups.update(group.id, group.title, members);
    if (!mounted) return;
    if (ok) {
      // Back to the catalogue; the device now sees the group read-only.
      groups.setActiveGroup(null);
      setState(() => _selected = null);
    }
  }

  Future<void> _memberAction(
    LoomGroupsController groups,
    LoomGroupState shown,
    LoomGroupMember member,
    String action,
  ) async {
    if (groups.busy) return;
    if (action == 'remove' &&
        !await _confirm(
          tr(context, 'Remove this member?', 'این عضو حذف شود؟'),
          tr(
            context,
            'They will not receive future group messages. Their existing history remains.',
            'این عضو پیام‌های بعدی گروه را دریافت نمی‌کند؛ تاریخچهٔ قبلی او باقی می‌ماند.',
          ),
          tr(context, 'Remove', 'حذف'),
        )) {
      return;
    }
    if (!mounted) return;
    if (action == 'owner' &&
        !await _confirm(
          tr(context, 'Transfer ownership?', 'مالکیت منتقل شود؟'),
          tr(
            context,
            'You will become an admin. The new owner can remove you from the group.',
            'شما مدیر می‌شوید و مالک جدید می‌تواند شما را از گروه حذف کند.',
          ),
          tr(context, 'Transfer', 'انتقال'),
        )) {
      return;
    }
    if (!mounted || groups.busy) return;
    final group = groups.groups.where((g) => g.id == shown.id).firstOrNull;
    if (group == null || group.revision != shown.revision) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr(
              context,
              'The member list changed. Review it and try again.',
              'فهرست اعضا تغییر کرده؛ آن را بررسی و دوباره تلاش کنید.',
            ),
          ),
        ),
      );
      return;
    }
    final own = group.members
        .where((m) => m.deviceId == groups.ownDeviceId)
        .firstOrNull;
    final target = group.members
        .where((m) => m.accountId == member.accountId)
        .firstOrNull;
    if (own == null ||
        own.role == 'member' ||
        target == null ||
        target.role == 'owner' ||
        target.accountId == own.accountId ||
        (['owner', 'admin', 'member'].contains(action) &&
            own.role != 'owner') ||
        (action == 'remove' &&
            target.role != 'member' &&
            own.role != 'owner') ||
        !['remove', 'owner', 'admin', 'member'].contains(action)) {
      return;
    }
    final members = action == 'remove'
        ? group.members.where((m) => m.accountId != member.accountId).toList()
        : group.members
              .map(
                (m) => LoomGroupMember(
                  accountId: m.accountId,
                  deviceId: m.deviceId,
                  identityId: m.identityId,
                  role: m.accountId == member.accountId
                      ? action
                      : action == 'owner' && m.role == 'owner'
                      ? 'admin'
                      : m.role,
                  mlsSignatureKey: m.mlsSignatureKey,
                  mlsSignature: m.mlsSignature,
                ),
              )
              .toList();
    await groups.update(
      group.id,
      group.title,
      members,
      expectedRevision: group.revision,
    );
  }

  Future<void> _rename(
    LoomGroupsController groups,
    LoomGroupState group,
  ) async {
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => LoomAsyncTextDialog(
        title: tr(c, 'Edit group name', 'ویرایش نام گروه'),
        label: tr(c, 'Group name', 'نام گروه'),
        initialValue: group.title,
        maxLength: 100,
        actionLabel: tr(c, 'Save', 'ذخیره'),
        cancelLabel: tr(c, 'Cancel', 'لغو'),
        failureLabel: tr(
          c,
          'The name could not be saved. Check your connection and try again.',
          'نام ذخیره نشد. اتصال را بررسی و دوباره تلاش کنید.',
        ),
        validator: (value) => value == null || value.trim().isEmpty
            ? tr(c, 'Enter a group name.', 'نام گروه را وارد کنید.')
            : null,
        onSubmit: (title) => title == group.title
            ? Future.value(true)
            : groups.update(
                group.id,
                title,
                group.members,
                expectedRevision: group.revision,
              ),
      ),
    );
  }

  Future<void> _addMember(
    LoomGroupsController groups,
    LoomGroupState group,
  ) async {
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (c) => LoomAsyncTextDialog(
        title: tr(c, 'Add by username', 'افزودن با نام کاربری'),
        label: tr(c, 'Username or address', 'نام کاربری یا آدرس'),
        hint: '@name:home.example',
        textDirection: TextDirection.ltr,
        actionLabel: tr(c, 'Add', 'افزودن'),
        cancelLabel: tr(c, 'Cancel', 'لغو'),
        failureLabel: tr(
          c,
          'This member could not be added. Check the username and connection, then try again.',
          'عضو اضافه نشد. نام کاربری و اتصال را بررسی و دوباره تلاش کنید.',
        ),
        validator: (value) {
          try {
            final home = groups.onboarding.receipt?.homeNode;
            if (home == null ||
                value == null ||
                value.trim().isEmpty ||
                !LoomAddress.normalizeInput(
                  value,
                  homeNode: home,
                ).isSameNode(home)) {
              return tr(
                c,
                'Enter a username on your server.',
                'نام کاربری در سرور خود وارد کنید.',
              );
            }
          } on FormatException {
            return tr(
              c,
              'Enter a valid username or address.',
              'نام کاربری یا آدرس معتبر وارد کنید.',
            );
          }
          return null;
        },
        onSubmit: (address) => groups.addContact(group.id, address),
      ),
    );
  }

  Future<void> _openMember(
    LoomGroupsController groups,
    LoomGroupMember member,
  ) async {
    try {
      final address = await groups.memberAddress(member);
      if (!mounted) return;
      final messaging = LoomMessagingSessionScope.of(context);
      final conversation = await messaging.startConversation(address);
      if (!mounted) return;
      if (conversation == null) {
        throw StateError(messaging.errorMessage ?? 'Unable to open chat');
      }
      if (!widget.managementOnly) groups.setActiveGroup(null);
      await Navigator.of(
        context,
      ).pushNamed('/messenger', arguments: conversation.id);
      if (mounted && !widget.managementOnly) groups.setActiveGroup(_selected);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                'Unable to open private chat. Reconnect and try again.',
                'چت خصوصی باز نشد؛ اتصال را بررسی و دوباره تلاش کنید.',
              ),
            ),
          ),
        );
      }
    }
  }

  Future<void> _invite(
    LoomGroupsController groups,
    LoomGroupState group,
  ) async {
    final choice = await showLoomActionSheet<String>(
      context: context,
      title: tr(context, 'Invite link', 'لینک دعوت'),
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LoomDetailTile(
            leading: const Icon(LoomIcons.link),
            title: Text(
              tr(
                context,
                'Anyone with the link can join',
                'عضویت آزاد با لینک',
              ),
            ),
            onTap: () => Navigator.pop(context, 'open'),
          ),
          LoomDetailTile(
            leading: const Icon(LoomIcons.people_outline_rounded),
            title: Text(
              tr(
                context,
                'Administrator approval required',
                'عضویت با تأیید مدیر',
              ),
            ),
            onTap: () => Navigator.pop(context, 'approval'),
          ),
          LoomDetailTile(
            leading: Icon(
              LoomIcons.close_rounded,
              color: context.loom.critical,
            ),
            title: Text(
              tr(context, 'Revoke invitation links', 'لغو لینک‌های دعوت'),
            ),
            onTap: () => Navigator.pop(context, 'revoke'),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'revoke') {
      final confirmed = await showLoomConfirmDialog(
        context: context,
        title: tr(
          context,
          'Revoke invitation links?',
          'لینک‌های دعوت لغو شوند؟',
        ),
        message: tr(
          context,
          'Existing members stay. Unfinished requests using these links cannot join.',
          'اعضای فعلی می‌مانند؛ درخواست‌های تکمیل‌نشده با این لینک‌ها دیگر پذیرفته نمی‌شوند.',
        ),
        confirmLabel: tr(context, 'Revoke', 'لغو لینک'),
        destructive: true,
      );
      if (confirmed) await groups.revokeInvites(group.id);
      return;
    }
    final link = await groups.createInvite(group.id, choice);
    if (!mounted || link == null) return;
    await showDialog<void>(
      context: context,
      builder: (context) => LoomGlassDialog(
        title: tr(context, 'Group invitation', 'دعوت به گروه'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr(context, 'Close', 'بستن')),
          ),
          FilledButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: link));
              if (context.mounted) Navigator.pop(context);
            },
            icon: const Icon(LoomIcons.copy_outlined),
            label: Text(tr(context, 'Copy link', 'کپی لینک')),
          ),
        ],
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr(
                context,
                'Valid for 7 days. Creating another link replaces this one.',
                'اعتبار ۷ روز؛ ساخت لینک جدید، این لینک را لغو می‌کند.',
              ),
            ),
            const SizedBox(height: 12),
            LoomGlassSurface(
              padding: const EdgeInsets.all(16),
              child: SelectableText(link, textDirection: TextDirection.ltr),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _requests(
    LoomGroupsController groups,
    LoomGroupState group,
  ) async {
    await groups.open();
    if (!mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => LoomGroupRequestsScreen(groupId: group.id),
      ),
    );
  }

  Future<void> _attach(LoomGroupsController groups, String id) async {
    final send = groups.sendAttachment;
    if (send == null || _uploading) return;
    final kind = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final entry in [
              ('image', LoomIcons.photo_library_outlined, 'Photo', 'تصویر'),
              ('video', LoomIcons.videocam_outlined, 'Video', 'ویدیو'),
              ('audio', LoomIcons.music_note_outlined, 'Audio', 'صوت'),
              ('file', LoomIcons.attach_file_rounded, 'File', 'فایل'),
            ])
              ListTile(
                leading: CircleAvatar(
                  backgroundColor: switch (entry.$1) {
                    'image' => const Color(0xff7857ce),
                    'video' => const Color(0xffcc4251),
                    'audio' => const Color(0xffc33e76),
                    _ => const Color(0xff3976d4),
                  },
                  child: Icon(entry.$2, color: Colors.white, size: 20),
                ),
                title: Text(tr(context, entry.$3, entry.$4)),
                onTap: () => Navigator.pop(context, entry.$1),
              ),
          ],
        ),
      ),
    );
    if (kind == null || !mounted) return;
    setState(() => _uploading = true);
    File? ownedDocument;
    try {
      final session = LoomMessagingSessionScope.maybeOf(context);
      final authorized = session?.captureSendAuthorization();
      final document = kind == 'file'
          ? await pickLoomDocument(
              context,
              session?.mediaUploadLimit ?? 33554432,
            )
          : null;
      if (document != null && document.owned) ownedDocument = document.file;
      final XFile? selected = switch (kind) {
        'image' => await ImagePicker().pickImage(source: ImageSource.gallery),
        'video' => await ImagePicker().pickVideo(source: ImageSource.gallery),
        'audio' => await openFile(
          acceptedTypeGroups: [
            const XTypeGroup(
              label: 'Audio',
              extensions: ['mp3', 'm4a', 'ogg', 'wav', 'flac', 'aac'],
              mimeTypes: ['audio/*'],
            ),
          ],
        ),
        _ => document == null ? null : XFile(document.file.path),
      };
      if (selected == null || !mounted) return;
      if (_selected != id || authorized?.call() == false) return;
      final mediaKind = kind;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(tr(context, 'Preview attachment', 'پیش‌نمایش پیوست')),
          content: SizedBox(
            width: 360,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (mediaKind == 'image')
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 280),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.file(
                          File(selected.path),
                          fit: BoxFit.contain,
                          errorBuilder: (context, error, stack) => Icon(
                            LoomIcons.broken_image_outlined,
                            size: 48,
                            color: context.loom.textMuted,
                          ),
                        ),
                      ),
                    )
                  else
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Icon(
                        mediaKind == 'video'
                            ? LoomIcons.videocam_outlined
                            : kind == 'audio'
                            ? LoomIcons.music_note_outlined
                            : LoomIcons.insert_drive_file_outlined,
                        size: 52,
                        color: context.loom.primary,
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    selected.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _text,
                    minLines: 1,
                    maxLines: 4,
                    maxLength: 2000,
                    decoration: InputDecoration(
                      hintText: tr(context, 'Add a caption', 'افزودن توضیح'),
                      counterText: '',
                    ),
                    onChanged: (value) => groups.saveDraft(id, value),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr(context, 'Cancel', 'لغو')),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(context, true),
              icon: const Icon(LoomIcons.send_rounded),
              label: Text(tr(context, 'Send', 'ارسال')),
            ),
          ],
        ),
      );
      if (confirmed != true ||
          !mounted ||
          _selected != id ||
          authorized?.call() == false) {
        return;
      }
      final previous =
          groups.messages[id]?.map((m) => m.operationId).toSet() ?? <String>{};
      final caption = _text.text;
      final sent = await send(id, File(selected.path), mediaKind, caption);
      if (!mounted) return;
      if (sent) {
        _entering.addAll(
          (groups.messages[id] ?? [])
              .where(
                (m) =>
                    m.senderDeviceId == groups.ownDeviceId &&
                    !previous.contains(m.operationId),
              )
              .map((m) => m.operationId),
        );
        if (_selected == id && _text.text == caption) _text.clear();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                'Attachment was not sent. Check the server file limit and retry.',
                'فایل ارسال نشد؛ محدودیت حجم سرور را بررسی و دوباره تلاش کنید.',
              ),
            ),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                'Unable to read this file',
                'خواندن این فایل ممکن نیست',
              ),
            ),
          ),
        );
      }
    } finally {
      if (ownedDocument != null) {
        try {
          await ownedDocument.delete();
        } on FileSystemException {
          // Android can already have evicted the cache entry.
        }
      }
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = LoomGroupsScope.of(context);
    final group = groups.groups.where((g) => g.id == _selected).firstOrNull;
    final narrow = MediaQuery.sizeOf(context).width < 900;
    void backToList() {
      if (_selected != null) groups.saveDraft(_selected!, _text.text);
      groups.setActiveGroup(null);
      setState(() => _selected = null);
    }

    if (widget.managementOnly) {
      if (group == null) {
        return Scaffold(
          appBar: LoomGlassAppBar(
            title: Text(tr(context, 'Group info', 'اطلاعات گروه')),
          ),
          body: Center(
            child: groups.busy
                ? const CircularProgressIndicator()
                : Text(
                    tr(
                      context,
                      'This group is no longer available.',
                      'این گروه دیگر در دسترس نیست.',
                    ),
                  ),
          ),
        );
      }
      final messaging = LoomMessagingSessionScope.maybeOf(context);
      final conversation = messaging?.conversations
          .where((c) => c.id == group.id)
          .firstOrNull;
      return LoomGroupInfoSurface(
        groups: groups,
        group: group,
        onOpenMember: (member) => unawaited(_openMember(groups, member)),
        onMemberAction: (member, action) =>
            unawaited(_memberAction(groups, group, member, action)),
        onLeave: groups.busy
            ? null
            : () => unawaited(_leaveGroup(groups, group)),
        onAddMember: () => unawaited(_addMember(groups, group)),
        onInvite: () => unawaited(_invite(groups, group)),
        onRequests: () => unawaited(_requests(groups, group)),
        onRename: () => unawaited(_rename(groups, group)),
        onPhoto: () => unawaited(
          showDialog<void>(
            context: context,
            barrierDismissible: false,
            builder: (_) => LoomGroupPhotoEditor(
              groups: groups,
              groupId: group.id,
              title: group.title,
            ),
          ),
        ),
        muted: conversation?.isMuted ?? false,
        onNotifications: messaging == null || conversation == null
            ? null
            : () => unawaited(
                messaging.setConversationMuted(group.id, !conversation.isMuted),
              ),
        onMedia: messaging == null
            ? null
            : () => Navigator.of(context).push<void>(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      LoomConversationMediaScreen(conversationId: group.id),
                ),
              ),
      );
    }
    if (group != null && LoomMessagingSessionScope.maybeOf(context) != null) {
      return Scaffold(
        body: LoomConversationSurface(
          conversationId: group.id,
          onBack: backToList,
        ),
      );
    }
    return PopScope(
      canPop: !narrow || _selected == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) backToList();
      },
      child: Scaffold(
        appBar: LoomGlassAppBar(
          leading: narrow && _selected != null
              ? BackButton(onPressed: backToList)
              : null,
          title: Text(group?.title ?? tr(context, 'Groups', 'گروه‌ها')),
          actions: [
            IconButton(
              onPressed: groups.busy
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const LoomGroupJoinScreen(),
                      ),
                    ),
              icon: const Icon(LoomIcons.link),
              tooltip: tr(context, 'Join with link', 'عضویت با لینک'),
            ),
            if (group != null)
              IconButton(
                onPressed: groups.busy ? null : () => _members(groups, group),
                icon: const Icon(LoomIcons.people_outline_rounded),
                tooltip: tr(context, 'Members', 'اعضا'),
              ),
            IconButton(
              onPressed: groups.busy ? null : () => groups.open(),
              icon: const Icon(LoomIcons.refresh_rounded),
              tooltip: tr(context, 'Sync', 'همگام‌سازی'),
            ),
            IconButton(
              onPressed: groups.busy ? null : () => _create(groups),
              icon: const Icon(LoomIcons.add_rounded),
              tooltip: tr(context, 'New group', 'گروه جدید'),
            ),
          ],
        ),
        body: Column(
          children: [
            if (groups.busy) const LinearProgressIndicator(minHeight: 2),
            if (groups.error != null)
              MaterialBanner(
                content: Text(groups.error!),
                actions: [
                  TextButton(
                    onPressed: groups.busy ? null : () => groups.open(),
                    child: Text(tr(context, 'Retry', 'تلاش مجدد')),
                  ),
                ],
              ),
            if (groups.pendingCount > 0)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Text(
                  tr(
                    context,
                    'Encrypted delivery pending; reconnect to retry.',
                    'ارسال رمزگذاری‌شده در انتظار است؛ برای تلاش مجدد متصل شوید.',
                  ),
                ),
              ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, size) {
                  final catalogue = ListView(
                    children: [
                      if (groups.groups.isEmpty)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            tr(
                              context,
                              'No groups yet. Create a group or sync an invitation after verifying its members.',
                              'هنوز گروهی ندارید. گروه بسازید یا پس از تأیید اعضا، دعوت را همگام کنید.',
                            ),
                          ),
                        ),
                      for (final item in groups.groups)
                        ListTile(
                          selected: _selected == item.id,
                          leading: LoomGroupAvatar(
                            groupId: item.id,
                            label: item.title,
                            groups: groups,
                          ),
                          title: Text(item.title),
                          trailing: (groups.unreadCounts[item.id] ?? 0) > 0
                              ? Badge(
                                  label: Text(
                                    '${groups.unreadCounts[item.id]}',
                                  ),
                                )
                              : null,
                          subtitle: Text(
                            tr(
                              context,
                              '${item.members.map((m) => m.accountId).toSet().length} members · encrypted',
                              '${item.members.map((m) => m.accountId).toSet().length} عضو · رمزگذاری‌شده',
                            ),
                          ),
                          onTap: () => _select(groups, item.id),
                        ),
                    ],
                  );
                  if (group == null) return catalogue;
                  final rows =
                      groups.messages[group.id] ?? const <LoomGroupMessage>[];
                  final member = group.members.any(
                    (m) => m.deviceId == groups.ownDeviceId,
                  );
                  final chat = Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(
                          member
                              ? tr(
                                  context,
                                  'End-to-end encrypted with MLS',
                                  'رمزگذاری سرتاسری با MLS',
                                )
                              : tr(
                                  context,
                                  'This device was removed. History is read-only.',
                                  'این دستگاه حذف شده؛ تاریخچه فقط خواندنی است.',
                                ),
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          reverse: true,
                          padding: const EdgeInsets.all(16),
                          itemCount: rows.length,
                          itemBuilder: (context, index) {
                            final message = rows[rows.length - index - 1],
                                own =
                                    message.senderDeviceId ==
                                    groups.ownDeviceId;
                            final receipt = own
                                ? groups.readReceiptFor(
                                    group.id,
                                    message.operationId,
                                  )
                                : null;
                            final fullyRead =
                                receipt != null &&
                                receipt.totalRecipients > 0 &&
                                receipt.readCount >= receipt.totalRecipients;
                            final sender = message.senderDeviceId;
                            final label = own
                                ? null
                                : groups.senderLabel(sender);
                            bool joins(int offset) {
                              final i = rows.length - 1 - index + offset;
                              if (i < 0 || i >= rows.length) return false;
                              final other = rows[i],
                                  date = message.createdAt,
                                  time = other.createdAt;
                              return other.senderDeviceId == sender &&
                                  date != null &&
                                  time != null &&
                                  DateUtils.isSameDay(
                                    date.toLocal(),
                                    time.toLocal(),
                                  ) &&
                                  date.difference(time).abs() <
                                      const Duration(minutes: 10);
                            }

                            return LoomGroupSender(
                              key: ValueKey(
                                '${group.id}:${message.operationId}',
                              ),
                              label: label,
                              identity: sender,
                              continues: joins(1),
                              child: LoomSendReveal(
                                animate:
                                    own &&
                                    _entering.contains(message.operationId),
                                onEnd: () =>
                                    _entering.remove(message.operationId),
                                child: Align(
                                  alignment: own
                                      ? AlignmentDirectional.centerEnd
                                      : AlignmentDirectional.centerStart,
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxWidth: 560,
                                    ),
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 5,
                                      ),
                                      child: LoomGlassSurface(
                                        radius: 16,
                                        padding: const EdgeInsets.all(12),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (label != null && !joins(-1))
                                              Text(
                                                label,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: Theme.of(context)
                                                    .textTheme
                                                    .labelMedium
                                                    ?.copyWith(
                                                      color: groupSenderColor(
                                                        context,
                                                        sender,
                                                      ),
                                                      fontWeight:
                                                          FontWeight.w700,
                                                    ),
                                              ),
                                            if (message.reply != null)
                                              Container(
                                                width: double.infinity,
                                                margin: const EdgeInsets.only(
                                                  bottom: 8,
                                                ),
                                                padding:
                                                    const EdgeInsetsDirectional.fromSTEB(
                                                      10,
                                                      7,
                                                      10,
                                                      7,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: context.loom.primary
                                                      .withValues(alpha: .08),
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                  border: BorderDirectional(
                                                    start: BorderSide(
                                                      color:
                                                          context.loom.primary,
                                                      width: 2,
                                                    ),
                                                  ),
                                                ),
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    if (message.reply!['sender']
                                                        is String)
                                                      Text(
                                                        message.reply!['sender']
                                                            as String,
                                                        maxLines: 1,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                        style: Theme.of(context)
                                                            .textTheme
                                                            .labelSmall
                                                            ?.copyWith(
                                                              color: context
                                                                  .loom
                                                                  .primary,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w700,
                                                            ),
                                                      ),
                                                    Text(
                                                      message.reply!['text']
                                                              as String? ??
                                                          '',
                                                      maxLines: 2,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: Theme.of(
                                                        context,
                                                      ).textTheme.bodySmall,
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            if (message.attachment != null)
                                              LoomGroupAttachment(
                                                media: message.attachment!,
                                                // The endpoint can be absent
                                                // while the node is switching
                                                // or after an expired session;
                                                // never force-unwrap here.
                                                home:
                                                    groups
                                                        .onboarding
                                                        .nodes
                                                        .selectedEndpoint
                                                        ?.authority ??
                                                    '',
                                              ),
                                            if (message.text.isNotEmpty)
                                              SelectableText(message.text),
                                            if (message.createdAt != null) ...[
                                              const SizedBox(height: 4),
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                mainAxisAlignment:
                                                    MainAxisAlignment.end,
                                                children: [
                                                  Text(
                                                    MaterialLocalizations.of(
                                                      context,
                                                    ).formatTimeOfDay(
                                                      TimeOfDay.fromDateTime(
                                                        message.createdAt!
                                                            .toLocal(),
                                                      ),
                                                    ),
                                                    textDirection:
                                                        TextDirection.ltr,
                                                    style: Theme.of(context)
                                                        .textTheme
                                                        .labelSmall
                                                        ?.copyWith(
                                                          color: context
                                                              .loom
                                                              .textMuted,
                                                        ),
                                                  ),
                                                  if (own) ...[
                                                    const SizedBox(width: 4),
                                                    Tooltip(
                                                      message:
                                                          groups
                                                              .isMessagePending(
                                                                message
                                                                    .operationId,
                                                              )
                                                          ? tr(
                                                              context,
                                                              'Waiting for server receipt',
                                                              'در انتظار تأیید سرور',
                                                            )
                                                          : fullyRead
                                                          ? tr(
                                                              context,
                                                              'Read by all group members',
                                                              'همهٔ اعضای گروه خوانده‌اند',
                                                            )
                                                          : receipt != null &&
                                                                receipt.totalRecipients >
                                                                    0
                                                          ? tr(
                                                              context,
                                                              'Read by ${receipt.readCount} of ${receipt.totalRecipients}',
                                                              'خوانده‌شده توسط ${receipt.readCount} از ${receipt.totalRecipients} عضو',
                                                            )
                                                          : tr(
                                                              context,
                                                              'Accepted by group server',
                                                              'پذیرفته‌شده توسط سرور گروه',
                                                            ),
                                                      child: Icon(
                                                        groups.isMessagePending(
                                                              message
                                                                  .operationId,
                                                            )
                                                            ? LoomIcons
                                                                  .schedule_rounded
                                                            : fullyRead
                                                            ? LoomIcons
                                                                  .done_all_rounded
                                                            : LoomIcons
                                                                  .check_rounded,
                                                        size: 14,
                                                        color: fullyRead
                                                            ? context
                                                                  .loom
                                                                  .readReceipt
                                                            : context
                                                                  .loom
                                                                  .textMuted,
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ],
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      if (member)
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: LoomGlassComposer(
                            controller: _text,
                            focusNode: _focus,
                            sending: _uploading || groups.busy,
                            hintText: tr(context, 'Message', 'پیام'),
                            attachTooltip: tr(
                              context,
                              'Attach file or media',
                              'ارسال فایل یا مدیا',
                            ),
                            voiceTooltip: tr(
                              context,
                              'Voice message',
                              'پیام صوتی',
                            ),
                            sendTooltip: tr(context, 'Send', 'ارسال'),
                            onChanged: (value) =>
                                groups.saveDraft(group.id, value),
                            onSend: groups.ready && !groups.busy && !_uploading
                                ? () => _send(groups)
                                : null,
                            onAttach:
                                groups.ready &&
                                    !groups.busy &&
                                    !_uploading &&
                                    groups.sendAttachment != null
                                ? () => _attach(groups, group.id)
                                : null,
                          ),
                        ),
                    ],
                  );
                  if (size.maxWidth < 900) return chat;
                  return Row(
                    children: [
                      SizedBox(width: 280, child: catalogue),
                      const VerticalDivider(width: 1),
                      Expanded(child: chat),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
