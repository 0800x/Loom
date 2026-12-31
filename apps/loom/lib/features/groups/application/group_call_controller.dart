import 'dart:async';
import 'dart:typed_data';

import 'package:loom_calls/loom_calls.dart' show LoomCallVerification;
import 'package:loom_crypto_bridge/loom_crypto_bridge.dart';
import 'package:loom_models/loom_models.dart';
import 'package:loom_protocol/loom_protocol.dart';
import 'package:flutter/widgets.dart';

import '../../calls/application/call_platform_bridge.dart';
import '../../media/application/playback_controller.dart';
import 'groups_controller.dart';
import 'group_call_models.dart';
import 'group_call_media.dart';

class LoomGroupCallLobby {
  const LoomGroupCallLobby(
    this.available,
    this.video,
    this.maximum,
    this.call, [
    this.memberStart,
  ]);
  final bool? memberStart;
  final bool available, video;
  final int maximum;
  final LoomGroupCallSnapshot? call;
}

enum LoomGroupCallPhase { idle, joining, connected, ending }

class LoomGroupCallController extends ChangeNotifier {
  LoomGroupCallController({
    required this.groups,
    required this.otherCallActive,
    LoomGroupCallMedia Function()? mediaFactory,
    LoomCallPlatformBridge? platform,
    Future<int> Function(Uri, String)? routeProbe,
    this.firstSignalBudget = const Duration(seconds: 11),
    this.heartbeatInterval = const Duration(seconds: 2),
    this.authorizationTimeout = const Duration(seconds: 8),
  }) : _probe =
           routeProbe ??
           (mediaFactory == null
               ? LoomLiveKitGroupCallMedia.validateRoute
               : null),
       _factory = mediaFactory ?? LoomLiveKitGroupCallMedia.new,
       _platform = platform ?? LoomCallPlatformBridge() {
    groups.addListener(_groupsChanged);
    LoomAppLock.instance.addListener(_locked);
  }
  final LoomGroupsController groups;
  final bool Function() otherCallActive;
  final LoomGroupCallMedia Function() _factory;
  final Future<int> Function(Uri, String)? _probe;
  final LoomCallPlatformBridge _platform;
  final Duration firstSignalBudget;
  final Duration heartbeatInterval, authorizationTimeout;
  LoomGroupCallPhase phase = LoomGroupCallPhase.idle;
  LoomGroupCallSnapshot? call;
  LoomGroupCallMedia? media;
  String? activeGroupId, ownParticipantId, error;
  bool busy = false, speakerEnabled = true, _disposed = false, _polling = false;
  int _generation = 0;
  Timer? _heartbeat, _watchdog;
  DateTime? _lastAuthorized, _admissionDeadline;

  /// Client-side join instant; powers the in-call duration readout.
  DateTime? connectedAt;

  /// End-to-end encryption check derived from the exported MLS group call
  /// key: every legitimate member derives the same digits and emoji at the
  /// same epoch and can compare them inside the call.
  String? encryptionDigits;
  List<String>? encryptionEmoji;
  Duration get connectedDuration => connectedAt == null
      ? Duration.zero
      : DateTime.now().difference(connectedAt!);
  Uint8List? _connectingKey;
  Future<void>? _leaving;
  Future<void> _mediaTail = Future.value();
  String? _nativeActivity;
  bool get isActive => phase != LoomGroupCallPhase.idle;
  LoomGroupState? get group =>
      groups.groups.where((g) => g.id == activeGroupId).firstOrNull;
  LoomGroupCallParticipant? get own =>
      call?.participants.where((p) => p.id == ownParticipantId).firstOrNull;
  void _guard(int generation) {
    if (_disposed || LoomAppLock.instance.locked || generation != _generation) {
      throw StateError('Call closed');
    }
  }

