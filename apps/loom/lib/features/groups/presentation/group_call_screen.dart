import 'dart:async';

import 'package:loom_calls/loom_calls.dart' show LoomProjection;

import 'package:loom_crypto_bridge/loom_crypto_bridge.dart';
import 'package:loom_design/loom_design.dart';
import 'package:flutter/material.dart';

import '../../../app/loom_strings.dart';
import '../application/group_call_controller.dart';
import '../application/group_call_models.dart';
import 'group_avatar.dart';

const loomGroupCallRoute = '/group-call';
Future<void> showLoomGroupCall(
  BuildContext context,
  String id, {
  String? joinId,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    settings: const RouteSettings(name: loomGroupCallRoute),
    builder: (_) => LoomGroupCallScreen(groupId: id, joinId: joinId),
  ),
);

class LoomGroupCallRouteObserver extends NavigatorObserver {
  final visible = ValueNotifier<bool>(false);
  void _update(Route<dynamic>? r) {
    if (r is PopupRoute) {
      return;
    }
    visible.value = r?.settings.name == loomGroupCallRoute;
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _update(route);
  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _update(previousRoute);
  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) =>
      _update(newRoute);
}

class LoomGroupCallOverlayHost extends StatelessWidget {
  const LoomGroupCallOverlayHost({
    required this.navigatorKey,
    required this.observer,
    required this.child,
    super.key,
  });
  final GlobalKey<NavigatorState> navigatorKey;
  final LoomGroupCallRouteObserver observer;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final calls = LoomGroupCallScope.of(context), id = calls.activeGroupId;
    return ValueListenableBuilder<bool>(
      valueListenable: observer.visible,
      builder: (context, visible, _) {
        final active =
            calls.isActive &&
            id != null &&
            !visible &&
            !LoomAppLock.instance.locked;
        return Stack(
          children: [
            // Filled, not loose: non-positioned Stack children otherwise
            // receive loose constraints, and scroll/glass descendants that
            // stretch (sheen, shadows) would try to layout at infinity.
            Positioned.fill(child: child),
            // Floating glass bar: content keeps its layout and the bar
            // overlays it, mirroring the 1:1 call minimized chrome.
            if (active)
              PositionedDirectional(
                top: 0,
                start: 0,
                end: 0,
                child: SafeArea(
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      LoomSpacing.sm,
                      LoomSpacing.xs,
                      LoomSpacing.sm,
                      0,
                    ),
                    child: LoomReveal(
                      offset: -12,
                      child: _GroupMiniCallBar(
                        calls: calls,
                        groupId: id,
                        onReturn: () => navigatorKey.currentState?.push<void>(
                          MaterialPageRoute(
                            settings: const RouteSettings(
                              name: loomGroupCallRoute,
                            ),
                            builder: (_) => LoomGroupCallScreen(groupId: id),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Floating minimized chrome for an active group call: title, live duration,
/// mic state and a direct hang-up — everything reachable without opening
/// the full call screen.
class _GroupMiniCallBar extends StatefulWidget {
  const _GroupMiniCallBar({
    required this.calls,
    required this.groupId,
    required this.onReturn,
  });

  final LoomGroupCallController calls;
  final String groupId;
  final VoidCallback onReturn;

  @override
  State<_GroupMiniCallBar> createState() => _GroupMiniCallBarState();
}

class _GroupMiniCallBarState extends State<_GroupMiniCallBar> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    // One tick per second refreshes only this bar, not the whole app.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String get _duration {
    final d = widget.calls.connectedDuration;
    final h = d.inHours,
        m = d.inMinutes.remainder(60),
        s = d.inSeconds.remainder(60);
    return h > 0
        ? '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}'
        : '$m:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final calls = widget.calls;
    final micOn = calls.media?.microphoneEnabled ?? false;
    final dark = Theme.of(context).brightness == Brightness.dark;
    return LoomGlassSurface(
      strength: LoomGlassStrength.standard,
      radius: LoomRadii.navigation,
      blur: false,
      padding: const EdgeInsets.symmetric(
        horizontal: LoomSpacing.sm,
        vertical: LoomSpacing.xs,
      ),
      child: Row(
        children: [
          LoomConnectionPulse(
            active: calls.phase == LoomGroupCallPhase.connected,
            size: 34,
            color: context.loom.connectivity,
            child: Icon(
              LoomIcons.groups_outlined,
              size: LoomIconSize.compact,
              color: context.loom.primary,
            ),
          ),
          const SizedBox(width: LoomSpacing.xs),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onReturn,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    calls.group?.title ??
                        tr(context, 'Group call', 'تماس گروه'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  Text(
                    calls.phase == LoomGroupCallPhase.connected
                        ? _duration
                        : tr(context, 'Connecting…', 'در حال اتصال…'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: context.loom.textSecondary,
                      fontFeatures: [const FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: LoomSpacing.xs),
          IconButton(
            tooltip: micOn
                ? tr(context, 'Mute', 'بی‌صدا')
                : tr(context, 'Unmute', 'باصدا'),
            icon: Icon(
              micOn ? LoomIcons.mic_rounded : LoomIcons.mic_off_rounded,
              size: LoomIconSize.compact,
              color: micOn
                  ? (dark ? null : context.loom.textSecondary)
                  : context.loom.critical,
            ),
            onPressed: () => unawaited(calls.media?.microphone(!micOn)),
          ),
          IconButton(
            tooltip: tr(context, 'Leave call', 'خروج از تماس'),
            icon: Icon(
              LoomIcons.call_end_rounded,
              size: LoomIconSize.compact,
              color: context.loom.critical,
            ),
            onPressed: () => unawaited(calls.leave()),
          ),
        ],
      ),
    );
  }
}

String groupCallError(BuildContext c, String code) => switch (code) {
  'other_call' => tr(
    c,
    'Finish the current call or dismiss the incoming call first.',
    'اول تماس فعلی را تمام کنید یا تماس ورودی را رد کنید.',
  ),
  'node_request' => tr(
    c,
    'Could not load the call from your Home Node. Check the connection and refresh.',
    'دریافت اطلاعات تماس از سرور ممکن نشد. اتصال را بررسی و صفحه را تازه کنید.',
  ),
  'node_timeout' => tr(
    c,
    'The Home Node timed out while checking the call.',
    'سرور در زمان بررسی تماس پاسخی نداد.',
  ),
  'audio_setup' => tr(
    c,
    'Could not start the audio session. Close other calls and try again.',
    'راه‌اندازی صدای تماس ممکن نشد. تماس‌های دیگر را ببندید.',
  ),
  'snapshot' => tr(
    c,
    'The call data does not match this group. Sync the group and reopen the call.',
    'اطلاعات تماس با گروه هماهنگ نیست. گروه را همگام کنید و دوباره وارد شوید.',
  ),
  'admission' => tr(
    c,
    'The Home Node could not confirm your place in the call. Reopen the group.',
    'سرور ورود شما به تماس را تأیید نکرد. گروه را دوباره باز کنید.',
  ),
  'media_denied' => tr(
    c,
    'Call access was rejected. Reopen the group and check your membership.',
    'درخواست ورود رد شد. گروه را دوباره باز کنید و عضویتتان را بررسی کنید.',
  ),
  'media_signal' => tr(
    c,
    'Could not open the call WebSocket. Check /conference/rtc forwarding and LiveKit.',
    'اتصال وب‌سوکت تماس برقرار نشد. مسیر /conference/rtc و سرویس LiveKit را بررسی کنید.',
  ),
  'media_ice' => tr(
    c,
    'Call reached the server, but media timed out. Check TURN, TCP 7881 and UDP 50000–50100.',
    'اتصال به سرور برقرار شد ولی رسانه نرسید. TURN و پورت‌های رسانه را بررسی کنید.',
  ),
  'media_setup' => tr(
    c,
    'Call setup timed out on this device. Reopen the call.',
    'آماده‌سازی تماس روی دستگاه طول کشید. دوباره وارد شوید.',
  ),
  'media_tls' => tr(
    c,
    'The conference TLS certificate could not be verified.',
    'گواهی اتصال امن تماس تأیید نشد.',
  ),
  'media_path' => tr(
    c,
    'Both conference paths returned 404 or 405. Check the proxy routes.',
    'هر دو مسیر تماس خطای ۴۰۴ یا ۴۰۵ دادند. مسیرهای پروکسی را بررسی کنید.',
  ),
  'media_closed' => tr(
    c,
    'The media session closed during setup.',
    'نشست رسانه هنگام اتصال بسته شد.',
  ),
  'media_init' => tr(
    c,
    'The device could not start the media engine.',
    'موتور تماس روی دستگاه اجرا نشد.',
  ),
  'media_relay' => tr(
    c,
    'The device could not load the TURN configuration.',
    'دستگاه تنظیمات TURN را نپذیرفت.',
  ),
  'media_sdk' => tr(
    c,
    'The media SDK stopped during connection.',
    'اتصال در کتابخانهٔ تماس متوقف شد.',
  ),
  'media_connect' => tr(
    c,
    'Media connection failed. Check /conference WebSocket forwarding and the media ports.',
    'اتصال رسانه برقرار نشد. مسیر وب‌سوکت /conference و پورت‌های رسانه را بررسی کنید.',
  ),
  'admission_timeout' => tr(
    c,
    'The server did not confirm your entry. Check LiveKit in Node Manager.',
    'ورود به تماس تأیید نشد. سرویس LiveKit را در مدیریت سرور بررسی کنید.',
  ),
  'transport' => tr(
    c,
    'The server cannot reach LiveKit. Check group media in Node Manager.',
    'سرور به LiveKit وصل نشد. سرویس تماس گروهی را در مدیریت سرور بررسی کنید.',
  ),
  'endpoint' => tr(
    c,
    'The media address does not match your home server.',
    'آدرس تماس با سرور خانه مطابقت ندارد.',
  ),
  'media_unavailable' => tr(
    c,
    'Encrypted media is unavailable on this device.',
    'تماس رمزگذاری‌شده روی این دستگاه در دسترس نیست.',
  ),
  'paused' => tr(c, 'This group is paused.', 'فعالیت گروه متوقف شده است.'),
  'video_disabled' => tr(
    c,
    'Video calls are disabled on this server.',
    'تماس تصویری روی سرور غیرفعال است.',
  ),
  'not_configured' || 'server_update_required' => tr(
    c,
    'Update your home server and enable group calls.',
    'سرور خانه را به‌روز و تماس گروه را فعال کنید.',
  ),
  'removed' => tr(
    c,
    'You were removed from this call.',
    'از این تماس خارج شدید.',
  ),
  'join_locked' => tr(
    c,
    'The admin has locked entry.',
    'مدیر ورود به تماس را بسته است.',
  ),
  'full' => tr(c, 'This call is full.', 'ظرفیت تماس پر است.'),
  'other_device' => tr(
    c,
    'Your account is in this call on another device.',
    'حساب شما با دستگاه دیگری در این تماس است.',
  ),
  'permission_required' => tr(
    c,
    'You no longer have permission for this action.',
    'دیگر اجازهٔ انجام این کار را ندارید.',
  ),
  'media_permission' => tr(
    c,
    'Check microphone or camera permission.',
    'دسترسی میکروفن یا دوربین را بررسی کنید.',
  ),
  'keys_changed' => tr(
    c,
    'The group changed. Start a new call with current members.',
    'گروه تغییر کرد. با اعضای فعلی تماس تازه‌ای شروع کنید.',
  ),
  'authorization_lost' => tr(
    c,
    'The server connection was lost. Rejoin when it returns.',
    'ارتباط با سرور قطع شد. پس از اتصال دوباره وارد شوید.',
  ),
  'ended' => tr(c, 'The call has ended.', 'تماس پایان یافت.'),
  'changed' => tr(
    c,
    'The call changed. Refresh and try again.',
    'تماس تغییر کرد. تازه‌سازی کنید و دوباره امتحان کنید.',
  ),
  'rate_limited' => tr(
    c,
    'Please wait before trying again.',
    'کمی صبر کنید و دوباره امتحان کنید.',
  ),
  _ => tr(
    c,
    'Could not connect to the group call. Try again.',
    'اتصال به تماس گروه ممکن نشد. دوباره امتحان کنید.',
  ),
};

class LoomGroupCallScreen extends StatefulWidget {
  const LoomGroupCallScreen({required this.groupId, this.joinId, super.key});
  final String? joinId;
  final String groupId;
  @override
  State<LoomGroupCallScreen> createState() => _LoomGroupCallScreenState();
}

class _LoomGroupCallScreenState extends State<LoomGroupCallScreen> {
  LoomGroupCallController? _calls;
  LoomGroupCallLobby? _lobby;
  bool _loading = false, _wasActive = false, _entering = false;
  String? _error;
  String _mode = 'open';
  Timer? _timer;
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 8), (_) async {
      if (_checking ||
          _loading ||
          _entering ||
          _calls?.isActive != false ||
          _error != null ||
          _lobby?.available != true ||
          ModalRoute.of(context)?.isCurrent != true ||
          WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      _checking = true;
      try {
        final result = await _calls!.inspect(widget.groupId);
        if (mounted && !_loading && !_entering) setState(() => _lobby = result);
      } catch (_) {
        /* Keep the last view during a transient outage. */
      } finally {
        _checking = false;
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _setMemberStart(bool value) async {
    setState(() {
      _error = null;
      _entering = true;
    });
    try {
      await _calls!.groups.callRequest(widget.groupId, 'preferences', {
        'memberStart': value,
      });
      if (mounted) await _refresh();
    } catch (failure) {
      if (mounted) setState(() => _error = _calls!.failureCode(failure));
    } finally {
      if (mounted) setState(() => _entering = false);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final calls = LoomGroupCallScope.of(context);
    if (_wasActive && !calls.isActive && _calls == calls) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          unawaited(_refresh());
        }
      });
    }
    _wasActive = calls.isActive && calls.activeGroupId == widget.groupId;
    if (_calls != calls) {
      _calls = calls;
      if (widget.joinId != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted &&
              ModalRoute.of(context)?.isCurrent == true &&
              !calls.isActive) {
            unawaited(_enter(expected: widget.joinId));
          }
        });
      } else {
        unawaited(_refresh());
      }
    }
  }

  Future<void> _refresh() async {
    if (_loading) {
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await _calls!.inspect(widget.groupId);
      if (mounted) {
        setState(() => _lobby = result);
      }
    } catch (failure) {
      if (mounted) {
        setState(() => _error = _calls!.failureCode(failure));
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _enter({String? kind, String? expected}) async {
    if (_entering || _loading || _calls!.busy || _calls!.isActive) return;
    setState(() {
      _error = null;
      _entering = true;
    });
    try {
      final joined = await _calls!.join(
        widget.groupId,
        startKind: kind,
        mode: _mode,
        expectedCallId: kind == null ? expected ?? _lobby?.call?.id : null,
      );
      if (!joined && mounted && _calls!.error == null && !_calls!.isActive) {
        setState(() => _error = 'unavailable');
        return;
      }
      if (mounted && !_calls!.isActive) await _refresh();
    } finally {
      if (mounted) setState(() => _entering = false);
    }
  }

  Future<void> _control(
    String action, {
    LoomGroupCallParticipant? target,
    String? mode,
    bool? locked,
  }) async {
    if (['end', 'remove'].contains(action)) {
      final yes = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(
            action == 'end'
                ? tr(c, 'End call for everyone?', 'تماس برای همه پایان یابد؟')
                : tr(c, 'Remove and end call?', 'حذف و پایان تماس برای همه؟'),
          ),
          content: Text(
            action == 'end'
                ? tr(
                    c,
                    'Everyone will be disconnected.',
                    'اتصال همه قطع می‌شود.',
                  )
                : tr(
                    c,
                    'The call ends for everyone. Remove the member from the group to exclude them from future keys.',
                    'تماس برای همه تمام می‌شود. برای قطع دسترسی به کلیدهای آینده، عضو را از گروه حذف کنید.',
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: Text(tr(c, 'Cancel', 'لغو')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              style: FilledButton.styleFrom(
                backgroundColor: c.loom.critical,
                foregroundColor: Theme.of(c).colorScheme.onError,
              ),
              child: Text(
                action == 'end'
                    ? tr(c, 'End for everyone', 'پایان برای همه')
                    : tr(c, 'Remove', 'حذف'),
              ),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) {
        return;
      }
    }
    await _calls!.control(
      action,
      participantId: target?.id,
      mode: mode,
      locked: locked,
    );
  }

  @override
  Widget build(BuildContext context) {
    final calls = LoomGroupCallScope.of(context),
        group = calls.groups.groups
            .where((g) => g.id == widget.groupId)
            .firstOrNull;
    final role = group?.members
        .where((m) => m.deviceId == calls.groups.ownDeviceId)
        .firstOrNull
        ?.role;
    final admin = role == 'owner' || role == 'admin',
        active = calls.isActive && calls.activeGroupId == widget.groupId;
    final call = active ? calls.call : _lobby?.call;
    // The call stage always presents in the midnight palette regardless of
    // the app theme — same contract as the 1:1 call screen.
    return Theme(
      data: LoomTheme.dark(
        fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
      ).copyWith(platform: Theme.of(context).platform),
      child: Builder(
        builder: (context) => _buildStage(context, admin, active, call, role),
      ),
    );
  }

  Widget _buildStage(
    BuildContext context,
    bool admin,
    bool active,
    LoomGroupCallSnapshot? call,
    String? role,
  ) {
    final calls = LoomGroupCallScope.of(context);
    final group = calls.groups.groups
        .where((g) => g.id == widget.groupId)
        .firstOrNull;
    final live = call?.phase == 'active';
    final palette = context.loom;
    return LoomPullToDismiss(
      grabberOffset: 60,
      onDismiss: () => Navigator.maybePop(context),
      child: Scaffold(
        appBar: LoomGlassAppBar(
          leading: active
              ? IconButton(
                  tooltip: tr(context, 'Minimize call', 'کوچک کردن تماس'),
                  icon: const Icon(LoomIcons.keyboard_arrow_down_rounded),
                  onPressed: () => Navigator.maybePop(context),
                )
              : null,
          title: active && calls.connectedAt != null
              ? _GroupCallTitleWithDuration(
                  title: group?.title ?? tr(context, 'Group call', 'تماس گروه'),
                  calls: calls,
                )
              : Text(
                  active
                      ? group?.title ?? tr(context, 'Group call', 'تماس گروه')
                      : tr(context, 'Group call', 'تماس گروه'),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
          actions: [
            if (!active)
              IconButton(
                tooltip: tr(context, 'Refresh', 'تازه‌سازی'),
                onPressed: _loading ? null : _refresh,
                icon: const Icon(LoomIcons.refresh),
              ),
            if (active && admin)
              PopupMenuButton<String>(
                icon: const Icon(LoomIcons.more_vert_rounded),
                tooltip: tr(context, 'Manage call', 'مدیریت تماس'),
                onSelected: calls.busy
                    ? null
                    : (action) {
                        if (action == 'mode') {
                          unawaited(
                            _control(
                              'set_mode',
                              mode: call?.mode == 'open' ? 'approval' : 'open',
                            ),
                          );
                        } else if (action == 'lock') {
                          unawaited(
                            _control(
                              'set_join_locked',
                              locked: call?.joinLocked != true,
                            ),
                          );
                        } else {
                          unawaited(_control('end'));
                        }
                      },
                itemBuilder: (c) => [
                  PopupMenuItem(
                    value: 'mode',
                    child: Text(
                      call?.mode == 'open'
                          ? tr(
                              c,
                              'Require permission to speak',
                              'صحبت با اجازهٔ مدیر',
                            )
                          : tr(
                              c,
                              'Allow everyone to speak',
                              'همه بتوانند صحبت کنند',
                            ),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'lock',
                    child: Text(
                      call?.joinLocked == true
                          ? tr(c, 'Unlock entry', 'باز کردن ورود')
                          : tr(c, 'Lock entry', 'قفل کردن ورود'),
                    ),
                  ),
                  PopupMenuItem(
                    value: 'end',
                    child: Text(
                      tr(c, 'End call for everyone', 'پایان تماس برای همه'),
                      style: TextStyle(color: c.loom.critical),
                    ),
                  ),
                ],
              ),
          ],
        ),
        body: SafeArea(
          child: active && call != null
              ? Column(
                  children: [
                    if (calls.phase == LoomGroupCallPhase.connected &&
                        calls.encryptionDigits != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: _GroupCallVerificationChip(
                          digits: calls.encryptionDigits!,
                          emoji: calls.encryptionEmoji ?? const [],
                        ),
                      ),
                    if (LoomProjection.supported &&
                        call.kind == 'video' &&
                        (calls.own?.camera == true || calls.sharingScreen))
                      TextButton.icon(
                        onPressed: calls.media?.connected == true
                            ? () => unawaited(calls.toggleScreen())
                            : null,
                        icon: Icon(
                          calls.sharingScreen
                              ? LoomIcons.stop_circle_outlined
                              : LoomIcons.devices_outlined,
                        ),
                        label: Text(
                          calls.sharingScreen
                              ? tr(context, 'Stop sharing', 'توقف اشتراک')
                              : tr(context, 'Share screen', 'اشتراک صفحه'),
                        ),
                      ),
                    Expanded(
                      child: LoomGroupCallSurface(
                        call: call,
                        ownId: calls.ownParticipantId,
                        admin: admin,
                        owner: role == 'owner',
                        joining:
                            calls.phase == LoomGroupCallPhase.joining ||
                            calls.media?.connected != true,
                        busy: calls.busy,
                        microphone: calls.media?.microphoneEnabled ?? false,
                        camera: calls.media?.cameraEnabled ?? false,
                        speaker: calls.speakerEnabled,
                        speakers: calls.media?.speakers ?? {},
                        video: (id) => calls.media?.video(id),
                        error: calls.error,
                        onMicrophone: () => unawaited(calls.toggleMicrophone()),
                        onCamera: () => unawaited(calls.toggleCamera()),
                        onSwitchCamera: () => unawaited(calls.switchCamera()),
                        onSpeaker: calls.media?.supportsSpeakerphone == true
                            ? () => unawaited(calls.toggleSpeaker())
                            : null,
                        onLeave: () => unawaited(calls.leave()),
                        onControl: (a, p) => unawaited(_control(a, target: p)),
                      ),
                    ),
                  ],
                )
              : Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: LoomSizing.formMax,
                    ),
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 24),
                      children: [
                        const SizedBox(height: 24),
                        Center(
                          child: LoomGroupAvatar(
                            groupId: widget.groupId,
                            label: group?.title ?? 'Loom',
                            groups: calls.groups,
                            size: 96,
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          group?.title ?? 'Loom',
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.headlineSmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          live
                              ? tr(
                                  context,
                                  'Call in progress',
                                  'تماس در جریان است',
                                )
                              : tr(context, 'Voice & video', 'صوتی و تصویری'),
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: live
                                ? palette.connectivity
                                : palette.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 22),
                        Text(
                          tr(
                            context,
                            'You enter with your microphone and camera off.',
                            'با میکروفن و دوربین خاموش وارد می‌شوید.',
                          ),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 16),
                        if (_loading || _entering)
                          const LinearProgressIndicator(minHeight: 2)
                        else if (_error != null || calls.error != null)
                          LoomFeedbackSurface(
                            message: groupCallError(
                              context,
                              _error ?? calls.error!,
                            ),
                            actionLabel: tr(context, 'Retry', 'تلاش مجدد'),
                            onAction: _loading || _entering
                                ? null
                                : call?.phase == 'active' && !calls.isActive
                                ? () => unawaited(_enter())
                                : _refresh,
                          ),
                        const SizedBox(height: 8),
                        if (!_loading && _lobby?.available == false)
                          Text(
                            tr(
                              context,
                              'Group calls need to be enabled on your home server.',
                              'تماس گروه باید روی سرور خانه فعال شود.',
                            ),
                            textAlign: TextAlign.center,
                          ),
                        if (!_loading &&
                            _lobby?.available == true &&
                            call?.phase == 'active') ...[
                          Text(
                            '${call!.participants.length} ${tr(context, 'in this call', 'نفر در تماس')}',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 54),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: calls.isActive || calls.busy || _entering
                                ? null
                                : () => unawaited(_enter()),
                            icon: const Icon(LoomIcons.call_outlined),
                            label: Text(
                              tr(context, 'Join call', 'ورود به تماس'),
                            ),
                          ),
                        ] else if (!_loading &&
                            _lobby?.available == true &&
                            (admin || _lobby?.memberStart == true)) ...[
                          const SizedBox(height: 20),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              minimumSize: const Size(0, 54),
                              shape: const StadiumBorder(),
                            ),
                            onPressed: calls.isActive || calls.busy || _entering
                                ? null
                                : () => unawaited(_enter(kind: 'audio')),
                            icon: const Icon(LoomIcons.call_outlined),
                            label: Text(
                              tr(context, 'Start voice call', 'شروع تماس صوتی'),
                            ),
                          ),
                          if (_lobby!.video) ...[
                            const SizedBox(height: 12),
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 54),
                                shape: const StadiumBorder(),
                              ),
                              onPressed:
                                  calls.isActive || calls.busy || _entering
                                  ? null
                                  : () => unawaited(_enter(kind: 'video')),
                              icon: const Icon(LoomIcons.videocam_outlined),
                              label: Text(
                                tr(
                                  context,
                                  'Start video call',
                                  'شروع تماس تصویری',
                                ),
                              ),
                            ),
                          ],
                        ] else if (!_loading && _lobby?.available == true)
                          Text(
                            tr(
                              context,
                              'There is no active call. An admin can start one.',
                              'تماسی در جریان نیست. مدیر گروه می‌تواند تماس را شروع کند.',
                            ),
                            textAlign: TextAlign.center,
                          ),
                        if (admin && _lobby?.memberStart != null) ...[
                          const SizedBox(height: 12),
                          ExpansionTile(
                            title: Text(
                              tr(
                                context,
                                'Call permissions',
                                'دسترسی‌های تماس',
                              ),
                            ),
                            children: [
                              if (!live && _lobby?.available == true)
                                DropdownButtonFormField<String>(
                                  isExpanded: true,
                                  initialValue: _mode,
                                  decoration: InputDecoration(
                                    labelText: tr(
                                      context,
                                      'Who can speak?',
                                      'چه کسی می‌تواند صحبت کند؟',
                                    ),
                                  ),
                                  items: [
                                    DropdownMenuItem(
                                      value: 'open',
                                      child: Text(
                                        tr(context, 'Everyone', 'همه'),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'approval',
                                      child: Text(
                                        tr(
                                          context,
                                          'With admin approval',
                                          'با اجازهٔ مدیر',
                                        ),
                                      ),
                                    ),
                                  ],
                                  onChanged: _entering || calls.busy
                                      ? null
                                      : (v) =>
                                            setState(() => _mode = v ?? 'open'),
                                ),
                              SwitchListTile.adaptive(
                                title: Text(
                                  tr(
                                    context,
                                    'Anyone can start calls',
                                    'همه بتوانند تماس را شروع کنند',
                                  ),
                                ),
                                subtitle: Text(
                                  tr(
                                    context,
                                    'Only admins can moderate',
                                    'مدیریت تماس فقط برای مدیران است',
                                  ),
                                ),
                                value: _lobby!.memberStart!,
                                onChanged: _entering || _loading
                                    ? null
                                    : _setMemberStart,
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                        ],
                        if (live && call != null)
                          for (final person in call.participants)
                            ListTile(
                              leading: LoomAvatar(label: person.name, size: 38),
                              title: Text(
                                person.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        if (calls.isActive && !active)
                          Text(
                            tr(
                              context,
                              'Leave your current call first.',
                              'اول از تماس فعلی خارج شوید.',
                            ),
                            textAlign: TextAlign.center,
                          ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

class LoomGroupCallSurface extends StatelessWidget {
  const LoomGroupCallSurface({
    required this.call,
    required this.ownId,
    required this.admin,
    required this.owner,
    required this.joining,
    required this.busy,
    required this.microphone,
    required this.camera,
    required this.speaker,
    required this.speakers,
    required this.video,
    required this.onMicrophone,
    required this.onCamera,
    required this.onSwitchCamera,
    required this.onSpeaker,
    required this.onLeave,
    required this.onControl,
    this.error,
    super.key,
  });
  final LoomGroupCallSnapshot call;
  final String? ownId, error;
  final bool admin, owner, joining, busy, microphone, camera, speaker;
  final Set<String> speakers;
  final Widget? Function(String) video;
  final VoidCallback onMicrophone, onCamera, onSwitchCamera, onLeave;
  final VoidCallback? onSpeaker;
  final void Function(String, LoomGroupCallParticipant?) onControl;
  @override
  Widget build(BuildContext context) {
    final own = call.participants.where((p) => p.id == ownId).firstOrNull,
        ready = !joining && !busy;
    final talking = call.participants
        .where((p) => speakers.contains(p.id))
        .toList();
    final ordered = [...call.participants]
      ..sort(
        (a, b) => (a.handRaisedAt ?? 9223372036854775807).compareTo(
          b.handRaisedAt ?? 9223372036854775807,
        ),
      );
    return Column(
      children: [
        Expanded(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: LoomSizing.contentMax,
              ),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(6, 14, 6, 16),
                    child: Column(
                      children: [
                        if (call.kind != 'video') ...[
                          Text(
                            tr(context, 'Voice room', 'اتاق صوتی'),
                            style: Theme.of(context).textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 12),
                          if (talking.isNotEmpty)
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 12,
                              runSpacing: 8,
                              children: [
                                for (final person in talking.take(4))
                                  Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      CircleAvatar(
                                        radius: 35,
                                        backgroundColor:
                                            context.loom.connectivity,
                                        child: LoomAvatar(
                                          label: person.name,
                                          size: 64,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      SizedBox(
                                        width: 86,
                                        child: Text(
                                          person.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          textAlign: TextAlign.center,
                                        ),
                                      ),
                                    ],
                                  ),
                              ],
                            )
                          else
                            Text(
                              tr(
                                context,
                                '${call.participants.length} in the room',
                                '${call.participants.length} نفر در اتاق',
                              ),
                            ),
                          const SizedBox(height: 10),
                        ],
                        if (joining)
                          const Padding(
                            padding: EdgeInsets.only(bottom: 12),
                            child: LinearProgressIndicator(),
                          ),
                        Text(
                          joining
                              ? tr(context, 'Connecting…', 'در حال اتصال…')
                              : call.mode == 'approval'
                              ? tr(
                                  context,
                                  'Raise your hand to ask to speak',
                                  'برای درخواست صحبت دستتان را بالا ببرید',
                                )
                              : tr(
                                  context,
                                  'Everyone can speak',
                                  'همه می‌توانند صحبت کنند',
                                ),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: context.loom.textSecondary),
                        ),
                        if (call.joinLocked)
                          Text(tr(context, 'Entry locked', 'ورود بسته است')),
                        if (error != null)
                          Text(
                            groupCallError(context, error!),
                            textAlign: TextAlign.center,
                          ),
                      ],
                    ),
                  ),
                  if (call.kind == 'video')
                    LayoutBuilder(
                      builder: (context, box) => Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final p in call.participants)
                            // Stable keys keep video renderers from churning
                            // when the roster re-sorts between heartbeats.
                            SizedBox(
                              key: ValueKey('tile-${p.id}'),
                              width:
                                  call.participants.length < 2 ||
                                      box.maxWidth < 300
                                  ? box.maxWidth
                                  : box.maxWidth > 900
                                  ? (box.maxWidth - 16) / 3
                                  : (box.maxWidth - 8) / 2,
                              height: call.participants.length == 1
                                  ? 280
                                  : box.maxWidth < 600
                                  ? 186
                                  : 230,
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    ColoredBox(
                                      color: context.loom.surfaceElevated,
                                    ),
                                    video(p.id) ??
                                        Center(
                                          child: LoomAvatar(
                                            label: p.name,
                                            size: LoomSizing.largeAvatar,
                                          ),
                                        ),
                                    const IgnorePointer(
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topCenter,
                                            end: Alignment.bottomCenter,
                                            colors: [
                                              Colors.transparent,
                                              Colors.black54,
                                            ],
                                            stops: [.57, 1],
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (speakers.contains(p.id))
                                      // Glow ring marks the active speaker.
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: Container(
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(20),
                                              border: Border.all(
                                                color:
                                                    context.loom.connectivity,
                                                width: 2,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    PositionedDirectional(
                                      start: 12,
                                      end: 12,
                                      bottom: 12,
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              p.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w600,
                                                shadows: [
                                                  Shadow(
                                                    blurRadius: 8,
                                                    color: Colors.black87,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                          if (!p.microphone) ...[
                                            const SizedBox(
                                              width: LoomSpacing.xs,
                                            ),
                                            Container(
                                              padding: const EdgeInsets.all(
                                                LoomSpacing.xxs,
                                              ),
                                              decoration: const BoxDecoration(
                                                color: Colors.black54,
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                LoomIcons.mic_off_rounded,
                                                size: LoomIconSize.compact,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                          if (p.handRaisedAt != null) ...[
                                            const SizedBox(
                                              width: LoomSpacing.xxs,
                                            ),
                                            Container(
                                              padding: const EdgeInsets.all(
                                                LoomSpacing.xxs,
                                              ),
                                              decoration: const BoxDecoration(
                                                color: Colors.black54,
                                                shape: BoxShape.circle,
                                              ),
                                              // Mirrors the in-call
                                              // "Request to speak" icon.
                                              child: const Icon(
                                                LoomIcons.arrow_upward,
                                                size: LoomIconSize.compact,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 18, 12, 8),
                    child: Text(
                      '${tr(context, "Participants", "اعضا")}  ·  ${ordered.length}',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                  ),
                  for (final p in ordered)
                    ListTile(
                      dense: true,
                      tileColor: speakers.contains(p.id)
                          ? context.loom.connectivity.withValues(alpha: .12)
                          : context.loom.surfaceElevated,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18),
                      ),
                      key: ValueKey('row-${p.id}'),
                      contentPadding: const EdgeInsets.symmetric(
                        vertical: 3,
                        horizontal: 10,
                      ),
                      // Deliberately finite: a repeating halo here never lets
                      // the frame pipeline rest (battery, tests). A smooth
                      // one-shot glow reads just as clearly as "speaking".
                      // Glow repaint is scoped to this roster row.
                      leading: RepaintBoundary(
                        child: AnimatedContainer(
                          duration: LoomMotion.component,
                          curve: LoomMotion.standard,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: speakers.contains(p.id)
                                  ? context.loom.connectivity
                                  : Colors.transparent,
                              width: LoomBorders.selectedRail,
                            ),
                            boxShadow: speakers.contains(p.id)
                                ? [
                                    BoxShadow(
                                      color: context.loom.connectivity
                                          .withAlphaFraction(.28),
                                      blurRadius: 10,
                                      spreadRadius: 1,
                                    ),
                                  ]
                                : const <BoxShadow>[],
                          ),
                          child: LoomAvatar(
                            label: p.name,
                            size: LoomSizing.compactAvatar,
                          ),
                        ),
                      ),
                      title: Text(
                        '${p.name}${p.id == ownId ? ' · ${tr(context, 'You', 'شما')}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(
                        p.handRaisedAt != null
                            ? tr(context, 'Wants to speak', 'درخواست صحبت')
                            : speakers.contains(p.id)
                            ? tr(context, 'Speaking', 'در حال صحبت')
                            : p.state == 'joining'
                            ? tr(context, 'Connecting', 'در حال اتصال')
                            : p.microphone
                            ? tr(context, 'Can speak', 'اجازهٔ صحبت دارد')
                            : tr(context, 'Listening', 'شنونده'),
                      ),
                      trailing:
                          admin &&
                              p.id != ownId &&
                              (owner || p.role == 'member')
                          ? PopupMenuButton<String>(
                              icon: const Icon(LoomIcons.more_vert_rounded),
                              tooltip: tr(
                                context,
                                'Participant controls',
                                'کنترل شرکت‌کننده',
                              ),
                              onSelected: (a) => onControl(a, p),
                              itemBuilder: (c) => [
                                PopupMenuItem(
                                  value: 'allow_speak',
                                  child: Text(
                                    tr(c, 'Allow to speak', 'اجازهٔ صحبت'),
                                  ),
                                ),
                                if (p.handRaisedAt != null)
                                  PopupMenuItem(
                                    value: 'deny_request',
                                    child: Text(
                                      tr(c, 'Decline request', 'رد درخواست'),
                                    ),
                                  ),
                                PopupMenuItem(
                                  value: 'mute',
                                  child: Text(
                                    tr(c, 'Mute microphone', 'بستن میکروفن'),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'revoke_speak',
                                  child: Text(
                                    tr(
                                      c,
                                      'Remove speaking permission',
                                      'گرفتن اجازهٔ صحبت',
                                    ),
                                  ),
                                ),
                                if (call.kind == 'video')
                                  PopupMenuItem(
                                    value: p.camera
                                        ? 'disable_camera'
                                        : 'allow_camera',
                                    child: Text(
                                      p.camera
                                          ? tr(
                                              c,
                                              'Disable camera',
                                              'بستن دوربین',
                                            )
                                          : tr(
                                              c,
                                              'Allow camera',
                                              'اجازهٔ دوربین',
                                            ),
                                    ),
                                  ),
                                PopupMenuItem(
                                  value: 'remove',
                                  child: Text(
                                    tr(c, 'Remove from call', 'اخراج از تماس'),
                                  ),
                                ),
                              ],
                            )
                          : p.role != 'member'
                          ? Text(
                              p.role == 'owner'
                                  ? tr(context, 'Owner', 'مالک')
                                  : tr(context, 'Admin', 'مدیر'),
                            )
                          : null,
                    ),
                ],
              ),
            ),
          ),
        ),
        if (own != null)
          Visibility(
            visible: !own.microphone || own.handRaisedAt != null,
            maintainSize: true,
            maintainState: true,
            maintainAnimation: true,
            child: TextButton.icon(
              key: const ValueKey('group-call-request-speak'),
              onPressed: ready
                  ? () => onControl(
                      own.handRaisedAt == null ? 'raise_hand' : 'lower_hand',
                      null,
                    )
                  : null,
              icon: const Icon(LoomIcons.arrow_upward),
              label: Text(
                own.handRaisedAt == null
                    ? tr(context, 'Request to speak', 'درخواست صحبت')
                    : tr(context, 'Cancel request', 'لغو درخواست'),
              ),
            ),
          ),
        Padding(
          padding: const EdgeInsets.all(LoomSpacing.sm),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: LoomSizing.formMax),
              child: LoomGlassSurface(
                radius: 30,
                liveBackdrop: false,
                strength: LoomGlassStrength.strong,
                padding: const EdgeInsets.all(LoomSpacing.sm),
                child: LayoutBuilder(
                  builder: (context, box) {
                    final controls = <Widget>[
                      LoomCallControl(
                        key: const ValueKey('group-call-speaker'),
                        label: tr(context, 'Speaker', 'بلندگو'),
                        tooltip: onSpeaker == null
                            ? tr(
                                context,
                                'Choose audio output in your device settings',
                                'خروجی صدا را در تنظیمات دستگاه انتخاب کنید',
                              )
                            : speaker
                            ? tr(
                                context,
                                'Turn speaker off',
                                'خاموش کردن بلندگو',
                              )
                            : tr(
                                context,
                                'Turn speaker on',
                                'روشن کردن بلندگو',
                              ),
                        active: onSpeaker != null && speaker,
                        onPressed: ready ? onSpeaker : null,
                        icon: speaker
                            ? LoomIcons.volume_up_rounded
                            : LoomIcons.volume_off_outlined,
                      ),
                      LoomCallControl(
                        key: const ValueKey('group-call-microphone'),
                        label: microphone
                            ? tr(context, 'Mic on', 'میکروفن روشن')
                            : tr(context, 'Mic off', 'میکروفن خاموش'),
                        tooltip: microphone
                            ? tr(context, 'Mute', 'قطع صدا')
                            : own?.microphone == true
                            ? tr(context, 'Unmute', 'باز کردن صدا')
                            : tr(
                                context,
                                'Speaking permission required',
                                'صحبت به اجازه نیاز دارد',
                              ),
                        active: microphone,
                        onPressed:
                            ready && (own?.microphone == true || microphone)
                            ? onMicrophone
                            : null,
                        icon: microphone
                            ? LoomIcons.mic
                            : LoomIcons.mic_off_rounded,
                      ),
                      if (call.kind == 'video') ...[
                        LoomCallControl(
                          key: const ValueKey('group-call-camera'),
                          label: camera
                              ? tr(context, 'Camera on', 'دوربین روشن')
                              : tr(context, 'Camera off', 'دوربین خاموش'),
                          tooltip: camera
                              ? tr(
                                  context,
                                  'Turn camera off',
                                  'خاموش کردن دوربین',
                                )
                              : own?.camera == true
                              ? tr(
                                  context,
                                  'Turn camera on',
                                  'روشن کردن دوربین',
                                )
                              : tr(
                                  context,
                                  'Camera permission required',
                                  'دوربین به اجازه نیاز دارد',
                                ),
                          active: camera,
                          onPressed: ready && (own?.camera == true || camera)
                              ? onCamera
                              : null,
                          icon: camera
                              ? LoomIcons.videocam_outlined
                              : LoomIcons.videocam_off_rounded,
                        ),
                        LoomCallControl(
                          key: const ValueKey('group-call-switch-camera'),
                          label: tr(context, 'Switch', 'تعویض'),
                          tooltip: tr(context, 'Switch camera', 'تعویض دوربین'),
                          onPressed: ready && camera ? onSwitchCamera : null,
                          icon: LoomIcons.cameraswitch_rounded,
                        ),
                      ],
                      LoomCallControl(
                        key: const ValueKey('group-call-leave'),
                        label: tr(context, 'Leave', 'خروج'),
                        tooltip: tr(context, 'Leave call', 'خروج از تماس'),
                        destructive: true,
                        onPressed: onLeave,
                        icon: LoomIcons.call_end_rounded,
                      ),
                      if (admin)
                        LoomCallControl(
                          key: const ValueKey('group-call-end'),
                          label: tr(context, 'End', 'پایان'),
                          tooltip: tr(
                            context,
                            'End call for everyone',
                            'پایان تماس برای همه',
                          ),
                          destructive: true,
                          onPressed: ready
                              ? () => onControl('end', null)
                              : null,
                          icon: LoomIcons.stop_circle_outlined,
                        ),
                    ];
                    final columns =
                        (box.maxWidth / controls.length < 62 ||
                                MediaQuery.textScalerOf(context).scale(12) >
                                    15) &&
                            controls.length > 3
                        ? 3
                        : controls.length;
                    final width =
                        (box.maxWidth - LoomSpacing.xs * (columns - 1)) /
                        columns;
                    return Wrap(
                      spacing: LoomSpacing.xs,
                      runSpacing: LoomSpacing.sm,
                      alignment: WrapAlignment.center,
                      children: [
                        for (final control in controls)
                          SizedBox(width: width, child: control),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// AppBar title with a live elapsed-duration line for an active group call.
class _GroupCallTitleWithDuration extends StatefulWidget {
  const _GroupCallTitleWithDuration({required this.title, required this.calls});

  final String title;
  final LoomGroupCallController calls;

  @override
  State<_GroupCallTitleWithDuration> createState() =>
      _GroupCallTitleWithDurationState();
}

class _GroupCallTitleWithDurationState
    extends State<_GroupCallTitleWithDuration> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String get _duration {
    final d = widget.calls.connectedDuration;
    final h = d.inHours;
    final m = d.inMinutes.remainder(60);
    final s = d.inSeconds.remainder(60);
    return h > 0
        ? '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}'
        : '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      Text(
        _duration,
        maxLines: 1,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
          color: context.loom.connectivity,
          fontFeatures: [const FontFeature.tabularFigures()],
        ),
      ),
    ],
  );
}

/// Compact encryption verification pill shown while a group call is
/// connected. Every member derives the same digits and emoji from the
/// exported MLS group call key; mismatching values mean the media path is
/// intercepted and the call should be ended.
class _GroupCallVerificationChip extends StatelessWidget {
  const _GroupCallVerificationChip({required this.digits, required this.emoji});

  final String digits;
  final List<String> emoji;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withAlphaFraction(.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withAlphaFraction(.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            LoomIcons.lock_outline_rounded,
            size: 13,
            color: Colors.white70,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              tr(
                context,
                'Encryption check — everyone must see:',
                'تأیید رمزنگاری — همه باید ببینند:',
              ),
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Colors.white60, fontSize: 11),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            digits,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 3,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
          if (emoji.isNotEmpty) ...[
            const SizedBox(width: 5),
            Text(emoji.join(' '), style: const TextStyle(fontSize: 13)),
          ],
        ],
      ),
    );
  }
}

class LoomActiveGroupCallBanner extends StatefulWidget {
  const LoomActiveGroupCallBanner(this.id, {super.key});
  final String id;
  @override
  State<LoomActiveGroupCallBanner> createState() => _ActiveCallBannerState();
}

class _ActiveCallBannerState extends State<LoomActiveGroupCallBanner> {
  Timer? timer;
  bool checking = false;
  String? kind, joinId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(check());
    });
    timer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => unawaited(check()),
    );
  }

  Future<void> check() async {
    if (checking ||
        LoomAppLock.instance.locked ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed ||
        ModalRoute.of(context)?.isCurrent != true) {
      return;
    }
    final calls = context
        .getInheritedWidgetOfExactType<LoomGroupCallScope>()
        ?.notifier;
    if (calls == null || calls.isActive || !calls.groups.ready) return;
    checking = true;
    String? next;
    try {
      final call = (await calls.inspect(widget.id)).call;
      if (call?.phase == 'active') {
        next = call!.kind;
        joinId = call.id;
      }
    } catch (_) {
      return;
    } finally {
      checking = false;
    }
    if (mounted && next != kind) setState(() => kind = next);
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (kind == null ||
        LoomGroupCallScope.maybeOf(context)?.isActive != false) {
      return const SizedBox.shrink();
    }
    final video = kind == 'video';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: LoomGlassSurface(
        radius: LoomRadii.navigation,
        child: ListTile(
          dense: true,
          leading: Icon(
            video ? LoomIcons.videocam_outlined : LoomIcons.call_outlined,
            color: context.loom.connectivity,
          ),
          title: Text(
            video
                ? tr(context, 'Live video call', 'تماس تصویری در جریان است')
                : tr(context, 'Live voice call', 'تماس صوتی در جریان است'),
          ),
          trailing: Text(tr(context, 'Join call', 'ورود به تماس')),
          onTap: () => showLoomGroupCall(context, widget.id, joinId: joinId),
        ),
      ),
    );
  }
}
