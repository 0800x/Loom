import 'dart:async';

import 'package:loom_design/loom_design.dart';
import 'package:loom_models/loom_models.dart';
import 'package:flutter/material.dart';

import '../../../app/loom_strings.dart';
import '../../calls/presentation/call_surfaces.dart';
import '../../messaging/application/messaging_session_controller.dart';
import '../../onboarding/application/onboarding_controller.dart';
import '../../profile/presentation/peer_profile_screen.dart';
import '../../profile/presentation/own_avatar.dart';
import '../application/people_controller.dart';
import 'contact_qr_scanner_screen.dart';
import '../../media/application/media_capabilities.dart';
import '../../../app/connection_errors.dart';

class LoomPeopleScreen extends StatefulWidget {
  const LoomPeopleScreen({
    this.selectForChat = false,
    this.selectForCall = false,
    this.focusSearch = false,
    this.embedded = false,
    this.onConversationSelected,
    this.controller,
    super.key,
  });
  final bool selectForChat;
  final bool selectForCall;
  final bool focusSearch;
  final bool embedded;
  final ValueChanged<String>? onConversationSelected;
  final LoomPeopleController? controller;
  @override
  State<LoomPeopleScreen> createState() => _LoomPeopleScreenState();
}

class _LoomPeopleScreenState extends State<LoomPeopleScreen> {
  final search = TextEditingController();
  final searchFocus = FocusNode();
  LoomPeopleController? _people;
  bool _ownsPeople = false;
  String? _startingAddress;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_people != null) {
      return;
    }
    _people =
        widget.controller ??
        LoomPeopleController.forOnboarding(LoomOnboardingScope.of(context));
    _ownsPeople = widget.controller == null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        unawaited(_people!.open());
      }
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _hideAdd.dispose();
    search.dispose();
    searchFocus.dispose();
    if (_ownsPeople) {
      _people?.dispose();
    }
    super.dispose();
  }

  Future<void> _runSearch() async {
    final value = search.text.trim();
    if (value.isNotEmpty) {
      FocusManager.instance.primaryFocus?.unfocus();
      await _people?.search(value);
    }
  }

  Future<void> _scanContactQr() async {
    final address = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        builder: (_) => const LoomContactQrScannerScreen(),
      ),
    );
    if (!mounted || address == null || address.isEmpty) {
      return;
    }
    search
      ..text = address
      ..selection = TextSelection.collapsed(offset: address.length);
    setState(() {});
    await _runSearch();
  }

  Future<void> _addContact(LoomResolvedPerson person) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(tr(context, 'Add contact?', 'افزودن مخاطب؟')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(person.displayName),
            const SizedBox(height: 8),
            SelectableText(
              person.canonicalAddress,
              textDirection: TextDirection.ltr,
            ),
            const SizedBox(height: 12),
            Text(tr(context, 'Identity fingerprint', 'اثر انگشت هویت')),
            SelectableText(
              person.security.identityFingerprint,
              textDirection: TextDirection.ltr,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: Text(tr(context, 'Cancel', 'انصراف')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: Text(tr(context, 'Add', 'افزودن')),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final saved = _people!.addContact(person);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          saved
              ? tr(context, 'Contact saved', 'مخاطب ذخیره شد')
              : _people!.errorMessage ??
                    tr(
                      context,
                      'Contact could not be saved.',
                      'مخاطب ذخیره نشد.',
                    ),
        ),
      ),
    );
  }

  Future<void> _message(String address) async {
    if (_startingAddress != null) {
      return;
    }
    setState(() => _startingAddress = address);
    try {
      final messaging = LoomMessagingSessionScope.of(context);
      await messaging.open();
      if (!mounted) {
        return;
      }
      final conversation = await messaging.startConversation(address);
      if (!mounted) {
        return;
      }
      if (conversation == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              messaging.errorMessage == null
                  ? tr(
                      context,
                      'Could not open this chat. Try again.',
                      'باز کردن گفتگو ممکن نشد. دوباره تلاش کنید.',
                    )
                  : loomConnectionErrorLabel(context, messaging.errorMessage!),
            ),
          ),
        );
        return;
      }
      if (widget.onConversationSelected != null) {
        widget.onConversationSelected!(conversation.id);
      } else if (widget.selectForChat) {
        Navigator.pop(context, conversation.id);
      } else {
        Navigator.pushReplacementNamed(
          context,
          '/messenger',
          arguments: conversation.id,
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                'Could not open this chat. Try again.',
                'باز کردن گفتگو ممکن نشد. دوباره تلاش کنید.',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _startingAddress = null);
      }
    }
  }

  void _profile(String address, String name, String identityId) {
    unawaited(
      showLoomPeerProfile(
        context,
        address: address,
        displayName: name,
        identityId: identityId,
      ),
    );
  }

  Future<void> _call(String address) async {
    final kind = await showLoomActionSheet<LoomCallKind>(
      context: context,
      title: tr(context, 'Start a call', 'شروع تماس'),
      builder: (sheet) => Column(
        children: [
          LoomDetailTile(
            leading: const Icon(LoomIcons.call_outlined),
            title: Text(tr(context, 'Voice call', 'تماس صوتی')),
            onTap: () => Navigator.pop(sheet, LoomCallKind.audio),
          ),
          LoomDetailTile(
            leading: const Icon(LoomIcons.videocam_outlined),
            title: Text(tr(context, 'Video call', 'تماس تصویری')),
            onTap: () => Navigator.pop(sheet, LoomCallKind.video),
          ),
        ],
      ),
    );
    if (mounted && kind != null) {
      await startAddressCallFromUi(context, address, kind);
    }
  }

  Future<void> _contactMenu(LoomContact contact) async {
    final changed = contact.securityState == LoomContactSecurityState.changed;
    final action = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) {
        final p = sheet.loom;
        final actions = [
          (
            'profile',
            LoomIcons.person_outline_rounded,
            tr(context, 'View profile', 'پروفایل'),
          ),
          if (!changed) ...[
            (
              'message',
              LoomIcons.chat_bubble_outline_rounded,
              tr(context, 'Message', 'پیام'),
            ),
            (
              'audio',
              LoomIcons.call_outlined,
              tr(context, 'Voice call', 'صوتی'),
            ),
            (
              'video',
              LoomIcons.videocam_outlined,
              tr(context, 'Video call', 'تصویری'),
            ),
          ],
        ];
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(10),
            child: LoomGlassSurface(
              radius: 32,
              liveBackdrop: true,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 4,
                    width: 36,
                    decoration: BoxDecoration(
                      color: p.border,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                  const SizedBox(height: 18),
                  LoomOwnAvatar(
                    name: contact.displayName,
                    identityId: contact.identityId,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    contact.displayName,
                    style: Theme.of(sheet).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  Text(
                    contact.canonicalAddress,
                    textDirection: TextDirection.ltr,
                    textAlign: TextAlign.center,
                    style: TextStyle(color: p.textSecondary),
                  ),
                  if (changed)
                    Text(
                      tr(
                        context,
                        'Identity changed · verify profile',
                        'هویت تغییر کرده · پروفایل را بررسی کنید',
                      ),
                      style: TextStyle(color: p.critical),
                    ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (final item in actions)
                        Flexible(
                          child: Padding(
                            padding: const EdgeInsets.all(3),
                            child: LoomGlassSurface(
                              radius: 22,
                              liveBackdrop: true,
                              tint: p.primaryContainer,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(22),
                                onTap: () => Navigator.pop(sheet, item.$1),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 14,
                                    horizontal: 4,
                                  ),
                                  child: Column(
                                    children: [
                                      Icon(item.$2, color: p.primary),
                                      const SizedBox(height: 6),
                                      SizedBox(
                                        width: 100,
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Text(
                                            item.$3,
                                            style: Theme.of(
                                              sheet,
                                            ).textTheme.labelMedium,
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
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    style: TextButton.styleFrom(foregroundColor: p.critical),
                    onPressed: () => Navigator.pop(sheet, 'remove'),
                    icon: const Icon(LoomIcons.person_remove_outlined),
                    label: Text(tr(context, 'Remove contact', 'حذف مخاطب')),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    if (!mounted) {
      return;
    }
    if (action == 'profile') {
      _profile(
        contact.canonicalAddress,
        contact.displayName,
        contact.identityId,
      );
    }
    if (!changed && action == 'message') {
      await _message(contact.canonicalAddress);
      return;
    }
    if (!changed && (action == 'audio' || action == 'video')) {
      await startAddressCallFromUi(
        context,
        contact.canonicalAddress,
        action == 'audio' ? LoomCallKind.audio : LoomCallKind.video,
      );
    }
    if (action == 'remove') {
      if (!mounted) return;
      final remove = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(tr(context, 'Remove contact?', 'مخاطب حذف شود؟')),
          content: Text(contact.displayName),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(tr(context, 'Cancel', 'لغو')),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(tr(context, 'Remove', 'حذف')),
            ),
          ],
        ),
      );
      if (mounted && remove == true) {
        _people?.removeContact(contact.canonicalAddress);
      }
    }
  }

  final _scroll = ScrollController();
  final _hideAdd = ValueNotifier(false);

  Future<void> _newContact() async {
    final value = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheet) {
        String address = '';
        void submit() {
          if (address.trim().isNotEmpty) Navigator.pop(sheet, address.trim());
        }

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              12,
              12,
              12,
              MediaQuery.viewInsetsOf(sheet).bottom + 12,
            ),
            child: LoomGlassSurface(
              radius: 30,
              liveBackdrop: true,
              padding: const EdgeInsets.all(18),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      tr(context, 'Add contact', 'افزودن مخاطب'),
                      style: Theme.of(sheet).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      autofocus: true,
                      textDirection: TextDirection.ltr,
                      autocorrect: false,
                      enableSuggestions: false,
                      textInputAction: TextInputAction.search,
                      onChanged: (v) => address = v,
                      onSubmitted: (_) => submit(),
                      decoration: InputDecoration(
                        hintText: '@name:server',
                        prefixIcon: const Icon(
                          LoomIcons.person_search_outlined,
                        ),
                        suffixIcon: IconButton(
                          tooltip: tr(
                            context,
                            'Find this username',
                            'پیدا کردن این نام کاربری',
                          ),
                          icon: const Icon(LoomIcons.search_rounded),
                          onPressed: submit,
                        ),
                      ),
                    ),
                    if (LoomMediaCapabilities.cameraCapture)
                      TextButton.icon(
                        onPressed: () => Navigator.pop(sheet, ''),
                        icon: const Icon(LoomIcons.qr_code_scanner_rounded),
                        label: Text(
                          tr(context, 'Scan contact QR', 'اسکن QR مخاطب'),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
    if (!mounted || value == null) return;
    if (value.isEmpty) {
      await _scanContactQr();
      return;
    }
    search.text = value;
    _hideAdd.value = false;
    setState(() {});
    await _runSearch();
  }

  @override
  Widget build(BuildContext context) {
    final people = _people;
    if (people == null) {
      return const SizedBox.shrink();
    }
    return AnimatedBuilder(
      animation: people,
      builder: (context, _) {
        final query = search.text.trim().toLowerCase();
        final matches =
            people.contacts
                .where(
                  (c) =>
                      query.isEmpty ||
                      c.displayName.toLowerCase().contains(query) ||
                      c.canonicalAddress.toLowerCase().contains(query),
                )
                .toList()
              ..sort(
                (a, b) => a.displayName.toLowerCase().compareTo(
                  b.displayName.toLowerCase(),
                ),
              );
        final alphabet = matches.map((c) => _initial(c.displayName)).toSet();
        final contacts = matches;
        final indexed =
            query.isEmpty &&
            alphabet.length > 1 &&
            people.results.isEmpty &&
            people.state != LoomPeopleState.error &&
            people.state != LoomPeopleState.empty;
        final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
        final rowHeight = 88.0 + 44 * (scale - 1).clamp(0.0, 4.0);
        final sectionHeight = 36.0 + 20 * (scale - 1).clamp(0.0, 4.0);
        final bottom =
            (widget.embedded ? 106.0 : 16.0) +
            MediaQuery.paddingOf(context).bottom;
        final starts = <String, double>{};
        if (indexed) {
          for (var i = 0; i < contacts.length; i++) {
            final letter = _initial(contacts[i].displayName);
            if (!starts.containsKey(letter)) {
              starts[letter] = i * rowHeight + starts.length * sectionHeight;
            }
          }
        }
        final p = context.loom;
        final title = widget.selectForCall
            ? tr(context, 'New call', 'تماس جدید')
            : widget.selectForChat
            ? tr(context, 'New chat', 'گفتگوی جدید')
            : tr(context, 'Contacts', 'مخاطبین');
        return LoomSettingsBackdrop(
          child: Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              top: true,
              bottom: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 620),
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                        child: Row(
                          children: [
                            if (widget.embedded) const SizedBox(width: 48),
                            if (!widget.embedded) ...[
                              const LoomGlassSurface(
                                radius: 26,
                                liveBackdrop: true,
                                child: BackButton(),
                              ),
                              const SizedBox(width: 12),
                            ],
                            Expanded(
                              child: Center(
                                child: LoomGlassSurface(
                                  radius: 26,
                                  liveBackdrop: true,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 20,
                                    vertical: 11,
                                  ),
                                  child: Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.w700),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 48),
                          ],
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        child: LoomGlassSurface(
                          radius: 28,
                          liveBackdrop: true,
                          child: TextField(
                            controller: search,
                            focusNode: searchFocus,
                            autofocus: widget.focusSearch,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.search,
                            onChanged: (_) {
                              people.clearSearch();
                              _hideAdd.value = false;
                              if (_scroll.hasClients) {
                                _scroll.jumpTo(0);
                              }
                              setState(() {});
                            },
                            onSubmitted: (_) => _runSearch(),
                            decoration: InputDecoration(
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 15,
                              ),
                              hintText: tr(
                                context,
                                'Search contacts',
                                'جستجو در مخاطبین',
                              ),
                              prefixIcon: const Icon(LoomIcons.search_rounded),
                              suffixIcon: query.isEmpty
                                  ? null
                                  : IconButton(
                                      tooltip: tr(context, 'Clear', 'پاک کردن'),
                                      onPressed: () {
                                        search.clear();
                                        people.clearSearch();
                                        setState(() {});
                                      },
                                      icon: const Icon(LoomIcons.close_rounded),
                                    ),
                            ),
                          ),
                        ),
                      ),
                      Expanded(
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            NotificationListener<ScrollUpdateNotification>(
                              onNotification: (notice) {
                                if (notice.depth == 0) {
                                  final delta = notice.scrollDelta ?? 0;
                                  if (notice.metrics.pixels <= 4 ||
                                      delta < -1 ||
                                      notice.metrics.extentAfter < 2) {
                                    _hideAdd.value = false;
                                  } else if (delta > 1) {
                                    _hideAdd.value = true;
                                  }
                                }
                                return false;
                              },
                              child: ListView(
                                controller: _scroll,
                                keyboardDismissBehavior:
                                    ScrollViewKeyboardDismissBehavior.onDrag,
                                padding: EdgeInsets.fromLTRB(
                                  12,
                                  12,
                                  indexed ? 36 : 12,
                                  bottom + 72,
                                ),
                                children: [
                                  if (query.isNotEmpty &&
                                      matches.isEmpty &&
                                      people.results.isEmpty) ...[
                                    LoomDetailTile(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(18),
                                      ),
                                      tileColor: p.primary.withAlphaFraction(
                                        .07,
                                      ),
                                      leading:
                                          people.state ==
                                              LoomPeopleState.loading
                                          ? const SizedBox.square(
                                              dimension: 24,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : Icon(
                                              LoomIcons.person_search_outlined,
                                              color: p.primary,
                                            ),
                                      title: Text(
                                        tr(
                                          context,
                                          'Find this username',
                                          'پیدا کردن این نام کاربری',
                                        ),
                                      ),
                                      subtitle: Text(
                                        search.text.trim(),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        textDirection: TextDirection.ltr,
                                      ),
                                      onTap:
                                          people.state ==
                                              LoomPeopleState.loading
                                          ? null
                                          : _runSearch,
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  if (people.state == LoomPeopleState.empty)
                                    _Notice(
                                      text: tr(
                                        context,
                                        'No account found. Check the username and server.',
                                        'حسابی پیدا نشد. نام کاربری و سرور را بررسی کنید.',
                                      ),
                                    ),
                                  if (people.state == LoomPeopleState.error)
                                    _Notice(
                                      text:
                                          people.errorMessage ??
                                          tr(
                                            context,
                                            'Could not load contacts.',
                                            'مخاطبین بارگذاری نشدند.',
                                          ),
                                      error: true,
                                    ),
                                  for (final person in people.results) ...[
                                    _PersonRow(
                                      name: person.displayName,
                                      identityId: person.identityId,
                                      address: person.canonicalAddress,
                                      changed:
                                          person.securityState ==
                                          LoomContactSecurityState.changed,
                                      busy:
                                          _startingAddress ==
                                          person.canonicalAddress,
                                      onTap: person.canMessage
                                          ? () => widget.selectForCall
                                                ? _call(person.canonicalAddress)
                                                : _message(
                                                    person.canonicalAddress,
                                                  )
                                          : () => _profile(
                                              person.canonicalAddress,
                                              person.displayName,
                                              person.identityId,
                                            ),
                                      trailing: IconButton.filledTonal(
                                        padding: EdgeInsets.zero,
                                        alignment: Alignment.center,
                                        tooltip:
                                            people.isContact(
                                              person.canonicalAddress,
                                            )
                                            ? tr(
                                                context,
                                                'Contact saved',
                                                'مخاطب ذخیره شده',
                                              )
                                            : tr(
                                                context,
                                                'Add contact',
                                                'افزودن مخاطب',
                                              ),
                                        onPressed:
                                            people.isContact(
                                                  person.canonicalAddress,
                                                ) ||
                                                person.securityState ==
                                                    LoomContactSecurityState
                                                        .changed
                                            ? null
                                            : () => _addContact(person),
                                        icon: Icon(
                                          people.isContact(
                                                person.canonicalAddress,
                                              )
                                              ? LoomIcons.check_rounded
                                              : LoomIcons
                                                    .person_add_alt_rounded,
                                        ),
                                      ),
                                    ),
                                    if (!person.canMessage)
                                      _Notice(
                                        text:
                                            person.securityState ==
                                                LoomContactSecurityState.changed
                                            ? tr(
                                                context,
                                                'Identity changed. Verify this person in their profile before messaging.',
                                                'هویت تغییر کرده است. پیش از ارسال پیام، پروفایل مخاطب را بررسی کنید.',
                                              )
                                            : tr(
                                                context,
                                                'This person has no active device yet.',
                                                'این مخاطب هنوز دستگاه فعالی ندارد.',
                                              ),
                                      ),
                                  ],
                                  if (!indexed)
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        20,
                                        16,
                                        8,
                                      ),
                                      child: Text(
                                        tr(
                                          context,
                                          'Saved contacts · ${contacts.length}',
                                          'مخاطبین ذخیره‌شده · ${contacts.length}',
                                        ),
                                        style: Theme.of(context)
                                            .textTheme
                                            .labelMedium
                                            ?.copyWith(
                                              color: p.textMuted,
                                              letterSpacing: .8,
                                            ),
                                      ),
                                    ),
                                  if (contacts.isEmpty)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 36,
                                        horizontal: 24,
                                      ),
                                      child: Column(
                                        children: [
                                          Icon(
                                            LoomIcons.people_outline_rounded,
                                            size: 40,
                                            color: p.primary.withAlphaFraction(
                                              .65,
                                            ),
                                          ),
                                          const SizedBox(height: 12),
                                          Text(
                                            query.isEmpty
                                                ? tr(
                                                    context,
                                                    'Your people, one tap away',
                                                    'مخاطبینت، در یک لمس',
                                                  )
                                                : tr(
                                                    context,
                                                    'No matching saved contacts',
                                                    'مخاطب ذخیره‌شده‌ای پیدا نشد',
                                                  ),
                                            textAlign: TextAlign.center,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.titleMedium,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            tr(
                                              context,
                                              LoomMediaCapabilities
                                                      .cameraCapture
                                                  ? 'Find a username or scan their QR code.'
                                                  : 'Find a username or enter their address.',
                                              LoomMediaCapabilities
                                                      .cameraCapture
                                                  ? 'نام کاربری را جستجو کن یا QR مخاطب را اسکن کن.'
                                                  : 'نام کاربری یا نشانی مخاطب را وارد کن.',
                                            ),
                                            textAlign: TextAlign.center,
                                            style: Theme.of(
                                              context,
                                            ).textTheme.bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                  for (var i = 0; i < contacts.length; i++) ...[
                                    if (i == 0 ||
                                        _initial(contacts[i].displayName) !=
                                            _initial(
                                              contacts[i - 1].displayName,
                                            ))
                                      SizedBox(
                                        height: indexed ? sectionHeight : null,
                                        child: Padding(
                                          padding:
                                              const EdgeInsetsDirectional.fromSTEB(
                                                14,
                                                8,
                                                8,
                                                4,
                                              ),
                                          child: Text(
                                            _initial(contacts[i].displayName),
                                            style: Theme.of(context)
                                                .textTheme
                                                .labelLarge
                                                ?.copyWith(color: p.primary),
                                          ),
                                        ),
                                      ),
                                    SizedBox(
                                      height: indexed ? rowHeight : null,
                                      child: _PersonRow(
                                        name: contacts[i].displayName,
                                        identityId: contacts[i].identityId,
                                        address: contacts[i].canonicalAddress,
                                        changed:
                                            contacts[i].securityState ==
                                            LoomContactSecurityState.changed,
                                        busy:
                                            _startingAddress ==
                                            contacts[i].canonicalAddress,
                                        onTap: () {
                                          final contact = contacts[i];
                                          if (contact.securityState ==
                                              LoomContactSecurityState
                                                  .changed) {
                                            _profile(
                                              contact.canonicalAddress,
                                              contact.displayName,
                                              contact.identityId,
                                            );
                                          } else if (widget.selectForCall) {
                                            unawaited(
                                              _call(contact.canonicalAddress),
                                            );
                                          } else {
                                            unawaited(
                                              _message(
                                                contact.canonicalAddress,
                                              ),
                                            );
                                          }
                                        },
                                        trailing: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            if (!widget.selectForChat &&
                                                !widget.selectForCall &&
                                                MediaQuery.sizeOf(
                                                      context,
                                                    ).width >=
                                                    360 &&
                                                contacts[i].securityState !=
                                                    LoomContactSecurityState
                                                        .changed)
                                              IconButton(
                                                padding: EdgeInsets.zero,
                                                alignment: Alignment.center,
                                                tooltip: tr(
                                                  context,
                                                  'Call',
                                                  'تماس',
                                                ),
                                                onPressed: () => _call(
                                                  contacts[i].canonicalAddress,
                                                ),
                                                icon: Icon(
                                                  LoomIcons.call_outlined,
                                                  color: p.primary,
                                                ),
                                              ),
                                            IconButton(
                                              tooltip: tr(
                                                context,
                                                'Contact options',
                                                'گزینه‌های مخاطب',
                                              ),
                                              icon: const Icon(
                                                LoomIcons.more_vert_rounded,
                                              ),
                                              onPressed: () =>
                                                  _contactMenu(contacts[i]),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            if (indexed)
                              Positioned(
                                right: 0,
                                top: 6,
                                bottom: bottom + 60,
                                child: _AlphabetRail(
                                  starts: starts,
                                  controller: _scroll,
                                ),
                              ),
                            if (query.isEmpty)
                              Positioned(
                                right: 16,
                                bottom: bottom,
                                child: ValueListenableBuilder<bool>(
                                  valueListenable: _hideAdd,
                                  builder: (context, hidden, child) {
                                    final duration =
                                        MediaQuery.disableAnimationsOf(context)
                                        ? Duration.zero
                                        : const Duration(milliseconds: 260);
                                    return IgnorePointer(
                                      ignoring: hidden,
                                      child: ExcludeSemantics(
                                        excluding: hidden,
                                        child: AnimatedSlide(
                                          duration: duration,
                                          curve: Curves.easeOutCubic,
                                          offset: hidden
                                              ? const Offset(0, 2)
                                              : Offset.zero,
                                          child: AnimatedScale(
                                            duration: duration,
                                            scale: hidden ? 0.1 : 1,
                                            curve: Curves.easeOutCubic,
                                            child: AnimatedContainer(
                                              duration: duration,
                                              curve: Curves.easeOutCubic,
                                              width: hidden ? 26 : 56,
                                              height: 56,
                                              clipBehavior: Clip.antiAlias,
                                              decoration: BoxDecoration(
                                                borderRadius:
                                                    BorderRadius.circular(
                                                      hidden ? 12 : 22,
                                                    ),
                                              ),
                                              child: child,
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                  child: LoomGlassSurface(
                                    radius: 22,
                                    liveBackdrop: true,
                                    shadow: false,
                                    tint: p.primary.withValues(alpha: .18),
                                    child: IconButton(
                                      key: const ValueKey('people-add'),
                                      padding: EdgeInsets.zero,
                                      alignment: Alignment.center,
                                      style: IconButton.styleFrom(
                                        backgroundColor: p.primary,
                                        foregroundColor: p.onPrimary,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            22,
                                          ),
                                        ),
                                      ),
                                      tooltip: tr(
                                        context,
                                        'Add contact',
                                        'افزودن مخاطب',
                                      ),
                                      onPressed: _newContact,
                                      icon: Icon(
                                        LoomIcons.person_add_alt_rounded,
                                        size: 24,
                                        color: p.onPrimary,
                                      ),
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
    );
  }
}

String _initial(String name) =>
    name.trim().isEmpty ? '@' : name.trim().characters.first.toUpperCase();

class _PersonRow extends StatelessWidget {
  const _PersonRow({
    required this.name,
    required this.identityId,
    required this.address,
    required this.changed,
    required this.busy,
    required this.onTap,
    required this.trailing,
  });
  final String name, address;
  final String identityId;
  final bool changed, busy;
  final VoidCallback onTap;
  final Widget trailing;
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: LoomGlassSurface(
        radius: 22,
        shadow: false,
        liveBackdrop: false,
        tint: context.loom.surfaceElevated.withValues(alpha: .43),
        child: LoomDetailTile(
          tileColor: Colors.transparent,
          contentPadding: const EdgeInsetsDirectional.fromSTEB(12, 6, 0, 6),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          onTap: busy ? null : onTap,
          leading: LoomOwnAvatar(name: name, identityId: identityId),
          title: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          subtitle: Text(
            changed
                ? tr(
                    context,
                    'Identity changed · verify profile',
                    'هویت تغییر کرده · پروفایل را بررسی کنید',
                  )
                : address,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textDirection: changed ? null : TextDirection.ltr,
            style: TextStyle(
              color: changed ? context.loom.critical : context.loom.textMuted,
            ),
          ),
          trailing: busy
              ? const Padding(
                  padding: EdgeInsets.all(16),
                  child: SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : trailing,
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.error = false});
  final String text;
  final bool error;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Text(
      text,
      style: Theme.of(context).textTheme.bodySmall?.copyWith(
        color: error ? context.loom.critical : context.loom.textSecondary,
      ),
    ),
  );
}

class _AlphabetRail extends StatefulWidget {
  const _AlphabetRail({required this.starts, required this.controller});
  final Map<String, double> starts;
  final ScrollController controller;
  @override
  State<_AlphabetRail> createState() => _AlphabetRailState();
}

class _AlphabetRailState extends State<_AlphabetRail> {
  Timer? _rest;
  String? _active, _current;
  bool _dragging = false;
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_follow);
  }

  @override
  void dispose() {
    _rest?.cancel();
    widget.controller.removeListener(_follow);
    super.dispose();
  }

  void _show(String letter) {
    _current = letter;
    if (_active != letter) {
      setState(() => _active = letter);
    }
    _rest?.cancel();
    if (!_dragging) {
      _rest = Timer(const Duration(milliseconds: 600), () {
        if (mounted) {
          setState(() => _active = null);
        }
      });
    }
  }

  void _follow() {
    if (_dragging || !widget.controller.hasClients) {
      return;
    }
    var letter = widget.starts.keys.first;
    for (final entry in widget.starts.entries) {
      if (entry.value > widget.controller.offset + 12) {
        break;
      }
      letter = entry.key;
    }
    _show(letter);
  }

  void _select(String letter) {
    _show(letter);
    if (widget.controller.hasClients) {
      widget.controller.jumpTo(
        widget.starts[letter]!
            .clamp(0.0, widget.controller.position.maxScrollExtent)
            .toDouble(),
      );
    }
  }

  void _end() {
    _dragging = false;
    if (_active != null) {
      _show(_active!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final letters = widget.starts.keys.toList();
    final ink = context.loom;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 140);
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxHeight < 44) {
          return const SizedBox.shrink();
        }
        final height = (letters.length * 18.0)
            .clamp(36.0, box.maxHeight)
            .toDouble();
        final step = height / letters.length;
        final stride = (14 / step).ceil();
        void pick(double y) {
          _dragging = true;
          _select(letters[(y / step).floor().clamp(0, letters.length - 1)]);
        }

        final index = letters.indexOf(_active ?? '');
        final selected = letters
            .indexOf(_current ?? '')
            .clamp(0, letters.length - 1);
        final up = letters[(selected + 1).clamp(0, letters.length - 1)];
        final down = letters[(selected - 1).clamp(0, letters.length - 1)];
        return Center(
          child: SizedBox(
            width: 36,
            height: height,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: Semantics(
                    label: tr(context, 'Contact initials', 'حروف مخاطبین'),
                    value: letters[selected],
                    increasedValue: up,
                    decreasedValue: down,
                    onIncrease: () => _select(up),
                    onDecrease: () => _select(down),
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      key: const ValueKey('people-initials'),
                      onTapDown: (d) => pick(d.localPosition.dy),
                      onTapUp: (_) => _end(),
                      onTapCancel: _end,
                      onVerticalDragStart: (d) => pick(d.localPosition.dy),
                      onVerticalDragUpdate: (d) => pick(d.localPosition.dy),
                      onVerticalDragEnd: (_) => _end(),
                      onVerticalDragCancel: _end,
                      child: ExcludeSemantics(
                        child: Stack(
                          children: [
                            for (var i = 0; i < letters.length; i += stride)
                              Positioned(
                                left: 0,
                                right: 0,
                                top: (i * step + step / 2 - 8)
                                    .clamp(0.0, height - 16)
                                    .toDouble(),
                                height: 16,
                                child: AnimatedScale(
                                  scale: index == i ? 1.3 : 1,
                                  duration: duration,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      letters[i],
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: index == i
                                            ? ink.primary
                                            : ink.textSecondary,
                                      ),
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
                AnimatedPositioned(
                  right: 40,
                  top: ((index + .5) * step - 23)
                      .clamp(-5.0, height - 30)
                      .toDouble(),
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  child: IgnorePointer(
                    child: AnimatedScale(
                      scale: index >= 0 ? 1 : 0,
                      duration: duration,
                      child: Container(
                        width: 46,
                        height: 46,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: ink.primary,
                          shape: BoxShape.circle,
                        ),
                        child: FittedBox(
                          child: Text(
                            _active ?? '',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 23,
                              color: Theme.of(context).colorScheme.onPrimary,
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
        );
      },
    );
  }
}