  Future<LoomGroupCallSnapshot?> _decode(String id, Object? raw) async {
    if (raw == null) {
      return null;
    }
    final json = Map<String, Object?>.from(raw as Map);
    var group = groups.groups.where((g) => g.id == id).firstOrNull;
    if (group == null ||
        (json['phase'] == 'active' && group.epoch != json['epoch'])) {
      await groups.synchronize();
      group = groups.groups.where((g) => g.id == id).firstOrNull;
    }
    if (group == null ||
        (json['phase'] == 'active' && group.epoch != json['epoch'])) {
      throw StateError('Group keys changed');
    }
    return LoomGroupCallSnapshot.fromJson(json, group);
  }

  Future<LoomGroupCallLobby> inspect(String id) async {
    final r = await groups.callRequest(id, '');
    return LoomGroupCallLobby(
      r['available'] == true,
      r['video'] != false,
      r['maximum'] as int? ?? 16,
      await _decode(id, r['call']),
      r['memberStart'] as bool?,
    );
  }

  Uri _uri(Object? raw) {
    final uri = raw is String ? Uri.tryParse(raw) : null,
        endpoint = groups.onboarding.nodes.selectedEndpoint;
    final local =
        endpoint?.scheme == 'http' &&
        ['localhost', '127.0.0.1', '::1'].contains(endpoint?.host);
    final home = groups.onboarding.receipt?.homeNode.toLowerCase();
    if (uri == null ||
        uri.userInfo.isNotEmpty ||
        uri.hasQuery ||
        uri.hasFragment ||
        uri.path != '/conference' ||
        (uri.scheme != 'wss' && !(local && uri.scheme == 'ws')) ||
        (uri.authority.toLowerCase() != home &&
            !(local && uri.authority == endpoint?.authority))) {
      throw StateError('Unsafe media endpoint');
    }
    return uri;
  }

