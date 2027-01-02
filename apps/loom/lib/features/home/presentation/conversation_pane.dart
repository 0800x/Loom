part of 'messenger_shell.dart';

/// Motion duration honoring the reduced-motion accessibility preference.
Duration _motionDuration(BuildContext context, int milliseconds) =>
    LoomAccessibility.fromContext(context).reduceMotion
    ? Duration.zero
    : Duration(milliseconds: milliseconds);

class _ConversationPane extends StatefulWidget {
  const _ConversationPane({
    required this.preview,
    required this.messaging,
    required this.conversation,
    required this.drafts,
    this.onBack,
    this.onToggleDetails,
    super.key,
  });

  final bool preview;
  final LoomMessagingSessionController? messaging;
  final models.LoomConversation? conversation;
  final _ConversationDrafts drafts;
  final VoidCallback? onBack;
  final VoidCallback? onToggleDetails;

  @override
  State<_ConversationPane> createState() => _ConversationPaneState();
}

class _ConversationPaneState extends State<_ConversationPane>
    with WidgetsBindingObserver {
  final composer = TextEditingController();
  final composerFocus = FocusNode();
  LoomMention? _mentionQuery;
  final _profileOriginKey = GlobalKey();
  final _menuOriginKey = GlobalKey();
  late final ScrollController messageScroll;
  bool sending = false;
  bool _uploading = false;

  void _revealOutgoing() {
    if (messageScroll.hasClients) messageScroll.jumpTo(0);
  }

  bool _mediaPreviewOpen = false;
  bool searching = false;
  bool expressionsOpen = false;
  bool gifTab = false;

  void _toggleExpressions() {
    if (expressionsOpen) {
      setState(() => expressionsOpen = false);
      composerFocus.requestFocus();
    } else {
      composerFocus.unfocus();
      setState(() => expressionsOpen = true);
    }
  }

  void _insertExpression(String symbol) {
    final selection = composer.selection;
    var start = selection.isValid ? selection.start : composer.text.length;
    final end = selection.isValid ? selection.end : start;
    if (symbol.isEmpty && start == end && start > 0) {
      start -= composer.text.substring(0, start).characters.last.length;
    }
    final next = composer.text.replaceRange(start, end, symbol);
    if (next.length > 32000) return;
    composer.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + symbol.length),
    );
  }

  void _keyboardChanged() {
    if (mounted && composerFocus.hasFocus && expressionsOpen) {
      setState(() => expressionsOpen = false);
    }
  }

  String query = '';
  bool calling = false;
  String? _readSnapshot;
  bool _readScheduled = false;
  final _messageKeys = <String, GlobalKey>{};
  final _selectedMessageIds = <String>{};
  String? _highlighted;
  Timer? _highlightTimer;
  final _knownMessages = <String>{};
  final _enteringMessages = <String>{};
  bool _openChoreo = false;
  Timer? _openChoreoTimer;
  final _openRevealed = <String>{};
  DateTime? _latestMessageAt;
  int _scrollEpoch = 0;
  List<LoomVisibleMessage>? _observedMessages;
  final _messagesByClientId = <String, LoomVisibleMessage>{};
  final _messagesById = <String, LoomVisibleMessage>{};
  final _messageIndexes = <String, int>{};

  String? get _draftId => widget.preview ? 'preview' : widget.conversation?.id;

  @override
  void initState() {
    super.initState();
    composerFocus.addListener(_keyboardChanged);
    messageScroll = ScrollController(
      initialScrollOffset: widget.drafts.scrollOffsets[_draftId] ?? 0,
    );
    WidgetsBinding.instance.addObserver(this);
    messageScroll.addListener(_scheduleRead);
    messageScroll.addListener(_saveScroll);
    composer.value = widget.drafts[_draftId] ?? TextEditingValue.empty;
    composer.addListener(_saveDraft);
    composer.addListener(_notifyTyping);
    composer.addListener(_trackMention);
    _observeMessages(initial: true);
    if (!widget.preview) _startOpenChoreo();
  }

  /// Keeps the @mention suggestion strip in sync with the caret. The strip
  /// itself only rebuilds when the typed fragment actually changes.
  void _trackMention() {
    final selection = composer.selection;
    final caret = selection.isValid && selection.isCollapsed
        ? selection.baseOffset
        : composer.text.length;
    final next = loomActiveMention(composer.text, caret);
    final current = _mentionQuery;
    if (next == null && current == null) return;
    if (next != null &&
        current != null &&
        next.start == current.start &&
        next.token == current.token) {
      return;
    }
    if (mounted) {
      setState(() => _mentionQuery = next);
    } else {
      _mentionQuery = next;
    }
  }

  void _observeMessages({bool initial = false}) {
    final id = widget.conversation?.id;
    final all = id == null
        ? const <LoomVisibleMessage>[]
        : widget.messaging?.visibleMessagesFor(id) ??
              const <LoomVisibleMessage>[];
    if (!initial && identical(all, _observedMessages)) return;
    _observedMessages = all;
    _messagesByClientId.clear();
    _messagesById.clear();
    for (final message in all) {
      _messagesByClientId[message.record.clientId] = message;
      _messagesById[message.record.id] = message;
    }
    final ids = _messagesByClientId.keys.toSet();
    final inserted = ids.difference(_knownMessages);
    final nearBottom =
        messageScroll.positions.length != 1 || messageScroll.offset <= 80;
    final latest = _latestMessageAt;
    final newTail = all.any(
      (m) =>
          inserted.contains(m.record.clientId) &&
          (latest == null || !m.record.createdAt.isBefore(latest)),
    );
    if (!initial && newTail && nearBottom) {
      _enteringMessages.addAll(
        all
            .where(
              (m) =>
                  inserted.contains(m.record.clientId) &&
                  (latest == null || !m.record.createdAt.isBefore(latest)),
            )
            .map((m) => m.record.clientId),
      );
    }
    if (!initial && inserted.isNotEmpty && messageScroll.hasClients) {
      final epoch = ++_scrollEpoch;
      GlobalKey? anchor;
      double? anchorY;
      if (!nearBottom) {
        for (final key in _messageKeys.values) {
          final box = key.currentContext?.findRenderObject();
          if (box is RenderBox && box.attached && box.hasSize) {
            final y = box.localToGlobal(Offset.zero).dy;
            if (y >= 90 && y <= MediaQuery.sizeOf(context).height - 140) {
              anchor = key;
              anchorY = y;
              break;
            }
          }
        }
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || epoch != _scrollEpoch || !messageScroll.hasClients) {
          return;
        }
        if (nearBottom && newTail) {
          final duration = LoomAccessibility.fromContext(context).reduceMotion
              ? Duration.zero
              : LoomMotion.fast;
          if (duration == Duration.zero) {
            messageScroll.jumpTo(0);
          } else {
            unawaited(
              messageScroll.animateTo(
                0,
                duration: duration,
                curve: LoomMotion.standard,
              ),
            );
          }
        } else if (anchor != null && anchorY != null) {
          final box = anchor.currentContext?.findRenderObject();
          if (box is RenderBox && box.attached && box.hasSize) {
            final delta = anchorY - box.localToGlobal(Offset.zero).dy;
            if (delta.abs() > .5) {
              messageScroll.jumpTo(
                (messageScroll.offset + delta)
                    .clamp(0.0, messageScroll.position.maxScrollExtent)
                    .toDouble(),
              );
            }
          }
        }
      });
    }
    _latestMessageAt = all.isEmpty
        ? null
        : all
              .map((m) => m.record.createdAt)
              .reduce((a, b) => a.isAfter(b) ? a : b);
    _messageKeys.removeWhere((key, _) => !ids.contains(key));
    _selectedMessageIds.retainAll(ids);
    _enteringMessages.retainAll(ids);
    _knownMessages
      ..clear()
      ..addAll(ids);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _scheduleRead();
    }
  }

  void _scheduleRead() {
    if (_readScheduled || !mounted) return;
    _readScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _readScheduled = false;
      if (!mounted ||
          !TickerMode.valuesOf(context).enabled ||
          (WidgetsBinding.instance.lifecycleState != null &&
              WidgetsBinding.instance.lifecycleState !=
                  AppLifecycleState.resumed) ||
          (messageScroll.positions.length == 1 && messageScroll.offset > 80)) {
        return;
      }
      final id = widget.conversation?.id;
      final messaging = widget.messaging;
      if (id == null || messaging == null) {
        return;
      }
      messaging.watchConversation(id, owner: this);
      final fingerprint =
          '$id:${messaging.visibleMessagesFor(id).where((m) => m.readable).map((m) => m.record.clientId).join(',')}';
      if (_readSnapshot == fingerprint) {
        return;
      }
      _readSnapshot = fingerprint;
      unawaited(messaging.markConversationRead(id));
    });
  }

  /// Candidates for the active @fragment: self, the direct peer and group
  /// members with a known address, capped to a readable strip.
  List<({String address, String label})> _mentionSuggestions(
    BuildContext context,
  ) {
    final query = _mentionQuery;
    final session = widget.messaging;
    if (query == null || widget.preview || session == null) {
      return const [];
    }
    final found = <({String address, String label})>[];
    void add(String? address, String label) {
      if (address == null || address.isEmpty) return;
      if (found.any((c) => c.address == address)) return;
      found.add((address: address, label: label));
    }

    add(session.onboarding.receipt?.address, tr(context, 'You', 'شما'));
    final conversation = widget.conversation;
    final peer = conversation?.peerAddress;
    if (peer != null) {
      add(peer, conversation?.title ?? peer.split(':').first);
    }
    final groups = session.groupsController;
    final group = groups?.groups
        .where((g) => g.id == conversation?.id)
        .firstOrNull;
    if (groups != null && group != null) {
      for (final member in group.members) {
        add(groups.memberCachedAddress(member), groups.memberLabel(member));
      }
    }
    final fragment = query.token.toLowerCase();
    return found
        .where(
          (c) =>
              c.address.toLowerCase().contains(fragment) ||
              c.label.toLowerCase().contains(fragment),
        )
        .take(6)
        .toList(growable: false);
  }

  /// Replaces the active @fragment with the full address and keeps the
  /// caret right after the inserted trailing space.
  void _applyMention(String address) {
    final query = _mentionQuery;
    if (query == null) return;
    final text = composer.text;
    final selection = composer.selection;
    final caret = selection.isValid && selection.isCollapsed
        ? selection.baseOffset
        : text.length;
    if (caret < query.start + 1 || caret > text.length) return;
    // Stored addresses already carry the leading '@' (e.g. @alice:home).
    final token = address.startsWith('@') ? address : '@$address';
    final replaced = text.replaceRange(query.start, caret, '$token ');
    composer.value = TextEditingValue(
      text: replaced,
      selection: TextSelection.collapsed(
        offset: query.start + token.length + 1,
      ),
    );
    _mentionQuery = null;
    composerFocus.requestFocus();
    if (mounted) setState(() {});
  }

  /// Opens the chat or profile behind a tapped @mention: exact addresses and
  /// already-known usernames win, bare names fall back to the Home Node, and
  /// addresses with no local conversation open the peer profile surface.
  Future<void> _openMention(String token) async {
    if (widget.preview) return;
    final session = widget.messaging;
    final receipt = session?.onboarding.receipt;
    if (session == null || receipt == null) return;
    final group = session.groupsController?.groups
        .where((g) => g.id == widget.conversation?.id)
        .firstOrNull;
    final groups = session.groupsController;
    final known = <String?>[
      widget.conversation?.peerAddress,
      if (group != null && groups != null)
        for (final member in group.members) groups.memberCachedAddress(member),
      for (final conversation in session.conversations)
        conversation.peerAddress,
      receipt.address,
    ];
    final address = loomResolveMentionAddress(
      token,
      knownAddresses: known,
      homeNode: receipt.homeNode,
    );
    if (address == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                'This mention does not match a Loom user.',
                'این اشاره با هیچ کاربر Loom مطابقت ندارد.',
              ),
            ),
          ),
        );
      }
      return;
    }
    final canonical = address.toLowerCase();
    final current = widget.conversation;
    if (canonical == receipt.address.toLowerCase()) {
      final saved = session.conversations
          .where((c) => c.kind == models.LoomConversationKind.self)
          .firstOrNull;
      if (saved != null && saved.id != current?.id) {
        await Navigator.push<void>(
          context,
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              body: LoomConversationSurface(
                conversationId: saved.id,
                onBack: () => Navigator.pop(context),
              ),
            ),
          ),
        );
      }
      return;
    }
    final existing = session.conversations
        .where(
          (c) =>
              c.kind == models.LoomConversationKind.direct &&
              c.peerAddress?.toLowerCase() == canonical,
        )
        .firstOrNull;
    if (existing != null && existing.id != current?.id) {
      await Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: LoomConversationSurface(
              conversationId: existing.id,
              onBack: () => Navigator.pop(context),
            ),
          ),
        ),
      );
      return;
    }
    if (existing == null) {
      _openMentionProfile(session, address);
    } else if (mounted) {
      // The mention points at the chat we are already in: show the profile
      // so the tap still does something visible.
      _openMentionProfile(session, address);
    }
  }

  void _openMentionProfile(
    LoomMessagingSessionController session,
    String address,
  ) {
    final username = address.startsWith('@')
        ? address.substring(1).split(':').first
        : address;
    unawaited(
      showLoomPeerProfile(
        context,
        address: address,
        displayName: username,
        identityId: session.peerIdentityId(address),
        messaging: session,
      ),
    );
  }

  void _saveDraft() {
    final id = _draftId;
    if (id == null) {
      return;
    }
    if (composer.text.isEmpty) {
      widget.drafts.remove(id);
    } else {
      widget.drafts[id] = composer.value;
    }
  }

  void _saveScroll() {
    final id = _draftId;
    if (id != null && messageScroll.hasClients) {
      widget.drafts.scrollOffsets[id] = messageScroll.offset;
    }
  }

  /// Opening a conversation brings the first messages up in a short
  /// staggered rise; the window closes once the last delayed item lands.
  void _startOpenChoreo() {
    _openChoreoTimer?.cancel();
    _openRevealed.clear();
    _openChoreo = true;
    _openChoreoTimer = Timer(const Duration(milliseconds: 210), () {
      if (mounted) _openChoreo = false;
    });
  }

  @override
  void didUpdateWidget(covariant _ConversationPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.conversation?.id != widget.conversation?.id) {
      // Every edit is already saved under its own conversation ID.
      composer.removeListener(_saveDraft);
      composer.value = widget.drafts[_draftId] ?? TextEditingValue.empty;
      composer.addListener(_saveDraft);
      _mentionQuery = null;
      expressionsOpen = false;
      searching = false;
      query = '';
      _selectedMessageIds.clear();
      _enteringMessages.clear();
      ++_scrollEpoch;
      _observeMessages(initial: true);
      if (!widget.preview) _startOpenChoreo();
      final generation = _scrollEpoch;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            generation != _scrollEpoch ||
            messageScroll.positions.length != 1) {
          return;
        }
        final position = messageScroll.position;
        if (!position.hasContentDimensions) return;
        final saved = widget.drafts.scrollOffsets[_draftId] ?? 0;
        position.jumpTo(
          saved
              .clamp(position.minScrollExtent, position.maxScrollExtent)
              .toDouble(),
        );
      });
    } else {
      _observeMessages();
    }
  }

  @override
  void dispose() {
    ++_scrollEpoch;
    _highlightTimer?.cancel();
    _openChoreoTimer?.cancel();
    widget.messaging?.releaseConversationWatcher(this);
    WidgetsBinding.instance.removeObserver(this);
    messageScroll.removeListener(_scheduleRead);
    composer.removeListener(_saveDraft);
    composer.removeListener(_trackMention);
    composer.dispose();
    composerFocus.removeListener(_keyboardChanged);
    composerFocus.dispose();
    messageScroll.dispose();
    super.dispose();
  }

  Future<void> _jumpToReply(String clientId) async {
    final conversationId = widget.conversation?.id;
    final all = conversationId == null
        ? const <LoomVisibleMessage>[]
        : widget.messaging?.visibleMessagesFor(conversationId) ??
              const <LoomVisibleMessage>[];
    final index = all.indexWhere((m) => m.record.clientId == clientId);
    if (index < 0 || !messageScroll.hasClients) {
      _showComingSoon(
        context,
        tr(
          context,
          'Original message is not loaded',
          'پیام اصلی بارگذاری نشده است',
        ),
      );
      return;
    }
    // Prefer the actual rendered position. Approximate only to bring a lazy
    // item into the viewport; then use ensureVisible on its real geometry.
    if (_messageKeys[clientId]?.currentContext == null) {
      await messageScroll.animateTo(
        (messageScroll.position.maxScrollExtent * index / all.length).clamp(
          0.0,
          messageScroll.position.maxScrollExtent,
        ),
        duration: LoomMotion.base,
        curve: LoomMotion.standard,
      );
      await WidgetsBinding.instance.endOfFrame;
    }
    if (!mounted || widget.conversation?.id != conversationId) return;
    final target = _messageKeys[clientId]?.currentContext;
    if (target == null || !target.mounted) return;
    await Scrollable.ensureVisible(
      target,
      alignment: .5,
      duration: LoomMotion.fast,
    );
    if (!mounted || widget.conversation?.id != conversationId) return;
    setState(() => _highlighted = clientId);
    _highlightTimer?.cancel();
    _highlightTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _highlighted = null);
    });
  }

  Future<void> _send() async {
    final messaging = widget.messaging;
    final conversation = widget.conversation;
    final submitted = composer.value;
    final reply = widget.drafts.replies[conversation?.id];
    final editing = widget.drafts.editing[conversation?.id];
    if (messaging == null ||
        conversation == null ||
        submitted.text.trim().isEmpty ||
        sending) {
      return;
    }
    setState(() => sending = true);
    try {
      var queued = false;
      if (editing != null) {
        queued = await messaging.editMessage(
          conversation.id,
          editing,
          submitted.text,
        );
        if (queued && widget.drafts.editing[conversation.id] == editing) {
          _finishEdit(conversation.id, submitted: submitted.text);
        }
      } else {
        queued = await messaging.sendText(
          conversation.id,
          submitted.text,
          replyToMessageId: reply?.record.id.startsWith('local:') == false
              ? reply!.record.id
              : null,
          reply: reply,
        );
        if (queued && widget.drafts.replies[conversation.id] == reply) {
          widget.drafts.replies.remove(conversation.id);
        }
        // A slow key lookup must never erase text typed since Send, or a draft
        // belonging to a different conversation opened while queueing.
        if (queued && widget.drafts[conversation.id]?.text == submitted.text) {
          widget.drafts.remove(conversation.id);
        }
      }
      if (!mounted) {
        return;
      }
      if (queued && widget.conversation?.id == conversation.id) {
        if (editing == null && composer.text == submitted.text) {
          composer.clear();
        }
        if (editing == null && messageScroll.hasClients) {
          final reduceMotion = LoomAccessibility.fromContext(
            context,
          ).reduceMotion;
          if (reduceMotion) {
            messageScroll.jumpTo(0);
          } else {
            unawaited(
              messageScroll.animateTo(
                0,
                duration: LoomMotion.component,
                curve: LoomMotion.standard,
              ),
            );
          }
        }
        composerFocus.requestFocus();
      } else if (!queued) {
        _showComingSoon(
          context,
          tr(
            context,
            'Could not queue the message. Your draft is kept. Check the details above.',
            'پیام در صف قرار نگرفت. پیش‌نویس حفظ شد؛ جزئیات خطا را در بالای گفتگو بررسی کنید.',
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => sending = false);
      }
    }
  }

  /// Throttled upstream; the controller coalesces to at most one ephemeral
  /// frame every few seconds.
  String _previousComposerText = '';
  void _notifyTyping() {
    final text = composer.text;
    if (text == _previousComposerText) return;
    _previousComposerText = text;
    if (!composerFocus.hasFocus ||
        widget.drafts.editing[widget.conversation?.id] != null) {
      return;
    }
    final messaging = widget.messaging;
    final conversation = widget.conversation;
    if (messaging == null ||
        conversation == null ||
        widget.preview ||
        composer.value.text.trim().isEmpty) {
      return;
    }
    unawaited(messaging.notifyTyping(conversation.id));
  }

  Future<void> _insertKeyboardMedia(KeyboardInsertedContent content) async {
    final target = widget.conversation;
    final session = widget.messaging;
    if (target == null ||
        session == null ||
        _uploading ||
        LoomAppLock.instance.locked) {
      return;
    }
    var data = content.data;
    if (data == null &&
        Platform.isAndroid &&
        content.uri.startsWith('content://')) {
      try {
        data = await const MethodChannel(
          'loom/keyboard_media',
        ).invokeMethod<Uint8List>('readKeyboardImage', {'uri': content.uri});
      } catch (_) {}
      if (!mounted ||
          widget.conversation?.id != target.id ||
          LoomAppLock.instance.locked) {
        return;
      }
    }
    if (data == null ||
        data.isEmpty ||
        data.length > 32 * 1024 * 1024 ||
        !const [
          'image/gif',
          'image/png',
          'image/jpeg',
          'image/webp',
        ].contains(content.mimeType)) {
      _showComingSoon(
        context,
        tr(
          context,
          'Keyboard image unavailable. Use Attach → GIF or Gallery.',
          'تصویر کیبورد در دسترس نیست؛ از پیوست، GIF یا گالری استفاده کنید.',
        ),
      );
      return;
    }
    File? file;
    bool staged = false;
    try {
      final temp = await getTemporaryDirectory();
      final root = await Directory(
        '${temp.path}/loom_media_keyboard',
      ).create(recursive: true);
      final folder = await root.createTemp('insert_');
      final ext = content.mimeType == 'image/gif'
          ? 'gif'
          : content.mimeType == 'image/webp'
          ? 'webp'
          : content.mimeType == 'image/png'
          ? 'png'
          : 'jpg';
      file = File('${folder.path}/keyboard.$ext');
      await file.writeAsBytes(data, flush: true);
      await LoomMediaPreparation.dimensions(file, 'image');
      final sticker = await LoomMediaPreparation.keyboardSticker(
        file,
        content.mimeType,
      );
      if (!mounted ||
          widget.conversation?.id != target.id ||
          LoomAppLock.instance.locked) {
        return;
      }
      session.stagePickedMedia(
        target.id,
        file,
        false,
        kind: 'image',
        sticker: sticker,
        owned: true,
      );
      staged = true;
      await _previewPendingMedia();
    } catch (_) {
      if (mounted) {
        _showComingSoon(
          context,
          tr(
            context,
            'Image could not be inserted.',
            'تصویر قابل افزودن نیست.',
          ),
        );
      }
    } finally {
      if (!staged && file != null) {
        try {
          await file.parent.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  Future<void> _sendAttachment(String choice, {String? selectedGif}) async {
    final messaging = widget.messaging;
    final conversation = widget.conversation;
    if (messaging == null || conversation == null || sending || _uploading) {
      return;
    }
    try {
      if (choice == 'location' || choice == 'live') {
        final selection = await _chooseLocation(
          context,
          messaging.currentPosition,
          live: choice == 'live',
        );
        if (!mounted ||
            selection == null ||
            widget.conversation?.id != conversation.id ||
            LoomAppLock.instance.locked) {
          return;
        }
        final ok = selection.duration > Duration.zero
            ? await messaging.startLiveLocation(
                conversation.id,
                selection.duration,
                initialPosition: selection.position,
              )
            : await messaging.sendLocation(
                conversation.id,
                selection.point.latitude,
                selection.point.longitude,
              );
        if (!ok && mounted) {
          _showComingSoon(
            context,
            tr(
              context,
              'Location was not sent. Please retry.',
              'موقعیت ارسال نشد؛ دوباره تلاش کنید.',
            ),
          );
        }
        return;
      }
      if (choice == 'file') {
        final receipt = messaging.onboarding.receipt;
        final node = messaging.onboarding.nodes.selectedEndpoint;
        final selected = await pickLoomDocument(
          context,
          messaging.mediaUploadLimit,
        );
        if (selected == null) return;
        if (receipt == null ||
            messaging.onboarding.receipt?.accountId != receipt.accountId ||
            messaging.onboarding.receipt?.deviceId != receipt.deviceId ||
            messaging.onboarding.nodes.selectedEndpoint != node) {
          if (selected.owned) {
            await selected.file.delete();
          }
          return;
        }
        messaging.stagePickedMedia(
          conversation.id,
          selected.file,
          false,
          kind: 'file',
          owned: selected.owned,
        );
        if (mounted &&
            widget.conversation?.id == conversation.id &&
            !LoomAppLock.instance.locked) {
          await _previewPendingMedia();
        }
        return;
      }
      if (choice == 'gif') {
        final identity = messaging.onboarding.committedIdentity?.identityId;
        if (identity == null) return;
        final file = await _chooseGif(
          context,
          _SavedGifs(identity),
          selection: selectedGif,
        );
        if (file == null) return;
        final imported = selectedGif == null || selectedGif == 'import';
        if (identity != messaging.onboarding.committedIdentity?.identityId ||
            (mounted && widget.conversation?.id != conversation.id)) {
          await file.delete();
          return;
        }
        if (!imported && mounted && !LoomAppLock.instance.locked) {
          // A saved animation has already been reviewed. Leave the text draft intact.
          final reply = widget.drafts.replies[conversation.id];
          setState(() => sending = true);
          try {
            _revealOutgoing();
            final sent = await messaging.sendMedia(
              conversation.id,
              file,
              file.path.endsWith('.mp4') ? 'video' : 'image',
              reply: reply,
            );
            if (sent && widget.drafts.replies[conversation.id] == reply) {
              widget.drafts.replies.remove(conversation.id);
            }
            if (!sent && mounted && !LoomAppLock.instance.locked) {
              _showComingSoon(
                context,
                tr(
                  context,
                  'GIF was not sent. Tap it to retry.',
                  'گیف ارسال نشد. برای تلاش دوباره روی گیف بزن.',
                ),
              );
              setState(() => expressionsOpen = true);
            }
          } finally {
            if (mounted) setState(() => sending = false);
            if (await file.exists()) await file.delete();
          }
          return;
        }
        if (!imported) {
          await file.delete();
          return;
        }
        messaging.stagePickedMedia(
          conversation.id,
          file,
          false,
          kind: 'image',
          owned: true,
        );
        if (mounted && !LoomAppLock.instance.locked) {
          await _previewPendingMedia();
        }
        return;
      }
      if (choice == 'music') {
        final selected = Platform.isAndroid
            ? await Navigator.push<XFile>(
                context,
                MaterialPageRoute(builder: (_) => const _MusicLibrary()),
              )
            : await openFile(
                acceptedTypeGroups: const [
                  XTypeGroup(
                    label: 'Audio',
                    extensions: [
                      'mp3',
                      'm4a',
                      'aac',
                      'ogg',
                      'opus',
                      'flac',
                      'wav',
                      'aiff',
                      'wma',
                    ],
                    mimeTypes: ['audio/*'],
                  ),
                ],
              );
        if (selected == null ||
            !mounted ||
            LoomAppLock.instance.locked ||
            widget.conversation?.id != conversation.id) {
          return;
        }
        messaging.stagePickedMedia(
          conversation.id,
          File(selected.path),
          false,
          kind: 'audio',
          music: true,
        );
        await _previewPendingMedia();
        return;
      }
      final video =
          choice == 'video' ||
          choice == 'camera_video' ||
          choice == 'video_note';
      if (choice.startsWith('camera') || choice == 'video_note') {
        final capture = await Navigator.push<LoomCameraCapture>(
          context,
          MaterialPageRoute(
            builder: (_) => LoomCameraScreen(
              video: video,
              videoNote: choice == 'video_note',
            ),
          ),
        );
        if (capture == null) return;
        if (!mounted ||
            LoomAppLock.instance.locked ||
            widget.conversation?.id != conversation.id) {
          try {
            await capture.file.delete();
          } catch (_) {}
          return;
        }
        messaging.stagePickedMedia(
          conversation.id,
          capture.file,
          capture.kind != 'image',
          kind: capture.kind,
          owned: true,
        );
        await _previewPendingMedia();
        return;
      }
      const source = ImageSource.gallery;
      final picker = ImagePicker();
      final picked = video
          ? await picker.pickVideo(
              source: source,
              maxDuration: const Duration(minutes: 1),
            )
          : await picker.pickImage(
              source: source,
              maxWidth: 2560,
              maxHeight: 2560,
              imageQuality: 88,
            );
      if (picked == null) {
        return;
      }
      // The OS picker can pause Android and App Lock removes this route. Keep
      // only the selected file reference, never history or a quote, across that
      // return; the new route offers an explicit preview after unlocking.
      messaging.stagePickedMedia(
        conversation.id,
        File(picked.path),
        video,
        kind: choice == 'video_note' ? 'video_note' : null,
        owned: source == ImageSource.camera,
      );
      if (mounted &&
          widget.conversation?.id == conversation.id &&
          !LoomAppLock.instance.locked) {
        await _previewPendingMedia();
      }
    } catch (_) {
      if (mounted && choice == 'file') {
        _showComingSoon(
          context,
          tr(
            context,
            'Could not open file. Check access and file size.',
            'فایل باز نشد. دسترسی و حجم فایل را بررسی کنید.',
          ),
        );
        return;
      }
      if (mounted && choice == 'gif') {
        setState(() {
          expressionsOpen = true;
          gifTab = true;
        });
        _showComingSoon(
          context,
          tr(
            context,
            'Select a GIF file and try again.',
            'یک فایل GIF انتخاب کن و دوباره امتحان کن.',
          ),
        );
        return;
      }
      if (mounted) {
        _showComingSoon(
          context,
          tr(
            context,
            'Could not access the camera, media or location. Check system permissions and retry.',
            'دسترسی به دوربین، مدیا یا موقعیت ممکن نشد؛ مجوزهای سیستم را بررسی کنید.',
          ),
        );
      }
    }
  }

  Future<void> _previewPendingMedia() async {
    final messaging = widget.messaging;
    final conversation = widget.conversation;
    final pending = messaging?.pendingMedia;
    if (messaging == null ||
        conversation == null ||
        pending == null ||
        pending.conversationId != conversation.id ||
        sending ||
        _uploading ||
        _mediaPreviewOpen ||
        LoomAppLock.instance.locked) {
      return;
    }
    _mediaPreviewOpen = true;
    if (pending.kind == 'file') {
      final submitted = composer.value;
      final authorized = messaging.captureSendAuthorization();
      try {
        final confirmed = await showLoomConfirmDialog(
          context: context,
          title: tr(context, 'Send file', 'ارسال فایل'),
          message: pending.file.uri.pathSegments.last,
          confirmLabel: tr(context, 'Send', 'ارسال'),
        );
        if (!mounted ||
            !authorized() ||
            messaging.pendingMedia != pending ||
            widget.conversation?.id != conversation.id) {
          return;
        }
        if (confirmed != true) {
          messaging.discardPendingMedia();
          return;
        }
        setState(() => sending = true);
        final ok = await messaging.sendMedia(
          conversation.id,
          pending.file,
          'file',
          caption: submitted.text,
          reply: widget.drafts.replies[conversation.id],
        );
        if (ok && messaging.pendingMedia == pending) {
          messaging.discardPendingMedia();
        }
        if (!mounted ||
            !authorized() ||
            widget.conversation?.id != conversation.id) {
          return;
        }
        if (ok && composer.text == submitted.text) composer.clear();
        if (!ok) {
          _showComingSoon(
            context,
            tr(
              context,
              'File was not sent. Tap the attachment to retry.',
              'فایل ارسال نشد. برای تلاش دوباره روی پیوست بزنید.',
            ),
          );
        }
      } finally {
        _mediaPreviewOpen = false;
        if (mounted) setState(() => sending = false);
      }
      return;
    }
    var file = pending.file;
    final video = pending.video;
    final voice = pending.kind == 'audio';
    LoomPreparedMedia? prepared;
    final drafts = widget.drafts;
    final authorized = messaging.captureSendAuthorization();
    VoidCallback? finishPreview;
    var claimed = false;
    var delivered = false;
    final reply = drafts.replies[conversation.id];
    try {
      final sourceLength = await file.length();
      if (sourceLength <= 0 || sourceLength > 256 * 1024 * 1024) {
        throw const FormatException('Media source exceeds processing limit');
      }
      if (!mounted ||
          messaging.pendingMedia != pending ||
          LoomAppLock.instance.locked ||
          widget.conversation?.id != conversation.id) {
        return;
      }
      if (!mounted) {
        return;
      }
      final caption = TextEditingController(
        text: pending.sticker ? '' : composer.text,
      );
      String? confirmed;
      try {
        if (pending.sticker || pending.music) {
          confirmed = 'send';
        } else if (voice) {
          confirmed = await showModalBottomSheet<String>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            builder: (context) => _MediaPreviewGuard(
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    0,
                    20,
                    16 + MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(
                          context,
                          pending.music ? 'Send music' : 'Send audio',
                          pending.music ? 'ارسال موسیقی' : 'ارسال صدا',
                        ),
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      if (pending.music)
                        LoomMusicPreview(file: file)
                      else
                        LoomAudioTile(
                          file: file,
                          title: file.uri.pathSegments.last,
                          waveform: pending.waveform,
                          music: pending.music,
                        ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _CaptionComposer(
                              controller: caption,
                              dark: false,
                            ),
                          ),
                          const SizedBox(width: 12),
                          IconButton.filled(
                            tooltip: tr(context, 'Send', 'ارسال'),
                            icon: const Icon(LoomIcons.send_rounded),
                            onPressed: () => Navigator.pop(context, 'send'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        } else {
          confirmed = await Navigator.push<String>(
            context,
            MaterialPageRoute(
              builder: (context) => _MediaPreviewGuard(
                child: Scaffold(
                  backgroundColor: const Color(0xff0e1014),
                  appBar: LoomGlassAppBar(
                    backgroundColor: const Color(0xff0e1014),
                    foregroundColor: Colors.white,
                    actions: [
                      if (pending.owned &&
                          !voice &&
                          !pending.sticker &&
                          !pending.file.path.contains('loom_media_keyboard'))
                        TextButton(
                          onPressed: () => Navigator.pop(context, 'retake'),
                          child: Text(tr(context, 'Retake', 'ثبت دوباره')),
                        ),
                    ],
                    title: Text(
                      tr(
                        context,
                        voice ? 'Send audio' : 'Media preview',
                        voice ? 'ارسال صدا' : 'پیش‌نمایش مدیا',
                      ),
                    ),
                  ),
                  body: SafeArea(
                    child: Column(
                      children: [
                        Expanded(
                          child: Center(
                            child: voice
                                ? LoomAudioTile(
                                    file: file,
                                    title: pending.music
                                        ? file.uri.pathSegments.last
                                        : tr(
                                            context,
                                            'Voice message',
                                            'پیام صوتی',
                                          ),
                                    waveform: pending.waveform,
                                  )
                                : !video
                                ? InteractiveViewer(
                                    child: Image.file(
                                      file,
                                      cacheWidth: 1080,
                                      fit: BoxFit.contain,
                                      errorBuilder: (_, _, _) => const Icon(
                                        LoomIcons.broken_image_outlined,
                                      ),
                                    ),
                                  )
                                : _LocalVideoPreview(file: file, round: false),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(12),
                          child: Row(
                            children: [
                              Expanded(
                                child: LoomComposerKeyboard(
                                  controller: caption,
                                  onSend: () => Navigator.pop(context, 'send'),
                                  child: _CaptionComposer(
                                    controller: caption,
                                    dark: true,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              IconButton.filled(
                                tooltip: tr(context, 'Send', 'ارسال'),
                                icon: const Icon(LoomIcons.send_rounded),
                                onPressed: () => Navigator.pop(context, 'send'),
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
        }
        if (confirmed == 'retake' &&
            mounted &&
            widget.conversation?.id == conversation.id &&
            !LoomAppLock.instance.locked) {
          composer.text = caption.text;
          messaging.discardPendingMedia();
          setState(() => _uploading = false);
          _mediaPreviewOpen = false;
          await _sendAttachment(
            pending.kind == 'video_note'
                ? 'video_note'
                : video
                ? 'camera_video'
                : 'camera',
          );
          return;
        }
        if (confirmed != 'send' ||
            messaging.pendingMedia != pending ||
            !mounted ||
            widget.conversation?.id != conversation.id ||
            LoomAppLock.instance.locked) {
          return;
        }
        if (!authorized()) return;
        // Transfer ownership before yielding so another picker cannot delete it.
        messaging.pendingMedia = null;
        claimed = true;
        finishPreview = messaging.showPreparingMedia(
          conversation.id,
          file,
          pending.kind,
          caption.text,
        );
        final submitted = composer.value;
        setState(() {
          _uploading = true;
        });
        _revealOutgoing();
        // Give the progress surface a frame before preparation/encryption.
        await WidgetsBinding.instance.endOfFrame;
        prepared = await LoomMediaPreparation.prepare(
          file,
          pending.kind,
          sticker: pending.sticker,
        );
        file = prepared.file;
        if (!authorized()) return;
        if (await file.length() > messaging.mediaUploadLimit) {
          if (mounted) {
            _showComingSoon(
              context,
              tr(
                context,
                'Server file limit: ${(messaging.mediaUploadLimit / 1048576).toStringAsFixed(1)} MiB. Your draft is kept.',
                'سقف فایل سرور: ${(messaging.mediaUploadLimit / 1048576).toStringAsFixed(1)} مگابایت؛ پیش‌نویس حفظ شد.',
              ),
            );
          }
          return;
        }
        if (!authorized()) return;
        final ok = await messaging.sendMedia(
          conversation.id,
          file,
          pending.kind,
          caption: caption.text,
          previewInChat: false,
          music: pending.music,
          sticker: pending.sticker,
          waveform: pending.waveform,
          reply: reply,
        );
        delivered = ok;
        if (!authorized()) return;
        if (ok &&
            pending.kind == 'image' &&
            pending.file.path.toLowerCase().endsWith('.gif')) {
          final identity = messaging.onboarding.committedIdentity?.identityId;
          if (identity != null && !LoomAppLock.instance.locked) {
            try {
              if (await pending.file.length() <= _SavedGifs.limit) {
                await _SavedGifs(
                  identity,
                ).save(await pending.file.readAsBytes());
              }
            } catch (_) {}
          }
        }
        if (ok && drafts.replies[conversation.id] == reply) {
          drafts.replies.remove(conversation.id);
        }
        if (ok &&
            !pending.sticker &&
            mounted &&
            widget.conversation?.id == conversation.id &&
            composer.text == submitted.text) {
          composer.clear();
        }
        if (!ok && mounted) {
          _showComingSoon(
            context,
            tr(
              context,
              'Media was not sent; your draft is kept.',
              'مدیا ارسال نشد؛ پیش‌نویس حفظ شد.',
            ),
          );
        }
      } finally {
        caption.dispose();
        if (mounted) {
          setState(() => _uploading = false);
        }
      }
    } catch (_) {
      if (mounted) {
        _showComingSoon(
          context,
          tr(
            context,
            'Could not prepare or send this media. Your draft is kept; try again.',
            'آماده‌سازی یا ارسال مدیا ممکن نشد؛ پیش‌نویس حفظ شد، دوباره تلاش کنید.',
          ),
        );
      }
    } finally {
      _mediaPreviewOpen = false;
      if (voice && LoomPlaybackController.voice.isSource(file)) {
        await LoomPlaybackController.voice.close();
      }
      finishPreview?.call();
      if (claimed) {
        if (!delivered && authorized() && messaging.pendingMedia == null) {
          messaging.pendingMedia = pending;
        } else if (pending.owned &&
            messaging.pendingMedia?.file.path != pending.file.path) {
          unawaited(
            pending.file.delete().catchError((Object _) => pending.file),
          );
        }
      }
      await prepared?.dispose();
      if (mounted) {
        setState(() => _uploading = false);
      }
    }
  }

  Rect? _attachmentOrigin;

  Future<void> _attach() async {
    if (_uploading) return;
    final draftId = _draftId;
    final address = widget.messaging?.onboarding.receipt?.address;
    if (draftId == null) return;
    final target = widget.conversation;
    final session = widget.messaging;
    final submitted = composer.value;
    final drafts = widget.drafts;
    final sessionActive = session?.captureSendAuthorization();
    final gallery = drafts.galleries.putIfAbsent(
      draftId,
      () => _GalleryDraft(composer.text),
    );
    if (!gallery.replyCaptured) {
      gallery.reply = widget.drafts.replies[draftId];
      gallery.replyCaptured = true;
    }
    bool authorized() =>
        !gallery.disposed &&
        !LoomAppLock.instance.locked &&
        (sessionActive?.call() ?? true);
    final choice = await showLoomSurface<String>(
      context: context,
      origin: _attachmentOrigin,
      identity: ('attachment-gallery', draftId),
      builder: (_) => _AttachmentGallery(
        draft: gallery,
        recipient: widget.conversation?.title ?? '',
        authorized: authorized,
        canShareAddress: address != null,
        send: (item, caption) async {
          if (target == null || session == null || !authorized()) return false;
          final source = await item.resolve();
          if (source == null || !authorized()) return false;
          LoomPreparedMedia? prepared;
          try {
            final kind = gallery.documents.contains(item.id)
                ? 'file'
                : item.kind;
            prepared = await LoomMediaPreparation.prepare(source, kind);
            if (!authorized() ||
                await prepared.file.length() > session.mediaUploadLimit ||
                !authorized()) {
              return false;
            }
            final ok = await session.sendMedia(
              target.id,
              prepared.file,
              kind,
              caption: caption,
              previewInChat: false,
              reply: gallery.reply,
            );
            if (ok && drafts.replies[target.id] == gallery.reply) {
              drafts.replies.remove(target.id);
            }
            return ok;
          } finally {
            await prepared?.dispose();
          }
        },
      ),
    );
    if (choice == 'queued') {
      if (mounted && draftId == _draftId) _revealOutgoing();
      unawaited(
        gallery.upload?.whenComplete(() {
          if (mounted && draftId == _draftId) setState(() {});
        }),
      );
      if (mounted && draftId == _draftId) {
        if (composer.text == submitted.text) composer.clear();
        setState(() {});
      }
      return;
    }
    if (choice == 'sent') {
      if (mounted && draftId == _draftId && composer.text == submitted.text) {
        composer.clear();
      }
      drafts.galleries.remove(draftId);
      gallery.dispose();
      if (mounted) setState(() {});
      return;
    }
    if (!mounted || draftId != _draftId || choice == null) {
      return;
    }
    if (const [
      'photo',
      'video',
      'camera',
      'camera_video',
      'voice',
      'music',
      'file',
      'gif',
      'video_note',
      'location',
      'live',
    ].contains(choice)) {
      await _sendAttachment(choice);
      return;
    }
    String? value;
    try {
      if (choice == 'dictate') {
        value = await _showTinyAsr(context);
        if (!authorized() || value == null) return;
      } else {
        value = choice == 'contact'
            ? address
            : (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      }
    } catch (_) {
      if (mounted) {
        _showComingSoon(
          context,
          tr(
            context,
            'Could not read the clipboard.',
            'خواندن کلیپ‌بورد ممکن نشد.',
          ),
        );
      }
      return;
    }
    if (!mounted || draftId != _draftId) {
      return;
    }
    if (value == null || value.trim().isEmpty) {
      _showComingSoon(
        context,
        tr(context, 'Your clipboard has no text.', 'کلیپ‌بورد متنی ندارد.'),
      );
      return;
    }
    final selection = composer.selection;
    final start = selection.isValid ? selection.start : composer.text.length;
    final end = selection.isValid ? selection.end : composer.text.length;
    final next = composer.text.replaceRange(start, end, value);
    if (next.length > 32000) {
      _showComingSoon(
        context,
        tr(
          context,
          'This text is too long for one message.',
          'این متن برای یک پیام بیش از حد طولانی است.',
        ),
      );
      return;
    }
    composer.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + value.length),
    );
    composerFocus.requestFocus();
  }

  Future<void> _call(models.LoomCallKind kind) async {
    if (calling) {
      return;
    }
    final conversation = widget.conversation;
    if (conversation?.kind == models.LoomConversationKind.group) {
      // The group branch never set `calling`, so a rapid double-tap pushed
      // two call routes; mark busy for the duration of the push.
      setState(() => calling = true);
      try {
        await showLoomGroupCall(context, conversation!.id);
      } finally {
        if (mounted) {
          setState(() => calling = false);
        }
      }
      return;
    }
    if (conversation == null ||
        conversation.id != widget.conversation?.id ||
        calling) {
      return;
    }
    setState(() => calling = true);
    try {
      await startConversationCallFromUi(context, conversation, kind);
    } finally {
      if (mounted) {
        setState(() => calling = false);
      }
    }
  }

  void _finishEdit(String id, {String? submitted}) {
    final previous =
        widget.drafts.beforeEdit.remove(id) ?? TextEditingValue.empty;
    widget.drafts.editing.remove(id);
    // Keep newer input if the user typed while the edit was being queued.
    if (submitted != null && widget.drafts[id]?.text != submitted) return;
    if (previous.text.isEmpty) {
      widget.drafts.remove(id);
    } else {
      widget.drafts[id] = previous;
    }
    if (mounted && _draftId == id) composer.value = previous;
  }

  void _reply(LoomVisibleMessage message) {
    final id = widget.conversation?.id;
    if (id == null || !message.readable) {
      return;
    }
    setState(() {
      if (widget.drafts.editing.containsKey(id)) _finishEdit(id);
      widget.drafts.replies[id] = message;
    });
    composerFocus.requestFocus();
  }

  void _quoteRange(LoomVisibleMessage message, String text) {
    if (!message.readable ||
        text.trim().isEmpty ||
        LoomAppLock.instance.locked) {
      return;
    }
    _clearMessageSelection();
    _reply(message);
    final prefix = text.split('\n').map((line) => '> $line').join('\n');
    final body = '$prefix\n${composer.text}';
    composer.value = TextEditingValue(
      text: body,
      selection: TextSelection.collapsed(offset: body.length),
    );
  }

  void _toggleMessageSelection(LoomVisibleMessage message) {
    if (!message.readable) return;
    HapticFeedback.selectionClick();
    setState(() {
      final id = message.record.clientId;
      if (!_selectedMessageIds.add(id)) _selectedMessageIds.remove(id);
    });
  }

  void _clearMessageSelection() {
    if (_selectedMessageIds.isEmpty) return;
    setState(_selectedMessageIds.clear);
  }

  LoomVisibleMessage? get _selectedGif {
    if (_selectedMessageIds.length != 1) return null;
    final item = _messagesByClientId[_selectedMessageIds.single];
    return item != null && _isGifMessage(item) ? item : null;
  }

  Future<void> _saveGifMessage(LoomVisibleMessage message) async {
    final session = widget.messaging;
    final identity = session?.onboarding.committedIdentity?.identityId;
    if (identity == null ||
        !_isGifMessage(message) ||
        LoomAppLock.instance.locked) {
      return;
    }
    final media = message.content.attachment!;
    final sender = message.record.senderAddress;
    Uint8List? bytes;
    try {
      if ((media['bytes'] as int) > _SavedGifs.limit) {
        throw const FormatException();
      }
      bytes = await LoomEncryptedMedia.download(
        media,
        sender.substring(sender.lastIndexOf(':') + 1),
        cancelled: () => !mounted || LoomAppLock.instance.locked,
      );
      if (!mounted ||
          LoomAppLock.instance.locked ||
          session?.onboarding.committedIdentity?.identityId != identity) {
        return;
      }
      await _SavedGifs(identity).save(bytes);
      if (mounted && !LoomAppLock.instance.locked) {
        _clearMessageSelection();
        _showComingSoon(context, tr(context, 'GIF saved', 'گیف ذخیره شد'));
      }
    } catch (_) {
      if (mounted && !LoomAppLock.instance.locked) {
        _showComingSoon(
          context,
          tr(
            context,
            'Could not save GIF. Limit 8 MiB.',
            'ذخیره نشد. سقف حجم گیف ۸ مگابایت است.',
          ),
        );
      }
    } finally {
      bytes?.fillRange(0, bytes.length, 0);
    }
  }

  Future<void> _copySelectedMessages() async {
    final selected = _messagesByClientId.values
        .where(
          (message) =>
              _selectedMessageIds.contains(message.record.clientId) &&
              message.readable,
        )
        .toList(growable: false);
    if (selected.isEmpty) return;
    final copied = selected
        .map((message) {
          final text = message.content.text.trim();
          if (text.isNotEmpty) return text;
          final name = message.content.attachment?['name'];
          return name is String && name.trim().isNotEmpty
              ? name
              : _messageActionPreview(context, message);
        })
        .join('\n');
    await Clipboard.setData(ClipboardData(text: copied));
    if (mounted) {
      _showComingSoon(
        context,
        tr(
          context,
          '${selected.length} messages copied',
          '${selected.length} پیام کپی شد',
        ),
      );
      _clearMessageSelection();
    }
  }

  Future<void> _forwardSelectedMessages() async {
    final messaging = widget.messaging;
    if (messaging == null) return;
    final selected = _messagesByClientId.values
        .where(
          (message) =>
              _selectedMessageIds.contains(message.record.clientId) &&
              message.readable,
        )
        .toList(growable: false);
    if (selected.isEmpty) return;
    await _forwardMessages(selected);
  }

  Future<void> _forwardMessages(List<LoomVisibleMessage> messages) async {
    final session = widget.messaging;
    if (session == null) return;
    final authorized = session.captureSendAuthorization();
    final source = _draftId;
    final targets = await _forwardMessagePicker(context, session);
    if (!mounted || targets == null || source != _draftId || !authorized()) {
      return;
    }
    _clearMessageSelection();
    var sent = 0;
    for (final target in targets) {
      for (final message in messages) {
        if (!authorized()) return;
        try {
          if (await session.forwardContent(target, message)) sent++;
        } catch (_) {
          // Continue with the remaining recipients and report partial delivery.
        }
      }
    }
    final total = targets.length * messages.length;
    if (mounted && authorized() && source == _draftId) {
      _showComingSoon(
        context,
        tr(
          context,
          'Forwarded $sent of $total',
          '$sent از $total پیام فوروارد شد',
        ),
      );
    }
  }

  /// Message details from real record fields only: creation time, and for
  /// the sender the stored delivery state. No hops are invented.
  void _showMessageInfo(LoomVisibleMessage message, {required bool mine}) {
    final record = message.record;
    final steps = <LoomRouteStep>[
      LoomRouteStep(
        label: tr(context, 'Created', 'ساخته شد'),
        icon: LoomIcons.edit_outlined,
        time: _shortTime(record.createdAt),
      ),
    ];
    if (mine) {
      final (label, icon, failed) = switch (record.deliveryState) {
        models.LoomDeliveryState.queued => (
          tr(context, 'Waiting to send', 'در انتظار ارسال'),
          LoomIcons.schedule_rounded,
          false,
        ),
        models.LoomDeliveryState.sending => (
          tr(context, 'Sending', 'در حال ارسال'),
          LoomIcons.send_rounded,
          false,
        ),
        models.LoomDeliveryState.sent => (
          tr(context, 'Sent', 'ارسال شد'),
          LoomIcons.send_rounded,
          false,
        ),
        models.LoomDeliveryState.delivered => (
          tr(context, 'Delivered', 'تحویل داده شد'),
          LoomIcons.done_all_rounded,
          false,
        ),
        models.LoomDeliveryState.read => (
          tr(context, 'Read', 'خوانده شد'),
          LoomIcons.done_all_rounded,
          false,
        ),
        models.LoomDeliveryState.failed => (
          tr(context, 'Not delivered', 'تحویل داده نشد'),
          LoomIcons.error_outline_rounded,
          true,
        ),
      };
      steps.add(LoomRouteStep(label: label, icon: icon, failed: failed));
    }
    unawaited(
      showLoomMessageInfoSheet(
        context,
        title: tr(context, 'Message info', 'اطلاعات پیام'),
        steps: steps,
      ),
    );
  }

  Future<void> _messageActions(LoomVisibleMessage message) async {
    final id = widget.conversation?.id;
    final messaging = widget.messaging;
    if (id == null || messaging == null) {
      return;
    }
    final ownAddress = messaging.onboarding.receipt?.address;
    final mine =
        ownAddress != null &&
        message.record.senderAddress.toLowerCase() == ownAddress.toLowerCase();
    final fold = messaging.messageFolds[id]?[message.record.clientId];
    final editableText =
        message.readable &&
        message.content.text.trim().isNotEmpty &&
        (fold == null || !fold.deletedForEveryone);
    final action = await _chooseMessageAction(
      context,
      message,
      origin: LoomOrigin.of(
        _messageKeys[message.record.clientId]?.currentContext,
      ),
      canDeleteForEveryone: mine && editableText,
      canEdit: mine && editableText,
    );
    if (!mounted || id != widget.conversation?.id) {
      return;
    }
    if (action == 'saveGif') {
      await _saveGifMessage(message);
    } else if (action == 'selectMessage') {
      _toggleMessageSelection(message);
    } else if (action != null && action.startsWith('react:')) {
      final emoji = action.substring('react:'.length);
      await messaging.reactToMessage(id, message, emoji);
    } else if (action == 'info') {
      _showMessageInfo(message, mine: mine);
    } else if (action == 'delete' && widget.messaging != null) {
      if (!await _confirmLocalDeletion(context) ||
          !mounted ||
          id != widget.conversation?.id) {
        return;
      }
      await widget.messaging!.deleteLocalMessage(id, message.record.clientId);
      if (!mounted) return;
      setState(() {
        if (widget.drafts.editing[id]?.record.clientId ==
            message.record.clientId) {
          _finishEdit(id);
        }
        if (widget.drafts.replies[id]?.record.clientId ==
            message.record.clientId) {
          widget.drafts.replies.remove(id);
        }
      });
    } else if (action == 'deleteEveryone') {
      if (!mounted || id != widget.conversation?.id) return;
      final confirmed = await showLoomActionSheet<bool>(
        context: context,
        title: tr(context, 'Delete for everyone?', 'حذف برای همه؟'),
        subtitle: tr(
          context,
          'The message is replaced with a deletion note for everyone in this chat. This cannot be undone.',
          'پیام برای همهٔ اعضای این گفتگو با یادداشت حذف جایگزین می‌شود. این کار بازگشت‌پذیر نیست.',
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
      );
      if (confirmed == true && mounted && id == widget.conversation?.id) {
        await widget.messaging!.deleteMessageForEveryone(id, message);
      }
    } else if (action == 'edit') {
      setState(() {
        widget.drafts.replies.remove(id);
        widget.drafts.beforeEdit.putIfAbsent(id, () => composer.value);
        widget.drafts.editing[id] = message;
      });
      composer.value = TextEditingValue(
        text: message.content.text,
        selection: TextSelection.collapsed(offset: message.content.text.length),
      );
      composerFocus.requestFocus();
    } else if (action == 'forward') {
      await _forwardMessages([message]);
    } else if (action == 'reply') {
      _reply(message);
    } else if (action == 'select') {
      if (message.readable) {
        setState(() {
          _selectedMessageIds
            ..clear()
            ..add(message.record.clientId);
        });
      }
    } else if (action == 'copy') {
      try {
        await Clipboard.setData(ClipboardData(text: message.text));
        if (mounted) {
          _showComingSoon(
            context,
            tr(context, 'Message copied', 'پیام کپی شد'),
          );
        }
      } catch (_) {
        if (mounted) {
          _showComingSoon(
            context,
            tr(context, 'Could not copy this message.', 'کپی پیام انجام نشد.'),
          );
        }
      }
    }
  }

  void _profile() {
    final conversation = widget.conversation;
    if (conversation == null) {
      return;
    }
    if (conversation.kind == models.LoomConversationKind.group) {
      unawaited(
        showLoomSurface<void>(
          context: context,
          origin: LoomOrigin.of(_profileOriginKey.currentContext),
          identity: ('group-profile', conversation.id),
          fullscreen: true,
          builder: (_) => LoomGroupsScreen(
            initialGroupId: conversation.id,
            managementOnly: true,
          ),
        ),
      );
      return;
    }
    final address = conversation.peerAddress;
    if (conversation.kind == models.LoomConversationKind.direct &&
        address != null) {
      unawaited(
        showLoomPeerProfile(
          context,
          address: address,
          displayName: _conversationTitle(context, conversation),
          identityId: widget.messaging?.peerIdentityId(address),
          conversationId: conversation.id,
          messaging: widget.messaging,
          mediaBuilder: (message) =>
              message.content.attachment?['kind'] == 'audio'
              ? _RichMessageContent(
                  message: message,
                  messaging: widget.messaging,
                )
              : _SharedMediaThumbnail(message: message),
          origin: LoomOrigin.of(_profileOriginKey.currentContext),
        ),
      );
    } else if (conversation.kind == models.LoomConversationKind.self) {
      Navigator.pushNamed(context, '/profile');
    } else {
      Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            appBar: LoomGlassAppBar(
              title: Text(tr(context, 'Conversation details', 'جزئیات گفتگو')),
            ),
            body: _DetailsPane(
              preview: false,
              messaging: widget.messaging,
              conversation: conversation,
            ),
          ),
        ),
      );
    }
  }

  LoomPeerPresence? get _peerPresence => widget.conversation == null
      ? null
      : widget.messaging?.presenceFor(widget.conversation!.id);

  bool get _peerOnline =>
      _peerPresence?.online == true &&
      _peerPresence!.isFresh &&
      widget.messaging?.status == LoomMessagingSessionStatus.ready;

  String _presenceLabel(BuildContext context) {
    if (widget.preview || _peerOnline) {
      return tr(context, 'online', 'آنلاین');
    }
    final conversation = widget.conversation;
    if (conversation?.kind == models.LoomConversationKind.self) {
      return tr(context, 'Your private space', 'فضای شخصی شما');
    }
    final seen = _peerPresence?.lastSeenAt?.toLocal();
    if (seen == null) {
      return tr(context, 'Last seen unavailable', 'آخرین بازدید در دسترس نیست');
    }
    final localizations = MaterialLocalizations.of(context);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(seen),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    final day = DateUtils.isSameDay(seen, DateTime.now())
        ? ''
        : '${localizations.formatShortDate(seen)} · ';
    return tr(context, 'last seen $day$time', 'آخرین بازدید $day$time');
  }

  Future<void> _deleteChat() async {
    final id = widget.conversation?.id;
    final messaging = widget.messaging;
    if (id == null ||
        messaging == null ||
        !await _confirmLocalDeletion(context, chat: true)) {
      return;
    }
    if (!mounted || id != widget.conversation?.id) return;
    await messaging.deleteLocalConversation(id);
    widget.drafts.remove(id);
    widget.drafts.replies.remove(id);
    widget.drafts.editing.remove(id);
    widget.drafts.beforeEdit.remove(id);
    widget.drafts.scrollOffsets.remove(id);
    widget.drafts.galleries.remove(id)?.dispose();
    if (mounted) widget.onBack?.call();
  }

  void _closeSearch() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      searching = false;
      query = '';
    });
  }

  void _menuAction(String action) {
    final conversation = widget.conversation;
    final messaging = widget.messaging;
    if (const [
          'archive',
          'pin',
          'mute',
          'read',
          'unread',
          'clear',
        ].contains(action) &&
        conversation != null &&
        messaging != null) {
      unawaited(_manageConversation(context, action, conversation, messaging));
      if (action == 'archive') widget.onBack?.call();
      return;
    }
    switch (action) {
      case 'delete':
        unawaited(_deleteChat());
        break;
      case 'video-call':
        unawaited(_call(models.LoomCallKind.video));
        break;
      case 'call':
        unawaited(_call(models.LoomCallKind.audio));
        break;
      case 'settings':
        if (conversation != null && messaging != null) {
          unawaited(
            showLoomSurface<void>(
              context: context,
              origin: LoomOrigin.of(_menuOriginKey.currentContext),
              identity: ('conversation-settings', conversation.id),
              fullscreen: true,
              builder: (_) => LoomConversationSettingsScreen(
                conversation: conversation,
                messaging: messaging,
                onDeleted: widget.onBack,
              ),
            ),
          );
        }
        break;
      case 'wallpaper':
        final target = widget.conversation;
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => LoomWallpaperEditor(
              chatId: target == null
                  ? null
                  : '${widget.messaging?.onboarding.committedIdentity?.identityId}:${target.id}',
            ),
          ),
        );
        break;
      case 'appearance':
        Navigator.pushNamed(context, '/settings/appearance');
        break;
      case 'guide':
        unawaited(_showDeliveryGuide(context));
        break;
      case 'search':
        setState(() {
          searching = true;
          query = '';
        });
        break;
      case 'details':
        if (conversation?.kind == models.LoomConversationKind.group) {
          _profile();
          break;
        }
        final toggle = widget.onToggleDetails;
        if (toggle != null) {
          toggle();
        } else {
          _profile();
        }
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    _scheduleRead();
    final conversation = widget.conversation;
    final messaging = widget.messaging;
    final preview = widget.preview;
    final name = preview
        ? LoomPreviewData.conversations.first.name
        : conversation == null
        ? tr(context, 'Conversation', 'گفتگو')
        : _conversationTitle(context, conversation);
    final canCall =
        preview ||
        conversation?.kind == models.LoomConversationKind.direct ||
        (conversation?.kind == models.LoomConversationKind.group &&
            LoomGroupCallScope.maybeOf(context) != null);
    final reply = widget.drafts.replies[conversation?.id];
    final replyAuthor = reply == null
        ? ''
        : reply.record.senderAddress.toLowerCase() ==
              messaging?.onboarding.receipt?.address.toLowerCase()
        ? tr(context, 'You', 'شما')
        : conversation?.title ?? tr(context, 'Reply', 'پاسخ');
    final canCompose =
        preview ||
        (conversation != null &&
            (conversation.kind != models.LoomConversationKind.group ||
                (messaging?.canSendToGroup(conversation.id) ?? false)));
    final needle = query.trim().toLowerCase();
    final allMessages = conversation == null || messaging == null
        ? const <LoomVisibleMessage>[]
        : messaging.visibleMessagesFor(conversation.id);
    final messages = needle.isEmpty
        ? allMessages
        : allMessages
              .where(
                (m) =>
                    needle.isEmpty ||
                    (m.readable && m.text.toLowerCase().contains(needle)),
              )
              .toList(growable: false);
    final gallery = widget.drafts.galleries[conversation?.id];
    final transfers =
        messaging?.transfersFor(conversation?.id ?? '').toList() ?? const [];
    final showGallery =
        gallery != null &&
        (gallery.batch.sending || gallery.batch.error != null);
    final showPending =
        !preview &&
        !searching &&
        !LoomAppLock.instance.locked &&
        (showGallery || transfers.isNotEmpty);
    final offset = showPending ? 1 : 0;
    _messageIndexes.clear();
    for (var index = 0; index < messages.length; index++) {
      _messageIndexes[messages[index].record.clientId] = index + offset;
    }
    final previewMessages = LoomPreviewData.messages
        .where((m) => needle.isEmpty || m.text.toLowerCase().contains(needle))
        .toList(growable: false);

    final topInset = MediaQuery.paddingOf(context).top;
    final headerInset =
        topInset + 24.0 + MediaQuery.textScalerOf(context).scale(40);
    final header = _ConversationHeader(
      searching: searching,
      onCloseSearch: _closeSearch,
      onQuery: (value) => setState(() => query = value),
      conversation: conversation,
      archived: conversation == null
          ? false
          : messaging?.isArchived(conversation.id) ?? false,
      name: name,
      saved: conversation?.kind == models.LoomConversationKind.self,
      status: conversation?.kind == models.LoomConversationKind.self
          ? null
          : conversation?.kind == models.LoomConversationKind.group
          ? tr(
              context,
              '${messaging?.groupsController?.groups.where((g) => g.id == conversation?.id).firstOrNull?.members.map((m) => m.accountId).toSet().length ?? 0} members',
              '${messaging?.groupsController?.groups.where((g) => g.id == conversation?.id).firstOrNull?.members.map((m) => m.accountId).toSet().length ?? 0} عضو',
            )
          : _presenceLabel(context),
      online: _peerOnline,
      avatar: conversation?.kind == models.LoomConversationKind.group
          ? LoomGroupAvatar(
              groupId: conversation!.id,
              label: name,
              size: 36,
              groups: messaging?.groupsController,
            )
          : LoomOwnAvatar(
              name: name,
              identityId: messaging?.peerIdentityId(conversation?.peerAddress),
              size: 36,
            ),
      onBack: widget.onBack == null
          ? null
          : () {
              FocusManager.instance.primaryFocus?.unfocus();
              widget.onBack!();
            },
      profileOriginKey: _profileOriginKey,
      menuOriginKey: _menuOriginKey,
      onProfile: conversation == null ? null : _profile,
      onSearch: conversation == null && !preview
          ? null
          : () => _menuAction('search'),
      canCall: canCall && !calling,
      onMenu: _menuAction,
    );
    return LoomWallpaperBackdrop(
      chatId: conversation == null
          ? null
          : '${messaging?.onboarding.committedIdentity?.identityId}:${conversation.id}',
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: Stack(
            children: [
              Column(
                children: [
                  if (conversation?.kind == models.LoomConversationKind.group &&
                      messaging?.groupsController?.error != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(12, headerInset + 12, 12, 4),
                      child: MaterialBanner(
                        content: Text(
                          messaging!.groupsController!.error!,
                          maxLines: 4,
                          overflow: TextOverflow.ellipsis,
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => messaging.groupsController!.open(),
                            child: Text(tr(context, 'Retry', 'تلاش مجدد')),
                          ),
                        ],
                      ),
                    ),
                  Expanded(
                    child: LoomComposerOverlay(
                      historyBuilder: (context, bottomExtent) => Stack(
                        children: [
                          Positioned.fill(
                            child: conversation == null && !preview
                                ? _ConversationEmpty(
                                    onNewChat: () => Navigator.push<void>(
                                      context,
                                      MaterialPageRoute<void>(
                                        builder: (_) =>
                                            const LoomPeopleScreen(),
                                      ),
                                    ),
                                  )
                                : (preview
                                      ? previewMessages.isEmpty
                                      : messages.isEmpty && !showPending)
                                ? Center(
                                    child: Padding(
                                      padding: const EdgeInsets.all(24),
                                      child: Text(
                                        needle.isNotEmpty
                                            ? tr(
                                                context,
                                                'No matching messages',
                                                'پیامی پیدا نشد',
                                              )
                                            : tr(
                                                context,
                                                'No messages yet.',
                                                'هنوز پیامی نیست.',
                                              ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  )
                                : ListView.builder(
                                    key: PageStorageKey(
                                      'messages-${_draftId ?? "empty"}',
                                    ),
                                    controller: messageScroll,
                                    reverse: true,
                                    keyboardDismissBehavior:
                                        ScrollViewKeyboardDismissBehavior
                                            .onDrag,
                                    padding: EdgeInsets.fromLTRB(
                                      12,
                                      headerInset + 16,
                                      12,
                                      bottomExtent + 12,
                                    ),
                                    itemCount: preview
                                        ? previewMessages.length
                                        : messages.length +
                                              offset +
                                              (needle.isEmpty &&
                                                      conversation != null &&
                                                      (messaging
                                                              ?.hasOlderMessages(
                                                                conversation.id,
                                                              ) ??
                                                          false)
                                                  ? 1
                                                  : 0),
                                    findChildIndexCallback: preview
                                        ? null
                                        : (key) {
                                            if (key is! ValueKey<String>) {
                                              return null;
                                            }
                                            return _messageIndexes[key.value];
                                          },
                                    itemBuilder: (context, index) {
                                      if (showPending && index == 0) {
                                        return Column(
                                          key: const ValueKey(
                                            'pending-uploads',
                                          ),
                                          children: [
                                            for (final transfer in transfers)
                                              _OutgoingMedia(
                                                key: ObjectKey(transfer),
                                                item: _GalleryItem(
                                                  id: transfer.file.path,
                                                  kind: transfer.kind,
                                                  file: transfer.file,
                                                ),
                                                caption: transfer.caption,
                                              ),
                                            if (showGallery)
                                              _MediaBatchProgress(
                                                batch: gallery.batch,
                                                builder: (context) {
                                                  final batch = gallery.batch;
                                                  final items =
                                                      batch.pending.values;
                                                  if (items.isEmpty) {
                                                    return const SizedBox.shrink();
                                                  }
                                                  final item = items.first;
                                                  final caption =
                                                      batch.captionSent
                                                      ? ''
                                                      : gallery.caption.text;
                                                  final count = items.length;
                                                  return _OutgoingMedia(
                                                    key: ValueKey(item.id),
                                                    item: item,
                                                    caption: [
                                                      if (count > 1)
                                                        tr(
                                                          context,
                                                          '$count remaining',
                                                          '$count مورد باقی مانده',
                                                        ),
                                                      if (caption.isNotEmpty)
                                                        caption,
                                                    ].join(' · '),
                                                    retry: batch.sending
                                                        ? null
                                                        : _attach,
                                                  );
                                                },
                                              ),
                                          ],
                                        );
                                      }
                                      index -= offset;
                                      if (!preview &&
                                          index == messages.length) {
                                        return Center(
                                          child: TextButton.icon(
                                            key: ValueKey(
                                              'history-${conversation!.id}',
                                            ),
                                            onPressed:
                                                messaging!.loadingOlderMessages(
                                                  conversation.id,
                                                )
                                                ? null
                                                : () => messaging
                                                      .loadOlderMessages(
                                                        conversation.id,
                                                      ),
                                            icon:
                                                messaging.loadingOlderMessages(
                                                  conversation.id,
                                                )
                                                ? const SizedBox.square(
                                                    dimension: 16,
                                                    child:
                                                        CircularProgressIndicator(
                                                          strokeWidth: 2,
                                                        ),
                                                  )
                                                : const Icon(
                                                    LoomIcons.history_rounded,
                                                  ),
                                            label: Text(
                                              tr(
                                                context,
                                                'Load earlier messages',
                                                'بارگذاری پیام‌های قدیمی‌تر',
                                              ),
                                            ),
                                          ),
                                        );
                                      }
                                      if (preview) {
                                        final message = previewMessages[index];
                                        return LoomMessageBubble(
                                          text: message.text,
                                          time: message.time,
                                          mine: message.mine,
                                          grouped:
                                              index + 1 <
                                                  previewMessages.length &&
                                              previewMessages[index + 1].mine ==
                                                  message.mine,
                                          continues:
                                              index > 0 &&
                                              previewMessages[index - 1].mine ==
                                                  message.mine,
                                        );
                                      }
                                      final message = messages[index];
                                      final selectedMessage =
                                          _selectedMessageIds.contains(
                                            message.record.clientId,
                                          );
                                      final selectingMessages =
                                          _selectedMessageIds.isNotEmpty;
                                      final date = DateUtils.dateOnly(
                                        message.record.createdAt.toLocal(),
                                      );
                                      final showDate =
                                          index == messages.length - 1 ||
                                          date !=
                                              DateUtils.dateOnly(
                                                messages[index + 1]
                                                    .record
                                                    .createdAt
                                                    .toLocal(),
                                              );
                                      bool joins(int neighbor) {
                                        if (neighbor < 0 ||
                                            neighbor >= messages.length ||
                                            needle.isNotEmpty) {
                                          return false;
                                        }
                                        final other = messages[neighbor].record;
                                        return other.senderAddress ==
                                                message.record.senderAddress &&
                                            DateUtils.isSameDay(
                                              date,
                                              other.createdAt.toLocal(),
                                            ) &&
                                            message.record.createdAt
                                                    .difference(other.createdAt)
                                                    .abs() <
                                                const Duration(minutes: 10);
                                      }

                                      final quote = message.content.reply;
                                      final quotedId =
                                          message.record.replyToMessageId;
                                      final quoted = quote != null
                                          ? _messagesByClientId[quote['clientId']]
                                          : _messagesById[quotedId];
                                      final clientId = message.record.clientId;
                                      final outgoing =
                                          message.record.senderAddress ==
                                          messaging!
                                              .onboarding
                                              .receipt
                                              ?.address;
                                      final entering =
                                          index < 4 &&
                                          _enteringMessages.contains(clientId);
                                      final choreo =
                                          _openChoreo &&
                                          index < 2 &&
                                          !_openRevealed.contains(clientId);
                                      final content = KeyedSubtree(
                                        key: _messageKeys.putIfAbsent(
                                          clientId,
                                          () => GlobalKey(),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            if (showDate &&
                                                message
                                                        .record
                                                        .metadata['groupTimestampKnown'] !=
                                                    false)
                                              _MessageDayLabel(date: date),
                                            _LiveMessageBubble(
                                              message: message,
                                              onMentionTap: (token) =>
                                                  unawaited(
                                                    _openMention(token),
                                                  ),
                                              grouped: joins(index + 1),
                                              continues: joins(index - 1),
                                              highlighted:
                                                  selectedMessage ||
                                                  _highlighted ==
                                                      message.record.clientId,
                                              onQuoteTap: quoted == null
                                                  ? null
                                                  : () => unawaited(
                                                      _jumpToReply(
                                                        quoted.record.clientId,
                                                      ),
                                                    ),
                                              onQuoteSelection:
                                                  message.readable &&
                                                      (selectedMessage ||
                                                          (!selectingMessages &&
                                                              defaultTargetPlatform ==
                                                                  TargetPlatform
                                                                      .windows))
                                                  ? (text) => _quoteRange(
                                                      message,
                                                      text,
                                                    )
                                                  : null,
                                              onActions: selectingMessages
                                                  ? () =>
                                                        _toggleMessageSelection(
                                                          message,
                                                        )
                                                  : () => _messageActions(
                                                      message,
                                                    ),
                                              onTap: selectingMessages
                                                  ? () =>
                                                        _toggleMessageSelection(
                                                          message,
                                                        )
                                                  : null,
                                              fold: conversation == null
                                                  ? null
                                                  : messaging
                                                        .messageFolds[conversation
                                                        .id]?[message
                                                        .record
                                                        .clientId],
                                              onReactionTap:
                                                  conversation == null
                                                  ? null
                                                  : (emoji) => unawaited(
                                                      messaging.reactToMessage(
                                                        conversation.id,
                                                        message,
                                                        emoji,
                                                      ),
                                                    ),
                                              onQuickTaps:
                                                  selectingMessages ||
                                                      conversation == null ||
                                                      !message.readable
                                                  ? null
                                                  : (count) => unawaited(
                                                      messaging.reactToMessage(
                                                        conversation.id,
                                                        message,
                                                        count >= 3
                                                            ? '👍'
                                                            : '❤️',
                                                      ),
                                                    ),
                                              onReply:
                                                  message.readable &&
                                                      !selectingMessages
                                                  ? () => _reply(message)
                                                  : null,
                                              quotedText:
                                                  quotedId == null &&
                                                      quote == null
                                                  ? null
                                                  : message.content
                                                            .resolvedReplyExcerpt(
                                                              quoted?.readable ==
                                                                      true
                                                                  ? quoted!
                                                                        .content
                                                                        .replyExcerpt
                                                                  : null,
                                                            ) ??
                                                        tr(
                                                          context,
                                                          'Original message unavailable',
                                                          'پیام اصلی در دسترس نیست',
                                                        ),
                                              quotedAuthor: quote == null
                                                  ? null
                                                  : quote['sender'] ==
                                                        messaging
                                                            .onboarding
                                                            .receipt
                                                            ?.address
                                                  ? tr(context, 'You', 'شما')
                                                  : conversation?.title ??
                                                        tr(
                                                          context,
                                                          'Reply',
                                                          'پاسخ',
                                                        ),
                                              content:
                                                  message.readable &&
                                                      (message
                                                                  .content
                                                                  .attachment !=
                                                              null ||
                                                          message
                                                                  .content
                                                                  .location !=
                                                              null)
                                                  ? _RichMessageContent(
                                                      message: message,
                                                      messaging: messaging,
                                                    )
                                                  : null,
                                              ownAddress: messaging
                                                  .onboarding
                                                  .receipt
                                                  ?.address,
                                            ),
                                          ],
                                        ),
                                      );

                                      return KeyedSubtree(
                                        key: ValueKey(clientId),
                                        child: entering
                                            ? LoomSendReveal(
                                                outgoing: outgoing,
                                                animate: true,
                                                onEnd: () => _enteringMessages
                                                    .remove(clientId),
                                                child: content,
                                              )
                                            : choreo
                                            ? LoomStaggerReveal(
                                                offset: 6,
                                                duration: LoomMotion.fast,
                                                delay: Duration(
                                                  milliseconds: index * 10,
                                                ),
                                                onEnd: () =>
                                                    _openRevealed.add(clientId),
                                                child: content,
                                              )
                                            : content,
                                      );
                                    },
                                  ),
                          ),
                          PositionedDirectional(
                            end: 12,
                            bottom: bottomExtent + 12,
                            child: ListenableBuilder(
                              listenable: messageScroll,
                              builder: (context, _) {
                                final show =
                                    messageScroll.hasClients &&
                                    messageScroll.offset > 80;
                                // FAB fades/scales while the list scrolls below.
                                return RepaintBoundary(
                                  child: AnimatedScale(
                                    scale: show ? 1 : 0,
                                    duration: _motionDuration(
                                      context,
                                      LoomMotion.component.inMilliseconds,
                                    ),
                                    curve: show
                                        ? LoomMotion.emphasized
                                        : LoomMotion.exit,
                                    alignment: AlignmentDirectional.bottomEnd
                                        .resolve(Directionality.of(context)),
                                    child: AnimatedOpacity(
                                      opacity: show ? 1 : 0,
                                      duration: _motionDuration(
                                        context,
                                        LoomMotion.component.inMilliseconds,
                                      ),
                                      child: show
                                          ? LoomScrollToBottomBadge(
                                              visible: show,
                                              unreadCount: searching
                                                  ? 0
                                                  : conversation?.unreadCount ??
                                                        0,
                                              semanticsLabel: tr(
                                                context,
                                                'Latest messages',
                                                'آخرین پیام‌ها',
                                              ),
                                              onPressed: () {
                                                if (LoomAccessibility.fromContext(
                                                  context,
                                                ).reduceMotion) {
                                                  messageScroll.jumpTo(0);
                                                } else {
                                                  unawaited(
                                                    messageScroll.animateTo(
                                                      0,
                                                      duration: const Duration(
                                                        milliseconds: 260,
                                                      ),
                                                      curve:
                                                          LoomMotion.standard,
                                                    ),
                                                  );
                                                }
                                              },
                                            )
                                          : const SizedBox(
                                              width: 48,
                                              height: 48,
                                            ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      composer: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Telegram-style docked player: rides directly above
                          // the composer; the overlay already measures this
                          // column into the list's bottom padding.
                          const Padding(
                            padding: EdgeInsets.fromLTRB(10, 4, 10, 4),
                            child: LoomCompactPlaybackBar(),
                          ),
                          if (!_uploading &&
                              messaging?.pendingMedia != null &&
                              messaging!.pendingMedia!.conversationId ==
                                  conversation?.id)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
                              child: LoomGlassSurface(
                                liveBackdrop: true,
                                radius: 16,
                                child: ListTile(
                                  leading: const Icon(LoomIcons.attachment),
                                  title: Text(
                                    tr(
                                      context,
                                      sending
                                          ? 'Preparing media for sending…'
                                          : 'Selected media is ready',
                                      sending
                                          ? 'آماده‌سازی مدیا برای ارسال…'
                                          : 'مدیای انتخاب‌شده آماده است',
                                    ),
                                  ),
                                  subtitle: Text(
                                    tr(
                                      context,
                                      sending
                                          ? 'Your draft is kept until it is queued'
                                          : defaultTargetPlatform ==
                                                TargetPlatform.windows
                                          ? 'Click to preview and send'
                                          : 'Tap to preview and send',
                                      sending
                                          ? 'پیش‌نویس تا قرار گرفتن در صف حفظ می‌شود'
                                          : 'برای پیش‌نمایش و ارسال بزنید',
                                    ),
                                  ),
                                  onTap: sending ? null : _previewPendingMedia,
                                  trailing: IconButton(
                                    tooltip: tr(
                                      context,
                                      'Discard',
                                      'حذف انتخاب',
                                    ),
                                    onPressed: sending || _mediaPreviewOpen
                                        ? null
                                        : messaging.discardPendingMedia,
                                    icon: const Icon(LoomIcons.close),
                                  ),
                                ),
                              ),
                            ),
                          AnimatedSize(
                            duration:
                                LoomAccessibility.fromContext(
                                  context,
                                ).reduceMotion
                                ? Duration.zero
                                : LoomMotion.component,
                            alignment: Alignment.bottomCenter,
                            child: reply == null
                                ? const SizedBox.shrink()
                                : Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      10,
                                      4,
                                      10,
                                      0,
                                    ),
                                    child: LoomGlassSurface(
                                      strength: LoomGlassStrength.standard,
                                      radius: 18,
                                      liveBackdrop: true,
                                      tint: Color.alphaBlend(
                                        context.loom.primary.withValues(
                                          alpha: .10,
                                        ),
                                        context.loom.surfaceElevated,
                                      ),
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          minHeight: 58,
                                        ),
                                        child: Padding(
                                          padding:
                                              const EdgeInsetsDirectional.fromSTEB(
                                                12,
                                                6,
                                                6,
                                                6,
                                              ),
                                          child: Row(
                                            children: [
                                              Container(
                                                width: 34,
                                                height: 34,
                                                decoration: BoxDecoration(
                                                  color: context.loom.primary
                                                      .withValues(alpha: .12),
                                                  borderRadius:
                                                      BorderRadius.circular(11),
                                                ),
                                                child: Icon(
                                                  LoomIcons.reply_rounded,
                                                  color: context.loom.primary,
                                                  size: 19,
                                                ),
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Column(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      tr(
                                                        context,
                                                        'Replying to $replyAuthor',
                                                        'در پاسخ به $replyAuthor',
                                                      ),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .labelMedium
                                                          ?.copyWith(
                                                            color: context
                                                                .loom
                                                                .primary,
                                                            fontWeight:
                                                                FontWeight.w700,
                                                          ),
                                                    ),
                                                    Text(
                                                      reply.text,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: Theme.of(context)
                                                          .textTheme
                                                          .bodySmall
                                                          ?.copyWith(
                                                            color: context
                                                                .loom
                                                                .textSecondary,
                                                          ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              IconButton(
                                                tooltip: tr(
                                                  context,
                                                  'Cancel reply',
                                                  'لغو پاسخ',
                                                ),
                                                onPressed: () => setState(
                                                  () => widget.drafts.replies
                                                      .remove(conversation?.id),
                                                ),
                                                icon: const Icon(
                                                  LoomIcons.close_rounded,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                          ),
                          AnimatedSize(
                            duration:
                                LoomAccessibility.fromContext(
                                  context,
                                ).reduceMotion
                                ? Duration.zero
                                : LoomMotion.component,
                            alignment: Alignment.bottomCenter,
                            child:
                                widget.drafts.editing[conversation?.id] == null
                                ? const SizedBox.shrink()
                                : Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      10,
                                      4,
                                      10,
                                      0,
                                    ),
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: context.loom.surfaceElevated,
                                        borderRadius: BorderRadius.circular(12),
                                        border: BorderDirectional(
                                          start: BorderSide(
                                            color: context.loom.info,
                                            width: 3,
                                          ),
                                        ),
                                      ),
                                      padding: const EdgeInsetsDirectional.only(
                                        start: 12,
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            LoomIcons.edit_outlined,
                                            color: context.loom.info,
                                            size: 20,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  tr(
                                                    context,
                                                    'Editing message',
                                                    'در حال ویرایش پیام',
                                                  ),
                                                  style: Theme.of(context)
                                                      .textTheme
                                                      .labelMedium
                                                      ?.copyWith(
                                                        color:
                                                            context.loom.info,
                                                      ),
                                                ),
                                                Text(
                                                  widget
                                                      .drafts
                                                      .editing[conversation!
                                                          .id]!
                                                      .content
                                                      .text,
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
                                          IconButton(
                                            tooltip: tr(
                                              context,
                                              'Cancel editing',
                                              'لغو ویرایش',
                                            ),
                                            onPressed: () => setState(
                                              () =>
                                                  _finishEdit(conversation.id),
                                            ),
                                            icon: const Icon(
                                              LoomIcons.close_rounded,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                          ),
                          AnimatedSize(
                            duration:
                                LoomAccessibility.fromContext(
                                  context,
                                ).reduceMotion
                                ? Duration.zero
                                : LoomMotion.component,
                            alignment: Alignment.bottomCenter,
                            child:
                                preview ||
                                    conversation == null ||
                                    messaging == null
                                ? const _TypingIndicator(peers: {})
                                : _LiveTypingIndicator(
                                    session: messaging,
                                    conversationId: conversation.id,
                                  ),
                          ),
                          if (!preview &&
                              !searching &&
                              _mentionSuggestions(context).isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
                              child: SizedBox(
                                height: 40,
                                child: ListView(
                                  scrollDirection: Axis.horizontal,
                                  children: [
                                    for (final suggestion
                                        in _mentionSuggestions(context))
                                      Padding(
                                        padding:
                                            const EdgeInsetsDirectional.only(
                                              end: 6,
                                            ),
                                        child: TextButton(
                                          key: ValueKey(
                                            'mention-${suggestion.address}',
                                          ),
                                          onPressed: () =>
                                              _applyMention(suggestion.address),
                                          child: Text(suggestion.address),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          if (conversation?.kind ==
                              models.LoomConversationKind.group)
                            LoomActiveGroupCallBanner(
                              conversation!.id,
                              key: ValueKey(conversation.id),
                            ),
                          if (preview || conversation != null)
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                10,
                                6,
                                10,
                                expressionsOpen
                                    ? 4
                                    : 8 + MediaQuery.paddingOf(context).bottom,
                              ),
                              child: _InlineVoiceComposer(
                                expressions: IconButton(
                                  tooltip: expressionsOpen
                                      ? tr(context, 'Keyboard', 'صفحه‌کلید')
                                      : tr(
                                          context,
                                          'Emoji and GIFs',
                                          'ایموجی و گیف',
                                        ),
                                  onPressed: canCompose
                                      ? _toggleExpressions
                                      : null,
                                  icon: expressionsOpen
                                      ? const Icon(
                                          LoomIcons.keyboard_arrow_down_rounded,
                                        )
                                      : gifTab
                                      ? const Icon(LoomIcons.gif_box_outlined)
                                      : CustomPaint(
                                          size: const Size.square(24),
                                          painter: _CaptionSmile(
                                            context.loom.textSecondary,
                                          ),
                                        ),
                                ),
                                key: ValueKey(
                                  'voice-${conversation?.id ?? "preview"}',
                                ),
                                controller: composer,
                                focusNode: composerFocus,
                                enabled: canCompose,
                                sending: sending,
                                onContentInserted:
                                    !preview && canCompose && !_uploading
                                    ? (content) => unawaited(
                                        _insertKeyboardMedia(content),
                                      )
                                    : null,
                                onSend: preview ? null : _send,
                                onAttach: canCompose && !_uploading
                                    ? _attach
                                    : null,
                                onAttachmentOrigin: (rect) =>
                                    _attachmentOrigin = rect,
                                onVideoSend: (file, duration) async {
                                  final target = conversation;
                                  final session = messaging;
                                  if (preview ||
                                      !canCompose ||
                                      target == null ||
                                      session == null ||
                                      !mounted ||
                                      widget.conversation?.id != target.id ||
                                      LoomAppLock.instance.locked) {
                                    return false;
                                  }
                                  final reply =
                                      widget.drafts.replies[target.id];
                                  final ok = await session.sendMedia(
                                    target.id,
                                    file,
                                    'video_note',
                                    duration: duration,
                                    reply: reply,
                                  );
                                  if (ok &&
                                      widget.drafts.replies[target.id] ==
                                          reply) {
                                    widget.drafts.replies.remove(target.id);
                                  }
                                  return ok;
                                },
                                onVoiceSend: (file, peaks, duration) async {
                                  final target = conversation;
                                  final session = messaging;
                                  if (target == null ||
                                      session == null ||
                                      !mounted ||
                                      widget.conversation?.id != target.id ||
                                      LoomAppLock.instance.locked) {
                                    return false;
                                  }
                                  final reply =
                                      widget.drafts.replies[target.id];
                                  final ok = await session.sendMedia(
                                    target.id,
                                    file,
                                    'audio',
                                    waveform: peaks,
                                    duration: duration,
                                    reply: reply,
                                  );
                                  if (ok &&
                                      widget.drafts.replies[target.id] ==
                                          reply) {
                                    widget.drafts.replies.remove(target.id);
                                  }
                                  if (mounted) setState(() {});
                                  return ok;
                                },
                              ),
                            ),
                          if (expressionsOpen && canCompose)
                            _ExpressionsPanel(
                              key: ValueKey(_draftId),
                              identity: messaging
                                  ?.onboarding
                                  .committedIdentity
                                  ?.identityId,
                              gif: gifTab,
                              switchTab: (gif) => setState(() => gifTab = gif),
                              insert: _insertExpression,
                              selectGif: (id) {
                                if (sending ||
                                    _uploading ||
                                    _mediaPreviewOpen) {
                                  return;
                                }
                                setState(() => expressionsOpen = false);
                                unawaited(
                                  _sendAttachment('gif', selectedGif: id),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: headerInset + 12,
                child: IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          context.loom.background.withValues(alpha: .95),
                          context.loom.background.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              PositionedDirectional(
                top: topInset + 8,
                start: 10,
                end: 10,
                child: _selectedMessageIds.isEmpty
                    ? PopScope(
                        canPop: !searching && !expressionsOpen,
                        onPopInvokedWithResult: (didPop, _) {
                          if (!didPop && expressionsOpen) {
                            setState(() => expressionsOpen = false);
                          } else if (!didPop && searching) {
                            _closeSearch();
                          }
                        },
                        child: header,
                      )
                    : PopScope(
                        canPop: false,
                        onPopInvokedWithResult: (didPop, _) {
                          if (!didPop) _clearMessageSelection();
                        },
                        child: _MessageSelectionHeader(
                          count: _selectedMessageIds.length,
                          onCancel: _clearMessageSelection,
                          onSaveGif: _selectedGif == null
                              ? null
                              : () {
                                  final item = _selectedGif;
                                  if (item != null) {
                                    unawaited(_saveGifMessage(item));
                                  }
                                },
                          onCopy: () => unawaited(_copySelectedMessages()),
                          onForward: () =>
                              unawaited(_forwardSelectedMessages()),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageDayLabel extends StatelessWidget {
  const _MessageDayLabel({required this.date});
  final DateTime date;

  @override
  Widget build(BuildContext context) {
    final today = DateUtils.dateOnly(DateTime.now());
    final label = date == today
        ? tr(context, 'Today', 'امروز')
        : date == DateTime(today.year, today.month, today.day - 1)
        ? tr(context, 'Yesterday', 'دیروز')
        : MaterialLocalizations.of(context).formatMediumDate(date);
    return Center(
      child: Padding(
        // Density-aware breathing room: compact pulls consecutive days
        // visibly closer together.
        padding: EdgeInsets.symmetric(
          vertical: LoomChatLayoutScope.of(context) == LoomChatDensity.compact
              ? 5
              : 12,
        ),
        child: LoomGlassSurface(
          blur: false,
          radius: LoomRadii.pill,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          child: Text(label, style: Theme.of(context).textTheme.labelSmall),
        ),
      ),
    );
  }
}

/// Typing chip driven by the controller's dedicated ephemeral typing
/// listenable, so incoming typing frames update the chip without rebuilding
/// the whole conversation pane.
class _LiveTypingIndicator extends StatelessWidget {
  const _LiveTypingIndicator({
    required this.session,
    required this.conversationId,
  });

  final LoomMessagingSessionController session;
  final String conversationId;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Map<String, Map<String, DateTime>>>(
      valueListenable: session.typingPeers,
      builder: (context, _, __) =>
          _TypingIndicator(peers: session.typingPeersFor(conversationId)),
    );
  }
}
