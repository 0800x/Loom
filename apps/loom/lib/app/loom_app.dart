import 'dev_surface_policy.dart';
import 'release_check.dart';

import 'dart:async';

import 'package:loom_crypto_bridge/loom_crypto_bridge.dart';

import '../features/security/presentation/app_lock_gate.dart';

import 'package:loom_design/loom_design.dart';
import 'package:loom_protocol/loom_protocol.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'appearance_preferences.dart';
import 'loom_strings.dart';
import '../features/groups/application/groups_controller.dart';
import '../features/groups/application/group_call_controller.dart';
import '../features/groups/presentation/group_call_screen.dart';
import '../features/groups/presentation/group_join_screen.dart';

import 'package:loom_models/loom_models.dart' show LoomGroupInviteLink;

import '../features/accounts/application/account_registry.dart';
import '../features/accounts/presentation/accounts_screen.dart';
import '../features/notifications/application/message_notifications.dart';
import '../features/notifications/application/notification_preferences.dart';
import 'chat_wallpaper.dart';
import '../features/media/presentation/playback_host.dart';
import '../features/media/application/playback_controller.dart';

import '../features/calls/application/call_session_controller.dart';
import '../features/calls/presentation/active_call_screen.dart';
import '../features/calls/presentation/call_surfaces.dart';
import '../features/calls/presentation/calls_screen.dart';
import '../features/chat_folders/application/chat_folder_controller.dart';
import '../features/chat_folders/presentation/chat_folders_settings_screen.dart';
import '../features/design_lab/design_lab_screen.dart';
import '../features/home/presentation/messenger_shell.dart';
import '../features/home/presentation/global_search_screen.dart';
import '../features/messaging/application/accepted_send_dtn_mirror.dart';
import '../features/messaging/application/messaging_session_controller.dart';
import '../features/messaging/application/nearby_dtn_service_controller.dart';
import '../features/messaging/presentation/messaging_sync_heartbeat.dart';
import '../features/nodes/application/node_directory_controller.dart';
import '../features/nodes/presentation/node_detail_screen.dart';
import '../features/onboarding/application/onboarding_controller.dart';
import '../features/onboarding/presentation/identity_creation_screen.dart';
import '../features/onboarding/presentation/link_device_screen.dart';
import '../features/onboarding/presentation/onboarding_node_selection_screen.dart';
import '../features/onboarding/presentation/ready_screen.dart';
import '../features/onboarding/presentation/recovery_screen.dart';
import '../features/onboarding/presentation/recovery_verification_screen.dart';
import '../features/onboarding/presentation/restore_identity_screen.dart';
import '../features/onboarding/presentation/sign_in_screen.dart';
import '../features/onboarding/presentation/startup_gate.dart';
import '../features/people/presentation/people_screen.dart';
import '../features/profile/presentation/profile_qr_screen.dart';
import '../features/profile/presentation/profile_screen.dart';
import '../features/security/presentation/security_screen.dart';
import '../features/security/application/db_encryption.dart';
import '../features/security/application/experimental_ratchet.dart';
import '../features/settings/presentation/nearby_diagnostics_screen.dart';
import '../features/settings/presentation/nearby_mode_screen.dart';
import '../features/settings/presentation/maps_settings_screen.dart';
import '../features/settings/presentation/settings_detail_screen.dart';

class LoomApp extends StatefulWidget {
  const LoomApp({super.key});

  @override
  State<LoomApp> createState() => _LoomAppState();
}

class _LoomAppState extends State<LoomApp> with SingleTickerProviderStateMixin {
  LoomThemeMode mode = LoomThemeMode.dark;
  LoomGlassQuality glassQuality = LoomGlassQuality.high;
  int? accent;
  LoomMotionPreference motion = LoomMotionPreference.system;
  double messageSize = 16, corners = 20;
  LoomChatDensity chatDensity = LoomChatDensity.comfortable;

  /// The persisted language choice: 'en', 'fa', or 'sys' (follow the OS).
  /// New installs follow the system language; Persian users get FA out of
  /// the box instead of hunting through settings.
  String localePreference = 'sys';
  final _appearanceStore = LoomAppearancePreferencesStore();
  bool _appearanceChanged = false;