  Future<bool> join(
    String id, {
    String? startKind,
    String? expectedCallId,
    String mode = 'open',
  }) async {
    if (_disposed || isActive || LoomAppLock.instance.locked) {
      return false;
    }
    if (otherCallActive()) {
      error = 'other_call';
      notifyListeners();
      return false;
    }
    final generation = ++_generation;
    var stage = 'audio_setup';
    Uint8List? key;
    activeGroupId = id;
    phase = LoomGroupCallPhase.joining;
    busy = true;
    error = null;
    speakerEnabled = true;
    notifyListeners();
    try {
      await LoomPlaybackController.pauseAll();
      _guard(generation);
      stage = 'node_request';
      final r = startKind == null
          ? await groups.callRequest(id, '')
          : await groups.callRequest(id, 'start', {
              'kind': startKind,
              'mode': mode,
            });
      _guard(generation);
      stage = 'snapshot';
      final selected = await _decode(id, r['call']);
      _guard(generation);
      if (selected == null ||
          selected.phase != 'active' ||
          (expectedCallId != null && expectedCallId != selected.id)) {
        throw StateError('No active call');
      }
      call = selected;
      stage = 'keys_changed';
      key = await groups.exportCallKey(id, selected.id, selected.epoch);
      _guard(generation);
      final verification = await LoomCallVerification.fromGroupCallKey(
        selected.id,
        key,
      );
      _guard(generation);
      encryptionDigits = verification.digits;
      encryptionEmoji = verification.emoji;
      _connectingKey = key;
      stage = 'admission';
      final joined = await groups.callRequest(id, 'join', {
        'callId': selected.id,
      });
      _guard(generation);
      final admission = await _decode(id, joined['call']);
      _guard(generation);
      if (admission == null ||
          admission.phase != 'active' ||
          admission.id != selected.id ||
          admission.epoch != selected.epoch ||
          admission.revision < selected.revision) {
        throw StateError('Call changed');
      }
      call = admission;
      ownParticipantId = joined['participantId'] as String;
      if (own?.accountId != groups.ownAccountId ||
          own?.deviceId != groups.ownDeviceId) {
        throw StateError('Membership mismatch');
      }
      final token = joined['token'];
      if (token is! String || token.isEmpty || token.length > 8192) {
        throw StateError('Invalid call token');
      }
      stage = 'endpoint';
      final primary = _uri(joined['url']);
      final routes = [
        primary,
        if (joined['realtimeConference'] == true)
          primary.replace(path: '/realtime/v1/conference'),
      ];
      _lastAuthorized = DateTime.now();
      _admissionDeadline = DateTime.now().add(const Duration(seconds: 30));
      _heartbeat = Timer.periodic(heartbeatInterval, (_) => unawaited(_poll()));
      _watchdog = Timer.periodic(const Duration(milliseconds: 500), (_) {
        final last = _lastAuthorized;
        if (isActive &&
            last != null &&
            DateTime.now().difference(last) > authorizationTimeout) {
          unawaited(leave(reason: 'authorization_lost'));
        }
      });
      // Both paths share the same admission and deadline. Never retry
      // an authorization, encryption or ICE rejection on a different path.
      stage = 'media_signal';
      final elapsed = Stopwatch()..start();
      final probe = _probe;
      if (probe != null && routes.length == 2) {
        final statuses = await Future.wait(
          routes.map((uri) => probe(uri, token)),
        );
        _guard(generation);
        // Prefer a confirmed path if a proxy only forwards realtime.
        // Validation never grants admission. WebSocket auth remains mandatory.
        if (statuses.first != 200 &&
            statuses.last == 200 &&
            ![401, 403].contains(statuses.first)) {
          routes.removeAt(0);
        } else if (statuses.every((v) => v == -1)) {
          throw StateError('Media TLS failed');
        } else if (statuses.every((v) => v == 404 || v == 405)) {
          throw StateError('Media routes missing');
        }
      }
      for (final uri in routes) {
        _guard(generation);
        stage = 'media_init';
        final next = _factory();
        if (next is LoomLiveKitGroupCallMedia) {
          stage = 'media_relay';
          next.configureRelay(joined['relay']);
        }
        media = next;
        next.addListener(_mediaChanged);
        final remaining = const Duration(seconds: 26) - elapsed.elapsed;
        if (remaining <= Duration.zero) {
          throw StateError('Media signaling failed');
        }
        try {
          stage = 'media_sdk';
          final connection = next.connect(uri, token, key);
          final attempt = uri != routes.last && firstSignalBudget < remaining
              ? firstSignalBudget
              : remaining;
          await connection.timeout(
            attempt,
            onTimeout: () async {
              _guard(generation);
              if (next is! LoomLiveKitGroupCallMedia || next.awaitingSignal) {
                throw StateError('Media signaling failed');
              }
              // Never reopen an admitted room while ICE or encryption starts.
              final left = const Duration(seconds: 26) - elapsed.elapsed;
              if (left > Duration.zero) {
                await connection.timeout(
                  left,
                  onTimeout: () => throw StateError(
                    next.receivedJoin
                        ? 'Media transport failed'
                        : 'Media setup timed out',
                  ),
                );
                return;
              }
              throw StateError(
                next.receivedJoin
                    ? 'Media transport failed'
                    : 'Media setup timed out',
              );
            },
          );
          break;
        } catch (failure) {
          _guard(generation);
          if (failure is! StateError ||
              (failure.message != 'Media signaling failed' &&
                  failure.message != 'Media connection failed')) {
            rethrow;
          }
          if (uri == routes.last ||
              elapsed.elapsed >= const Duration(seconds: 22)) {
            rethrow;
          }
          next.removeListener(_mediaChanged);
          media = null;
          // The old instance is invalidated before starting a fresh route.
          unawaited(next.close().catchError((Object _) {}));
          _guard(generation);
        }
      }
      _guard(generation);
      stage = 'keys_changed';
      key.fillRange(0, key.length, 0);
      _connectingKey = null;
      stage = 'audio_setup';
      phase = LoomGroupCallPhase.connected;
      connectedAt = DateTime.now();
      busy = false;
      await _poll();
      _guard(generation);
      await _native();
      notifyListeners();
      return true;
    } catch (failure) {
      if (!_disposed && generation == _generation) {
        final code = _safe(failure);
        error = code == 'unavailable' ? stage : code;
        await leave();
      }
      return false;
    } finally {
      key?.fillRange(0, key.length, 0);
      if (identical(_connectingKey, key)) {
        _connectingKey = null;
      }
    }
  }

  String failureCode(Object failure) {
    final code = _safe(failure);
    return code == 'unavailable' ? 'node_request' : code;
  }

  String _safe(Object failure) {
    if (failure is TimeoutException) return 'node_timeout';
    if (failure is FormatException || failure is TypeError) return 'snapshot';
    if (failure is StateError) {
      switch (failure.message) {
        case 'Call changed':
          return 'changed';
        case 'Membership mismatch':
        case 'Invalid call token':
          return 'media_denied';
        case 'Group keys changed':
        case 'Group call key unavailable':
        case 'Group call membership unavailable':
          return 'keys_changed';
        case 'Media access rejected':
          return 'media_denied';
        case 'Media signaling failed':
          return 'media_signal';
        case 'Media transport failed':
          return 'media_ice';
        case 'Media setup timed out':
          return 'media_setup';
        case 'Media TLS failed':
          return 'media_tls';
        case 'Media routes missing':
          return 'media_path';
        case 'Call closed':
          return 'media_closed';
        case 'Media connection failed':
          return 'media_connect';
        case 'Unsafe media endpoint':
          return 'endpoint';
        case 'Encrypted media unavailable':
          return 'media_unavailable';
        case 'No active call':
          return 'changed';
      }
    }
    if (failure is LoomGroupProtocolException) {
      return switch (failure.code) {
        'group_call_member_required' => 'keys_changed',
        'group_call_participant_unavailable' => 'admission',
        'group_call_token' => 'media_denied',
        'not_found' => 'server_update_required',
        'group_call_transport_unavailable' => 'transport',
        'group_paused' => 'paused',
        'video_calls_disabled' => 'video_disabled',
        'group_calls_not_configured' => 'not_configured',
        'group_call_removed' => 'removed',
        'group_call_join_locked' => 'join_locked',
        'group_call_full' => 'full',
        'group_call_other_device' => 'other_device',
        'group_call_changed' || 'group_call_exists' => 'changed',
        'group_call_admin_required' ||
        'group_call_owner_required' => 'permission_required',
        'rate_limited' || 'group_call_request_rate_limited' => 'rate_limited',
        _ => switch (failure.status) {
          401 || 403 => 'media_denied',
          409 => 'changed',
          429 => 'rate_limited',
          >= 500 => 'transport',
          _ => 'node_request',
        },
      };
    }
    return 'unavailable';
  }

  Future<void> _enforcePolicy(
    LoomGroupCallSnapshot next,
    int generation,
  ) async {
    try {
      await media?.applyPolicy(next, ownParticipantId!);
    } catch (_) {
      _guard(generation);
      await leave(reason: 'media_denied');
      rethrow;
    }
    _guard(generation);
  }