  // Theme changes crossfade instead of snapping. The previous ThemeData is
  // kept briefly and every color/radius eases into the new appearance.
  ThemeData? _themeFrom;
  AnimationController? _themeLerp;

  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();
  final LoomCallRouteObserver callRouteObserver = LoomCallRouteObserver();
  final groupCallRouteObserver = LoomGroupCallRouteObserver();
  late final LoomNodeDirectoryController nodeDirectory;
  late final LoomOnboardingController onboarding;
  late final LoomNearbyDtnServiceController nearbyDtn;
  late LoomMessagingSessionController messaging;
  late LoomCallSessionController calls;
  LoomGroupsController? groups;
  LoomGroupCallController? groupCalls;
  LoomAcceptedSendDtnMirror? _acceptedSendDtnMirror;
  late final LoomChatFolderController chatFolders;
  bool _hadCompleteSession = false;
  LoomMessageNotifications? _notifications;
  String? _pendingNotificationConversation;
  String? _pendingGroupLink;
  static const _groupLinkChannel = MethodChannel('loom/group_links');
  bool _openingGroupLink = false;

  Timer? _updates;
  Timer? _saveMetrics;
  Future<void> _checkRelease() async {
    try {
      final version = await LoomDesktopUpdates.automatic();
      final ctx = navigatorKey.currentContext;
      if (!mounted || version == null || ctx == null || !ctx.mounted) return;
      ScaffoldMessenger.maybeOf(ctx)?.showSnackBar(
        SnackBar(
          content: Text(
            tr(
              ctx,
              'Loom $version is available',
              'نسخهٔ $version لوم منتشر شد',
            ),
          ),
          action: SnackBarAction(
            label: tr(ctx, 'Download', 'دانلود'),
            onPressed: () async {
              final messenger = ScaffoldMessenger.maybeOf(ctx);
              messenger?.showSnackBar(
                SnackBar(
                  content: Text(
                    tr(ctx, 'Downloading Loom…', 'در حال دانلود لوم…'),
                  ),
                ),
              );
              final done = await LoomDesktopUpdates.download(version);
              if (!ctx.mounted) return;
              messenger?.showSnackBar(
                SnackBar(
                  content: Text(
                    done
                        ? tr(
                            ctx,
                            'Saved to Downloads',
                            'در پوشهٔ دانلودها ذخیره شد',
                          )
                        : tr(ctx, 'Download failed', 'دانلود ناموفق بود'),
                  ),
                ),
              );
            },
          ),
        ),
      );
    } catch (_) {
      // An offline release check must not interrupt messaging.
    }
  }