  Future<void> _poll() async {
    if (_polling ||
        !isActive ||
        call == null ||
        activeGroupId == null ||
        phase == LoomGroupCallPhase.ending) {
      return;
    }
    _polling = true;
    final generation = _generation;
    try {
      final r = await groups.callRequest(activeGroupId!, 'heartbeat', {
        'callId': call!.id,
      });
      _guard(generation);
      final next = await _decode(activeGroupId!, r['call']);
      _guard(generation);
      if (next == null ||
          next.phase != 'active' ||
          next.id != call!.id ||
          next.epoch != call!.epoch) {
        await leave(reason: 'ended');
        return;
      }
      // A late heartbeat must not undo newer grants or renew the lease.
      if (next.revision < call!.revision) return;
      call = next;
      _lastAuthorized = DateTime.now();
      if (own?.accountId != groups.ownAccountId ||
          own?.deviceId != groups.ownDeviceId) {
        await leave(reason: 'removed');
        return;
      }
      if (own!.state == 'connected') {
        _admissionDeadline = null;
      }
      if (_admissionDeadline != null &&
          DateTime.now().isAfter(_admissionDeadline!)) {
        await leave(reason: 'admission_timeout');
        return;
      }
      await _enforcePolicy(next, generation);
      await _native();
      notifyListeners();
    } catch (failure) {
      if (!_disposed &&
          generation == _generation &&
          failure is LoomGroupProtocolException &&
          [401, 403, 409, 423].contains(failure.status)) {
        await leave(reason: _safe(failure));
      }
    } finally {
      if (generation == _generation) {
        _polling = false;
      }
    }
  }

  void _mediaChanged() {
    if (!_disposed && isActive) {
      if (media?.revocationFailed == true) {
        unawaited(leave(reason: 'media_denied'));
        return;
      }
      notifyListeners();
    }
  }

  Future<bool> control(
    String action, {
    String? participantId,
    String? mode,
    bool? locked,
  }) async {
    if (busy || call == null || activeGroupId == null || !isActive) {
      return false;
    }
    final generation = _generation;
    busy = true;
    error = null;
    notifyListeners();
    try {
      final r = await groups.callRequest(activeGroupId!, 'control', {
        'callId': call!.id,
        'action': action,
        'expectedRevision': call!.revision,
        if (participantId != null) 'participantId': participantId,
        if (mode != null) 'mode': mode,
        if (locked != null) 'locked': locked,
      });
      _guard(generation);
      final next = await _decode(activeGroupId!, r['call']);
      _guard(generation);
      if (next == null || next.phase == 'ended') {
        await leave(reason: 'ended');
        return true;
      }
      if (next.id != call!.id || next.epoch != call!.epoch) {
        await leave(reason: 'changed');
        return false;
      }
      if (next.revision < call!.revision) return false;
      call = next;
      if (own?.accountId != groups.ownAccountId ||
          own?.deviceId != groups.ownDeviceId) {
        await leave(reason: 'removed');
        return false;
      }
      await _enforcePolicy(next, generation);
      await _native();
      return true;
    } catch (failure) {
      if (!_disposed && generation == _generation) {
        error = _safe(failure);
      }
      return false;
    } finally {
      if (!_disposed && generation == _generation) {
        busy = false;
        notifyListeners();
      }
    }
  }

  Future<void> _capture(Future<void> Function(LoomGroupCallMedia) action) {
    final generation = _generation,
        result = _mediaTail.then((_) async {
          if (_disposed ||
              generation != _generation ||
              LoomAppLock.instance.locked) {
            return;
          }
          final current = media;
          if (current == null || phase != LoomGroupCallPhase.connected) {
            return;
          }
          try {
            await action(current);
            _guard(generation);
            await _native();
          } catch (_) {
            if (!_disposed && generation == _generation) {
              error = 'media_permission';
              notifyListeners();
            }
          }
        });
    _mediaTail = result.then<void>(
      (_) {},
      onError: (Object _, StackTrace _) {},
    );
    return result;
  }

  Future<void> toggleMicrophone() =>
      _capture((m) => m.microphone(!m.microphoneEnabled));
  bool get sharingScreen {
    final current = media;
    return current is LoomLiveKitGroupCallMedia && current.sharing;
  }

  Future<void> toggleScreen() => _capture((m) async {
    if (m is LoomLiveKitGroupCallMedia) await m.toggleScreen();
  });

  Future<void> toggleCamera() => _capture((m) => m.camera(!m.cameraEnabled));
  bool _switchingCamera = false;

  Future<void> switchCamera() {
    // Rapid flips collapse into a single switch: a queued duplicate would
    // run right after the first and land back on the original lens.
    if (_switchingCamera) return Future<void>.value();
    _switchingCamera = true;
    final pending = _capture((m) => m.switchCamera());
    return pending.whenComplete(() => _switchingCamera = false);
  }

  Future<void> toggleSpeaker() => _capture((m) async {
    if (!m.supportsSpeakerphone) return;
    final enabled = !speakerEnabled;
    await m.speakerphone(enabled);
    speakerEnabled = enabled;
    if (!_disposed) {
      notifyListeners();
    }
  });
  Future<void> _native() async {
    if (phase != LoomGroupCallPhase.connected ||
        media == null ||
        call == null) {
      return;
    }
    final signature =
        '${call!.id}:${media!.microphoneEnabled}:${media!.cameraEnabled}';
    if (_nativeActivity == signature) {
      return;
    }
    _nativeActivity = signature;
    await _platform.startOngoing(
      callId: call!.id,
      peerName: group?.title ?? 'Group call',
      video: call!.kind == 'video',
      microphoneActive: media!.microphoneEnabled,
      cameraActive: media!.cameraEnabled,
    );
  }

  Future<void> leave({String? reason}) {
    if (_leaving != null) {
      return _leaving!;
    }
    if (!isActive) {
      return Future.value();
    }
    final id = activeGroupId, callId = call?.id, current = media;
    ++_generation;
    _polling = false;
    _mediaTail = Future.value();
    phase = LoomGroupCallPhase.ending;
    connectedAt = null;
    _heartbeat?.cancel();
    _heartbeat = null;
    _watchdog?.cancel();
    _watchdog = null;
    _connectingKey?.fillRange(0, _connectingKey!.length, 0);
    _connectingKey = null;
    current?.removeListener(_mediaChanged);
    media = null;
    if (reason != null) {
      error = reason;
    }
    if (!_disposed) {
      notifyListeners();
    }
    final future = () async {
      try {
        await current?.close().timeout(const Duration(seconds: 3));
      } catch (_) {
        /* continue teardown */
      }
      current?.dispose();
      try {
        await _platform.stopOngoing();
      } catch (_) {
        /* clear local state anyway */
      }
      _nativeActivity = null;
      if (id != null && callId != null && ownParticipantId != null) {
        try {
          await groups
              .callRequest(id, 'leave', {
                'callId': callId,
                'participantId': ownParticipantId,
              })
              .timeout(const Duration(seconds: 3));
        } catch (_) {
          /* The server lease expires if the network disappeared. */
        }
      }
      call = null;
      activeGroupId = null;
      ownParticipantId = null;
      encryptionDigits = null;
      encryptionEmoji = null;
      busy = false;
      phase = LoomGroupCallPhase.idle;
      if (!_disposed) {
        notifyListeners();
      }
    }();
    _leaving = future.whenComplete(() => _leaving = null);
    return _leaving!;
  }

  void _groupsChanged() {
    if (!isActive || call == null) {
      return;
    }
    final current = group;
    if (current == null ||
        current.epoch != call!.epoch ||
        !current.members.any((m) => m.deviceId == groups.ownDeviceId)) {
      unawaited(leave(reason: 'keys_changed'));
    }
  }

  void _locked() {
    if (LoomAppLock.instance.locked) {
      unawaited(leave(reason: 'locked'));
    }
  }

  @override
  void dispose() {
    _disposed = true;
    groups.removeListener(_groupsChanged);
    LoomAppLock.instance.removeListener(_locked);
    unawaited(leave());
    super.dispose();
  }
}

class LoomGroupCallScope extends InheritedNotifier<LoomGroupCallController> {
  const LoomGroupCallScope({
    required LoomGroupCallController controller,
    required super.child,
    super.key,
  }) : super(notifier: controller);
  static LoomGroupCallController of(BuildContext context) => maybeOf(context)!;
  static LoomGroupCallController? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<LoomGroupCallScope>()
      ?.notifier;
}