  @override
  void initState() {
    super.initState();
    nodeDirectory = LoomNodeDirectoryController();
    onboarding = LoomOnboardingController(nodes: nodeDirectory);
    nearbyDtn = LoomNearbyDtnServiceController(onboarding: onboarding);
    _createSessionControllers();
    chatFolders = LoomChatFolderController(
      identityIdProvider: () => onboarding.committedIdentity?.identityId,
    );
    onboarding.addListener(_onOnboardingChanged);
    unawaited(_loadAppearance());
    unawaited(LoomWallpaperStore.instance.load());
    _groupLinkChannel.setMethodCallHandler((call) async {
      if (call.method == 'link' && call.arguments is String) {
        _receiveGroupLink(call.arguments as String);
      }
    });
    unawaited(_initialGroupLink());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_checkRelease());
    });
    if (const bool.fromEnvironment('dart.vm.product')) {
      _updates = Timer.periodic(
        const Duration(hours: 12),
        (_) => unawaited(_checkRelease()),
      );
    }
  }

  Future<void> _initialGroupLink() async {
    try {
      _receiveGroupLink(
        await _groupLinkChannel.invokeMethod<String>('initialLink'),
      );
    } on MissingPluginException {
      /* Link paste remains available on desktop. */
    } on PlatformException {
      /* No launch link. */
    }
  }

  void _receiveGroupLink(String? link) {
    if (!mounted ||
        link == null ||
        LoomGroupInviteLink.tryParse(link) == null) {
      return;
    }
    _pendingGroupLink = link;
    unawaited(_drainGroupLink());
  }

  Future<void> _drainGroupLink() async {
    final link = _pendingGroupLink;
    if (link == null ||
        _openingGroupLink ||
        !mounted ||
        LoomAppLock.instance.locked ||
        onboarding.status != LoomOnboardingStatus.complete ||
        navigatorKey.currentState == null) {
      return;
    }
    _pendingGroupLink = null;
    _openingGroupLink = true;
    try {
      await navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => LoomGroupJoinScreen(initialLink: link),
        ),
      );
    } finally {
      _openingGroupLink = false;
      if (_pendingGroupLink != null) unawaited(_drainGroupLink());
    }
  }

  Future<void> _loadAppearance() async {
    final saved = await _appearanceStore.load();
    if (!mounted || _appearanceChanged || saved == null) {
      return;
    }
    setState(() {
      mode = saved.theme;
      glassQuality = saved.glass;
      localePreference = saved.localePreference;
      accent = saved.accent;
      motion = saved.motion;
      chatDensity = saved.chatDensity;
      messageSize = saved.messageSize;
      corners = saved.corners;
    });
  }

  void _saveAppearance() {
    _appearanceChanged = true;
    unawaited(
      _appearanceStore.save(
        LoomAppearancePreferences(
          theme: mode,
          glass: glassQuality,
          localePreference: localePreference,
          accent: accent,
          motion: motion,
          chatDensity: chatDensity,
          messageSize: messageSize,
          corners: corners,
        ),
      ),
    );
  }

  void _setTheme(LoomThemeMode value) {
    _mutateWithThemeTransition(() => mode = value);
    _saveAppearance();
  }

  void _setGlass(LoomGlassQuality value) {
    setState(() => glassQuality = value);
    _saveAppearance();
  }

  void _setLocale(Locale value) {
    // Settings may hand back the resolved locale or the 'sys' sentinel.
    _mutateWithThemeTransition(
      () => localePreference = value.languageCode == _systemLocaleCode
          ? 'sys'
          : value.languageCode == 'ko'
          ? (value.countryCode == 'KP' ? 'ko_KP' : 'ko_KR')
          : value.languageCode,
    );
    _saveAppearance();
  }

  void _createSessionControllers() {
    _acceptedSendDtnMirror?.dispose();
    _notifications?.dispose();
    groupCalls?.dispose();
    groups?.dispose();
    messaging = LoomMessagingSessionController(
      onboarding: onboarding,
      userSecurityClient: LoomDirectFirstUserSecurityClient(),
      nearbyMessageSender: nearbyDtn.persistOpaqueMessageForDtn,
    );
    _acceptedSendDtnMirror = LoomAcceptedSendDtnMirror(
      onboarding: onboarding,
      messagingListenable: messaging,
      conversationsProvider: () => messaging.conversations,
      messagesProvider: (conversationId) =>
          messaging.messagesFor(conversationId, limit: 100),
      dtnWriter: nearbyDtn.persistOpaqueMessageForDtn,
    );
    // DTN intake writes into the same durable message database as normal sync.
    // Kick the messaging controller immediately so an offline recipient does
    // not need to wait for a manual refresh or for Internet to return before a
    // newly received Nearby message becomes visible in the ordinary chat UI.
    nearbyDtn.onLocalInboxChanged = () => messaging.refreshLocalMessages();
    nearbyDtn.canConfirmLegacyDelivery = (clientId) => messaging
        .visibleMessages
        .values
        .expand((messages) => messages)
        .any(
          (message) => message.record.clientId == clientId && message.readable,
        );
    calls = LoomCallSessionController(
      onboarding: onboarding,
      messaging: messaging,
    );
    calls.attachLifecycleObserver();
    late final LoomGroupsController groupController;
    groupController = LoomGroupsController(
      onboarding: onboarding,
      trustedDevice: messaging.trustedGroupDevice,
      identityLabel: messaging.groupIdentityLabel,
      devicesForContact: messaging.groupDevicesForContact,
      sendAttachment: (id, file, kind, caption) => messaging.sendMedia(
        id,
        file,
        kind,
        caption: caption,
        music: kind == 'audio',
        publishContent: (content) => groupController.sendContent(id, content),
      ),
      onRead: (id) => unawaited(LoomMessageNotificationBridge().clear(id)),
      onIncoming: (id, title) {
        if (messaging.conversations
                .where((c) => c.id == id)
                .firstOrNull
                ?.isMuted ==
            true) {
          return;
        }
        unawaited(
          LoomMessageNotificationBridge().show(
            id,
            LoomAppLock.instance.locked ? 'Loom' : title,
          ),
        );
      },
    );
    groups = groupController;
    groupCalls = LoomGroupCallController(
      groups: groupController,
      otherCallActive: () => calls.hasPendingOrActiveCall,
    );
    calls.externalCallActive = () => groupCalls?.isActive ?? false;
    LoomPlaybackController.instance.blockedByCall = () =>
        calls.hasPendingOrActiveCall || (groupCalls?.isActive ?? false);
    messaging.attachGroups(groupController);
    _notifications = LoomMessageNotifications(
      messaging: messaging,
      onOpen: _openNotification,
      onQuickReply: _onQuickReply,
    );
    // Restore the opt-in background connection before the first frame, so a
    // user who enabled "Stay connected" keeps receiving notifications after
    // the process is restarted by the OS.
    unawaited(
      LoomNotificationPreferencesStore()
          .load()
          .then((preferences) {
            if (preferences.stayConnected) {
              return _notifications!.bridge.startStayConnected();
            }
            return Future<void>.value();
          })
          .catchError((Object _) {}),
    );
  }

  /// Quick replies captured while the app is locked or offline. Keys stay in
  /// the locked vault, so the text waits here and is queued on unlock.
  final _pendingQuickReplies = <String, List<String>>{};

  /// Stores the just-completed onboarding under the active account slot so
  /// the Accounts switcher can label it. Legacy installs (no registry file)
  /// stay unregistered until the user actually adds a second account.
  Future<void> _stampActiveAccount() async {
    try {
      final identity = onboarding.committedIdentity;
      if (identity == null) return;
      final state = await LoomAccountRegistry.load();
      if (state.activeId == null) return;
      final displayName = onboarding.displayName.trim();
      final label = displayName.isNotEmpty
          ? displayName
          : onboarding.username.trim();
      if (label.isEmpty) return;
      await LoomAccountRegistry.updateEntry(
        state.activeId!,
        label: label,
        address: onboarding.receipt?.address,
      );
    } catch (_) {
      // A cosmetic registry update must never surface as a session error.
    }
  }

  /// Account switcher: applies the target slot's scope, migrates its
  /// databases if needed, then tears the current session down IN MEMORY.
  /// Neither account's vaults are deleted, so the StartupGate restores the
  /// target account from its own refresh token.
  ///
  /// The gate is rebuilt by popping back to '/' (same pattern as logout):
  /// without a new gate instance the shell would keep rendering the
  /// previous account's screen after the in-memory teardown.
  Future<void> switchAccount(String slotId) async {
    final state = await LoomAccountRegistry.load();
    final matches = state.accounts.where((entry) => entry.id == slotId);
    if (matches.isEmpty || state.activeId == slotId) return;
    await LoomAccountRegistry.setActive(slotId);
    _returnAccountId = null;
    LoomAccountScope.current = matches.first.scope;
    try {
      // Migrate the newly active workspace before any store opens it.
      await LoomDbEncryption.prepareAtStartup();
    } catch (_) {
      // Open sites surface a descriptive strict-mode error instead.
    }
    onboarding.beginAccountSwitch();
    _restartAtStartupGate();
  }

  /// Pops every route and mounts a fresh StartupGate at '/', so the restored
  /// (or newly onboarded) account session starts from a clean navigation
  /// stack with rebuilt session controllers.
  void _restartAtStartupGate() {
    final navigator = navigatorKey.currentState;
    if (navigator == null) return;
    navigator.pushNamedAndRemoveUntil('/', (route) => false);
  }

  /// Registers the running account (so the user can always come back to it),
  /// creates a fresh slot and hands control to the StartupGate, which offers
  /// identity creation for the new account.
  String? _returnAccountId;
  Future<void> startAddAccount() async {
    final identity = onboarding.committedIdentity;
    if (identity != null) {
      final displayName = onboarding.displayName.trim();
      final label = displayName.isNotEmpty
          ? displayName
          : onboarding.username.trim();
      await LoomAccountRegistry.ensureCurrentRegistered(
        label: label.isNotEmpty ? label : 'Account',
        address: onboarding.receipt?.address,
      );
    }
    final previous = (await LoomAccountRegistry.load()).activeId;
    final entry = await LoomAccountRegistry.addAccount();
    _returnAccountId = previous;
    LoomAccountScope.current = entry.scope;
    try {
      await LoomDbEncryption.prepareAtStartup();
    } catch (_) {}
    onboarding.beginAccountSwitch();
    // A fresh gate instance presents the onboarding flow for the new slot.
    _restartAtStartupGate();
  }

  void _onQuickReply(String conversationId, String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    if (LoomAppLock.instance.locked) {
      _pendingQuickReplies.putIfAbsent(conversationId, () => []).add(trimmed);
      return;
    }
    unawaited(_sendQuickReply(conversationId, trimmed));
  }

  Future<void> _sendQuickReply(String conversationId, String text) async {
    try {
      if (!mounted ||
          onboarding.status != LoomOnboardingStatus.complete ||
          LoomAppLock.instance.locked) {
        _pendingQuickReplies.putIfAbsent(conversationId, () => []).add(text);
        return;
      }
      if (messaging.status == LoomMessagingSessionStatus.idle) {
        await messaging.open();
      }
      final queued = await messaging.sendText(conversationId, text);
      if (queued) {
        _pendingQuickReplies.remove(conversationId);
        await _notifications?.bridge.clear(conversationId);
      } else {
        // Keep the reply for the next unlock/resume drain instead of losing
        // user-authored text to a transient failure.
        _pendingQuickReplies.putIfAbsent(conversationId, () => []).add(text);
      }
    } catch (_) {
      _pendingQuickReplies.putIfAbsent(conversationId, () => []).add(text);
    }
  }

  /// Queues every buffered quick reply. Called after unlock and on resume.
  void _drainQuickReplies() {
    if (_pendingQuickReplies.isEmpty ||
        LoomAppLock.instance.locked ||
        onboarding.status != LoomOnboardingStatus.complete) {
      return;
    }
    final entries = Map.of(_pendingQuickReplies);
    _pendingQuickReplies.clear();
    for (final entry in entries.entries) {
      for (final text in entry.value) {
        unawaited(_sendQuickReply(entry.key, text));
      }
    }
  }

  void _openNotification(String id) {
    _pendingNotificationConversation = id;
    unawaited(_drainNotification());
  }

  Future<void> _drainNotification() async {
    final id = _pendingNotificationConversation;
    if (id == null ||
        !mounted ||
        LoomAppLock.instance.locked ||
        onboarding.status != LoomOnboardingStatus.complete) {
      return;
    }
    if (id.isEmpty) {
      _pendingNotificationConversation = null;
      navigatorKey.currentState?.pushNamedAndRemoveUntil(
        '/messenger',
        (_) => false,
      );
      return;
    }
    await groups?.open();
    if (!mounted || LoomAppLock.instance.locked) return;
    if (groups?.groups.any((g) => g.id == id) == true) {
      _pendingNotificationConversation = null;
      navigatorKey.currentState?.pushNamedAndRemoveUntil(
        '/messenger',
        (_) => false,
        arguments: id,
      );
      return;
    }
    if (!messaging.conversations.any((c) => c.id == id)) await messaging.open();
    if (!mounted ||
        LoomAppLock.instance.locked ||
        !messaging.conversations.any((c) => c.id == id)) {
      return;
    }
    _pendingNotificationConversation = null;
    navigatorKey.currentState?.pushNamedAndRemoveUntil(
      '/messenger',
      (_) => false,
      arguments: id,
    );
  }

  void _onOnboardingChanged() {
    unawaited(chatFolders.open());
    if (onboarding.status == LoomOnboardingStatus.complete) {
      if (!_hadCompleteSession) {
        _hadCompleteSession = true;
        unawaited(_stampActiveAccount());
        unawaited(_activateUnlockedSession());
      }
      return;
    }

    if (_hadCompleteSession && onboarding.status == LoomOnboardingStatus.idle) {
      _hadCompleteSession = false;
      unawaited(LoomPlaybackController.closeAll());
      // The music library belongs to the account that built it; drop it with
      // the session so the next account starts with an empty player.
      unawaited(LoomPlaybackController.instance.clearLibrary());
      unawaited(nearbyDtn.disable());
      final oldMessaging = messaging;
      final oldCalls = calls;
      _createSessionControllers();
      oldCalls.dispose();
      oldMessaging.dispose();
      if (mounted) {
        setState(() {});
      }
    }
  }

  /// Database keys are read only after App Lock has released the secure vault.
  /// No controller that opens a local database may run before this completes.
  Future<void> _activateUnlockedSession() async {
    _dismissSessionError();
    try {
      // Resolve the selected account's secure-storage namespace before reading
      // App Lock, ratchet or database-encryption preferences.
      LoomAccountScope.current = await LoomAccountRegistry.activeScope();
      await LoomExperimentalRatchet.load();
      await LoomDbEncryption.prepareAtStartup();
      if (!mounted ||
          onboarding.status != LoomOnboardingStatus.complete ||
          LoomAppLock.instance.locked) {
        return;
      }
      // Local MLS history must not wait for signaling or the first inbox fetch.
      unawaited(groups?.open());
      await Future.wait<void>([messaging.open(), calls.open()]);
      await _drainNotification();
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => unawaited(_drainGroupLink()),
      );
      unawaited(nearbyDtn.enable());
    } catch (error, stack) {
      debugPrint('Loom session initialization failed: ${error.runtimeType}');
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Loom secure session initialization',
        ),
      );
      // A silent failure here looks exactly like "all chats disappeared":
      // the shell renders with controllers that never opened. Surface the
      // reason and a retry action instead of leaving an empty app.
      _presentSessionError(error);
    }
  }

  OverlayEntry? _sessionErrorEntry;

  /// Pinned banner that explains why the session could not start. The local
  /// database and its chats remain untouched on disk in every failure mode.
  void _presentSessionError(Object error) {
    final navigator = navigatorKey.currentState;
    final overlay = navigator?.overlay;
    if (overlay == null || !mounted) return;
    _dismissSessionError();
    final detail = switch (error) {
      StateError(:final message) => message,
      FormatException(:final message) => message,
      _ => error.runtimeType.toString(),
    };
    _sessionErrorEntry = OverlayEntry(
      builder: (context) => PositionedDirectional(
        start: 12,
        end: 12,
        top: 12,
        child: Material(
          color: Theme.of(context).colorScheme.errorContainer,
          elevation: 4,
          shadowColor: Colors.black54,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: true,
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Icon(
                    LoomIcons.error_outline_rounded,
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          tr(
                            context,
                            'Session could not start. Your chats are still safe on this device.',
                            'نشست شروع نشد؛ چت‌های شما همچنان روی این دستگاه امن هستند.',
                          ),
                          style: Theme.of(context).textTheme.titleSmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onErrorContainer,
                              ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          detail,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onErrorContainer,
                              ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      _dismissSessionError();
                      unawaited(_activateUnlockedSession());
                    },
                    child: Text(
                      tr(context, 'Try again', 'تلاش دوباره'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                        fontWeight: FontWeight.w600,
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
    overlay.insert(_sessionErrorEntry!);
  }

  void _dismissSessionError() {
    _sessionErrorEntry?.remove();
    _sessionErrorEntry = null;
  }

  @override
  void dispose() {
    _updates?.cancel();
    _saveMetrics?.cancel();
    _dismissSessionError();
    _groupLinkChannel.setMethodCallHandler(null);
    _themeLerp?.dispose();
    // Notify surviving playback hosts after the locked teardown finishes.
    scheduleMicrotask(() => unawaited(LoomPlaybackController.closeAll()));
    onboarding.removeListener(_onOnboardingChanged);
    _acceptedSendDtnMirror?.dispose();
    _acceptedSendDtnMirror = null;
    nearbyDtn.onLocalInboxChanged = null;
    nearbyDtn.canConfirmLegacyDelivery = null;
    nearbyDtn.dispose();
    chatFolders.dispose();
    _notifications?.dispose();
    groupCalls?.dispose();
    groups?.dispose();
    calls.dispose();
    messaging.dispose();
    onboarding.dispose();
    nodeDirectory.dispose();
    callRouteObserver.activeCallVisible.dispose();
    groupCallRouteObserver.visible.dispose();
    super.dispose();
  }

  static const _systemLocaleCode = 'sys';

  Locale get _resolvedLocale {
    final system = WidgetsBinding.instance.platformDispatcher.locale;
    final code = localePreference == 'sys'
        ? system.languageCode
        : localePreference;
    return switch (code) {
      'ko_KP' => const Locale('ko', 'KP'),
      'ko_KR' => const Locale('ko', 'KR'),
      'ko' => Locale('ko', system.countryCode == 'KP' ? 'KP' : 'KR'),
      'fa' || 'ar' || 'zh' || 'ru' => Locale(code),
      _ => const Locale('en'),
    };
  }

  String? get _localeFontFamily =>
      _resolvedLocale.languageCode == 'fa' ? 'Vazirmatn' : null;

  ThemeData get _theme => switch (mode) {
    LoomThemeMode.light => LoomTheme.light(
      fontFamily: _localeFontFamily,
      accent: accent == null ? null : Color(accent!),
    ),
    LoomThemeMode.dark => LoomTheme.dark(
      fontFamily: _localeFontFamily,
      accent: accent == null ? null : Color(accent!),
    ),
    LoomThemeMode.oled => LoomTheme.oled(
      fontFamily: _localeFontFamily,
      accent: accent == null ? null : Color(accent!),
    ),
  };

  /// The theme actually rendered; eases from the previous theme after a
  /// change, and respects the reduced-motion preference.
  ThemeData get _displayedTheme {
    final lerp = _themeLerp;
    final from = _themeFrom;
    if (lerp == null || from == null) {
      return _theme;
    }
    final eased = LoomMotion.standard.transform(lerp.value);
    return ThemeData.lerp(from, _theme, eased);
  }

  void _mutateWithThemeTransition(VoidCallback mutate) {
    // The explicit in-app reduced-motion preference wins; system signals are
    // not readable above MaterialApp, and the settings toggle covers intent.
    final reduceMotion = motion == LoomMotionPreference.reduced;
    final from = _theme;
    setState(mutate);
    if (identical(from, _theme) || reduceMotion) {
      return;
    }
    _themeLerp?.dispose();
    _themeFrom = from;
    _themeLerp =
        AnimationController(vsync: this, duration: LoomMotion.choreography)
          ..addListener(() => setState(() {}))
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) {
              _themeFrom = null;
            }
          })
          ..forward();
  }

  Widget _settings(LoomSettingsSection section) => LoomSettingsDetailScreen(
    section: section,
    themeMode: mode,
    glassQuality: glassQuality,
    locale: _resolvedLocale,
    localePreference: localePreference,
    onThemeChanged: _setTheme,
    onGlassQualityChanged: _setGlass,
    onLocaleChanged: _setLocale,
  );

  bool _shouldBackgroundSync() =>
      !LoomAppLock.instance.locked &&
      (messaging.status == LoomMessagingSessionStatus.ready ||
          messaging.status == LoomMessagingSessionStatus.offline);

  Future<void> _resumeAfterUnlock() async {
    try {
      final restored = await onboarding.restorePersistedSession();
      if (!restored || !mounted || LoomAppLock.instance.locked) {
        return;
      }
      unawaited(groups?.open());
      await messaging.refreshLocalMessages();
      if (!mounted || LoomAppLock.instance.locked) {
        return;
      }
      await calls.resumeAfterUnlock();
      await _drainNotification();
      unawaited(_drainGroupLink());
      _drainQuickReplies();
    } catch (_) {
      // StartupGate owns the user-visible retry/error state. Keep the existing
      // protected data intact and let its restore attempt surface the code.
    }
  }

  @override
  Widget build(BuildContext context) {
    return LoomNodeDirectoryScope(
      controller: nodeDirectory,
      child: LoomOnboardingScope(
        controller: onboarding,
        child: LoomMessagingSessionScope(
          controller: messaging,
          child: LoomGroupsScope(
            controller: groups!,
            child: LoomGroupCallScope(
              controller: groupCalls!,
              child: LoomCallSessionScope(
                controller: calls,
                child: LoomChatFoldersScope(
                  controller: chatFolders,
                  child: LoomMessagingSyncHeartbeat(
                    shouldSync: _shouldBackgroundSync,
                    synchronize: () async {
                      // Each controller coalesces its own requests. A slow group
                      // inbox must not postpone the direct-message heartbeat.
                      if (!LoomAppLock.instance.locked) {
                        unawaited(groups?.synchronize());
                        unawaited(messaging.synchronize());
                      }
                    },
                    child: LoomGlassScope(
                      quality: glassQuality,
                      child: MaterialApp(
                        navigatorKey: navigatorKey,
                        navigatorObservers: <NavigatorObserver>[
                          callRouteObserver,
                          groupCallRouteObserver,
                        ],
                        builder: (context, child) =>
                            AnnotatedRegion<SystemUiOverlayStyle>(
                              value:
                                  (Theme.of(context).brightness ==
                                              Brightness.dark
                                          ? SystemUiOverlayStyle.light
                                          : SystemUiOverlayStyle.dark)
                                      .copyWith(
                                        statusBarColor: Colors.transparent,
                                        statusBarIconBrightness:
                                            mode == LoomThemeMode.light
                                            ? Brightness.dark
                                            : Brightness.light,
                                        statusBarBrightness:
                                            mode == LoomThemeMode.light
                                            ? Brightness.light
                                            : Brightness.dark,
                                        systemNavigationBarColor:
                                            Colors.transparent,
                                        systemNavigationBarDividerColor:
                                            Colors.transparent,
                                        systemStatusBarContrastEnforced: false,
                                        systemNavigationBarContrastEnforced:
                                            false,
                                      ),
                              child: LoomAccessibilityScope(
                                overrides: LoomAccessibilityOverrides(
                                  reduceMotion:
                                      motion == LoomMotionPreference.reduced
                                      ? true
                                      : null,
                                ),
                                child: LoomAppearanceScope(
                                  mode: mode,
                                  motion: motion,
                                  chatDensity: chatDensity,
                                  messageSize: messageSize,
                                  corners: corners,
                                  onMetrics: (size, radius) {
                                    setState(() {
                                      messageSize = size;
                                      corners = radius;
                                    });
                                    _saveMetrics?.cancel();
                                    _saveMetrics = Timer(
                                      const Duration(milliseconds: 220),
                                      _saveAppearance,
                                    );
                                  },
                                  onChatDensityChanged: (value) {
                                    setState(() => chatDensity = value);
                                    _saveAppearance();
                                  },
                                  onMotionChanged: (value) {
                                    setState(() => motion = value);
                                    _saveAppearance();
                                  },
                                  accent: accent,
                                  onAccentChanged: (value) {
                                    _mutateWithThemeTransition(
                                      () => accent = value,
                                    );
                                    _saveAppearance();
                                  },
                                  onChanged: _setTheme,
                                  child: LoomChatLayoutScope(
                                    density: chatDensity,
                                    child: LoomCallOverlayHost(
                                      navigatorKey: navigatorKey,
                                      routeObserver: callRouteObserver,
                                      child: LoomAppLockGate(
                                        onLocked: () {
                                          messaging.clearReadableState();
                                          onboarding.clearTransientSecrets();
                                        },
                                        onUnlocked: () {
                                          unawaited(_resumeAfterUnlock());
                                        },
                                        child: LoomPlaybackHost(
                                          navigatorKey: navigatorKey,
                                          child: LoomGroupCallOverlayHost(
                                            navigatorKey: navigatorKey,
                                            observer: groupCallRouteObserver,
                                            child:
                                                child ??
                                                const SizedBox.shrink(),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        debugShowCheckedModeBanner: false,
                        title: 'Loom',
                        theme: _displayedTheme,
                        locale: _resolvedLocale,
                        localizationsDelegates: const [
                          GlobalMaterialLocalizations.delegate,
                          GlobalWidgetsLocalizations.delegate,
                          GlobalCupertinoLocalizations.delegate,
                        ],
                        supportedLocales: const [
                          Locale('en'),
                          Locale('fa'),
                          Locale('ar'),
                          Locale('ko', 'KR'),
                          Locale('ko', 'KP'),
                          Locale('ru'),
                          Locale('zh'),
                        ],
                        initialRoute: '/',
                        routes: <String, WidgetBuilder>{
                          '/': (_) => LoomStartupGate(
                            controller: onboarding,
                            onThemeChanged: _setTheme,
                            onLocaleChanged: _setLocale,
                            onUseAnotherAccount: startAddAccount,
                            onReturnToAccount: switchAccount,
                            returnAccountId: _returnAccountId,
                          ),
                          '/nodes': (_) =>
                              const LoomOnboardingNodeSelectionScreen(),
                          '/node-detail': (_) => const NodeDetailScreen(),
                          '/identity': (_) => const IdentityCreationScreen(),
                          '/restore': (_) => const RestoreIdentityScreen(),
                          '/sign-in': (_) => LoomSignInScreen(
                            onUseAnotherAccount: startAddAccount,
                          ),
                          '/link-device': (_) => const LinkDeviceScreen(),
                          '/recovery': (_) => const RecoveryScreen(),
                          '/recovery-verify': (_) =>
                              const RecoveryVerificationScreen(),
                          '/ready': (_) => const ReadyScreen(),
                          '/messenger': (_) => const MessengerShell(),
                          '/search': (_) =>
                              GlobalSearchScreen(messaging: messaging),
                          '/people': (_) => const LoomPeopleScreen(),
                          '/profile': (_) =>
                              const ProfileScreen(preview: false),
                          '/profile-qr': (_) => const LoomProfileQrScreen(),
                          '/devices': (_) => const LoomDevicesPage(),
                          '/security': (_) => const SecurityScreen(),
                          '/calls': (_) => const LoomCallsScreen(),
                          loomActiveCallRouteName: (_) =>
                              const LoomActiveCallRoute(),
                          '/settings/chat-folders': (_) =>
                              const LoomChatFoldersSettingsScreen(),
                          '/settings/accounts': (_) => LoomAccountsScreen(
                            onSwitch: switchAccount,
                            onAddAccount: startAddAccount,
                          ),
                          '/settings/privacy': (_) =>
                              _settings(LoomSettingsSection.privacy),
                          '/settings/notifications': (_) =>
                              _settings(LoomSettingsSection.notifications),
                          '/settings/storage': (_) =>
                              _settings(LoomSettingsSection.storage),
                          '/settings/appearance': (_) =>
                              _settings(LoomSettingsSection.appearance),
                          '/settings/maps': (_) =>
                              const LoomMapsSettingsScreen(),
                          '/settings/nearby': (_) =>
                              LoomNearbyModeScreen(controller: nearbyDtn),
                          '/settings/nearby-diagnostics': (_) =>
                              const LoomNearbyDiagnosticsScreen(),
                          '/settings/federation': (_) =>
                              _settings(LoomSettingsSection.federation),
                          '/settings/calls': (_) =>
                              _settings(LoomSettingsSection.calls),
                          '/settings/language': (_) =>
                              _settings(LoomSettingsSection.language),
                          '/settings/advanced': (_) =>
                              _settings(LoomSettingsSection.advanced),
                          '/settings/about': (_) =>
                              _settings(LoomSettingsSection.about),
                          '/settings/shared-media': (_) =>
                              _settings(LoomSettingsSection.sharedMedia),
                          if (loomDevelopmentSurfacesEnabled)
                            '/design-lab': (_) => DesignLabScreen(
                              themeMode: mode,
                              glassQuality: glassQuality,
                              locale: _resolvedLocale,
                              onThemeChanged: _setTheme,
                              onGlassQualityChanged: _setGlass,
                              onLocaleChanged: _setLocale,
                            ),
                        },
                      ),
                    ),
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
