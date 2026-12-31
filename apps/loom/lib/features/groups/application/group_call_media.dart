import 'dart:async';
import 'dart:io';

import 'package:loom_calls/loom_calls.dart' show LoomProjection;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' as rtc;
import 'package:logging/logging.dart' as logging;
import 'package:livekit_client/livekit_client.dart' as lk;

import 'group_call_models.dart';
import 'group_call_subscription.dart';

import 'package:flutter/services.dart';

// LiveKit 2.13 sets the level of a child logger. Without hierarchical
// logging, package:logging throws UnsupportedError before signaling starts.
void configureGroupMediaLogging() {
  logging.hierarchicalLoggingEnabled = true;
  lk.disableLogging();
}

abstract class LoomGroupCallMedia extends ChangeNotifier {
  bool get connected;
  bool get supportsSpeakerphone => true;
  bool get revocationFailed => false;
  bool get microphoneEnabled;
  bool get cameraEnabled;
  Set<String> get speakers;
  Future<void> connect(Uri uri, String token, Uint8List key);
  Future<void> applyPolicy(LoomGroupCallSnapshot call, String ownId);
  Future<void> microphone(bool enabled);
  Future<void> camera(bool enabled);
  Future<void> speakerphone(bool enabled);
  Future<void> switchCamera();
  Widget? video(String participantId);
  Future<void> close();
}

class LoomLiveKitGroupCallMedia extends LoomGroupCallMedia {
  // Only probe the already validated Home Node. Never follow a redirect
  // with an admission token or put it in a query string.
  static Future<int> validateRoute(Uri route, String token) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
    try {
      return await (() async {
        final request = await client.getUrl(
          route.replace(
            scheme: route.scheme == 'wss' ? 'https' : 'http',
            path: '${route.path}/rtc/validate',
          ),
        );
        request.followRedirects = false;
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
        final response = await request.close();
        return response.statusCode;
      })().timeout(const Duration(seconds: 2));
    } on HandshakeException {
      return -1;
    } catch (_) {
      return 0;
    } finally {
      client.close(force: true);
    }
  }

  lk.RTCConfiguration _rtc = const lk.RTCConfiguration();

  void configureRelay(Object? raw) {
    // Older Nodes send no relay. Leave the SFU's ICE defaults intact then.
    if (raw is! List || raw.length != 1 || raw.first is! Map) return;
    final entry = raw.first as Map;
    final urls = entry['urls'],
        username = entry['username'],
        credential = entry['credential'];
    if (urls is! List ||
        urls.isEmpty ||
        urls.length > 16 ||
        username is! String ||
        username.isEmpty ||
        credential is! String ||
        credential.isEmpty ||
        !urls.every(
          (u) =>
              u is String &&
              u.length <= 512 &&
              RegExp(
                r'^turns?:[a-zA-Z0-9.\-\[\]:]+(\?transport=(tcp|udp))?$',
              ).hasMatch(u),
        )) {
      return;
    }
    _rtc = lk.RTCConfiguration(
      iceServers: [
        lk.RTCIceServer(
          urls: List<String>.from(urls),
          username: username,
          credential: credential,
        ),
      ],
    );
  }

  lk.Room? _room;
  // A local participant is created from the LiveKit JoinResponse.
  bool get receivedJoin => _room?.localParticipant != null;
  bool get awaitingSignal => !_closed && _awaitingSignal && !receivedJoin;
  bool _awaitingSignal = false;
  lk.BaseKeyProvider? _keys;
  lk.EventsListener<lk.RoomEvent>? _events;
  LoomGroupCallSnapshot? _policy;
  String? _own;
  bool _closed = false, _syncing = false, _encryptionReady = false;
  int _generation = 0;
  bool _subscriptionDirty = false;
  bool _revocationFailed = false;
  @override
  bool get revocationFailed => _revocationFailed;
  final _requested = <String>{};
  bool _audioRouteAvailable = true;
  @override
  bool get supportsSpeakerphone =>
      _audioRouteAvailable &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);
  @override
  bool get connected =>
      !_closed && _room?.connectionState == lk.ConnectionState.connected;
  @override
  bool get microphoneEnabled =>
      _room?.localParticipant?.isMicrophoneEnabled() ?? false;
  @override
  bool get cameraEnabled => _room?.localParticipant?.isCameraEnabled() ?? false;
  @override
  Set<String> get speakers =>
      _room?.activeSpeakers.map((p) => p.identity).toSet() ?? {};
  @override
  Future<void> connect(Uri uri, String token, Uint8List key) async {
    if (_closed || _room != null || key.length != 32 || kIsWeb) {
      throw StateError('Encrypted media unavailable');
    }
    final generation = _generation;
    var stage = 'Encrypted media unavailable';
    try {
      configureGroupMediaLogging();
      final keys = await lk.BaseKeyProvider.create(
        sharedKey: true,
        keyRingSize: 1,
        ratchetWindowSize: 0,
        failureTolerance: 0,
        uncryptedMagicBytes: '',
        discardFrameWhenCryptorNotReady: true,
      );
      if (_closed || generation != _generation) {
        await keys.keyProvider.dispose();
        throw StateError('Call closed');
      }
      _keys = keys;
      // The provider owns and clears its copy. A failed route must not
      // mutate the admitted key needed for the same-node fallback.
      await keys.setRawKey(Uint8List.fromList(key));
      if (_closed || generation != _generation) {
        throw StateError('Call closed');
      }
      final room = lk.Room(
        roomOptions: lk.RoomOptions(
          adaptiveStream: true,
          dynacast: true,
          encryption: lk.E2EEOptions(keyProvider: keys),
          defaultVideoPublishOptions: const lk.VideoPublishOptions(
            videoCodec: 'vp8',
            simulcast: true,
          ),
          defaultCameraCaptureOptions: const lk.CameraCaptureOptions(
            params: lk.VideoParameters(
              dimensions: lk.VideoDimensions(640, 360),
              encoding: lk.VideoEncoding(maxBitrate: 500000, maxFramerate: 24),
            ),
          ),
        ),
      );
      _room = room;
      room.addListener(_changed);
      _events = room.createListener();
      _events!.on<lk.LocalTrackUnpublishedEvent>((event) {
        if (event.publication.source == lk.TrackSource.screenShareVideo) {
          unawaited(_stopProjection());
        }
      });
      _events!.on<lk.TrackPublishedEvent>((_) => unawaited(_subscriptions()));
      _events!.on<lk.TrackUnsubscribedEvent>(
        (e) => _requested.remove(e.publication.sid),
      );
      _events!.on<lk.TrackSubscriptionExceptionEvent>((event) {
        if (event.sid != null) {
          _requested.remove(event.sid);
        } else {
          _requested.clear();
        }
      });
      _events!.on<lk.ParticipantPermissionsUpdatedEvent>(
        (_) => unawaited(_subscriptions()),
      );
      _events!.on<lk.TrackSubscriptionPermissionChangedEvent>(
        (_) => unawaited(_subscriptions()),
      );
      _events!.on<lk.RoomReconnectedEvent>((_) {
        _requested.clear();
        unawaited(_subscriptions());
      });
      // SDK skips native frame cryptors for unencrypted/AV1 tracks. Never
      // auto-subscribe: require both current admission and supported encryption.
      stage = 'Media signaling failed';
      _awaitingSignal = true;
      await room.connect(
        uri.toString(),
        token,
        connectOptions: lk.ConnectOptions(
          autoSubscribe: false,
          rtcConfiguration: _rtc,
        ),
      );
      stage = 'Encrypted media unavailable';
      _awaitingSignal = false;
      if (_closed || generation != _generation || room.e2eeManager == null) {
        throw StateError('Encrypted media unavailable');
      }
      await room.setE2EEEnabled(true);
      if (_closed || generation != _generation) throw StateError('Call closed');
      stage = 'Media transport failed';
      _encryptionReady = true;
      await _subscriptions();
      // Output routing is optional; unsupported desktop speakerphone methods
      // must never tear down an otherwise encrypted, authorized connection.
      try {
        await speakerphone(true).timeout(const Duration(seconds: 2));
      } on TimeoutException {
        _audioRouteAvailable = false;
      } on MissingPluginException {
        _audioRouteAvailable = false;
      } on PlatformException {
        _audioRouteAvailable = false;
      }
      notifyListeners();
    } catch (error) {
      final joined = receivedJoin;
      final wasClosed = _closed;
      // close detaches listeners and invalidates the generation synchronously.
      // Native disconnect can wait on the very socket that just failed.
      unawaited(close().catchError((Object _) {}));
      if (error is lk.MediaConnectException) {
        throw StateError('Media transport failed');
      }
      if (error is lk.ConnectException &&
          (error.statusCode == 401 || error.statusCode == 403)) {
        throw StateError('Media access rejected');
      }
      if (error is lk.ConnectException) {
        throw StateError(
          joined ? 'Media transport failed' : 'Media signaling failed',
        );
      }
      if (error is lk.LiveKitE2EEException) {
        throw StateError('Encrypted media unavailable');
      }
      if (wasClosed) throw StateError('Call closed');
      throw StateError(
        joined && stage == 'Media signaling failed'
            ? 'Media transport failed'
            : stage,
      );
    }
  }

  bool _projecting = false;
  bool get sharing => _room?.localParticipant?.isScreenShareEnabled() ?? false;

  Future<void> _stopProjection() async {
    if (!_projecting) return;
    _projecting = false;
    await LoomProjection.stop();
  }

  Future<void> toggleScreen() async {
    final local = _room?.localParticipant;
    if (local == null || _closed) return;
    if (sharing) {
      await local.setScreenShareEnabled(false);
      await _stopProjection();
      return;
    }
    bool allowed() =>
        !_closed &&
        connected &&
        _policy?.participants.any((p) => p.id == _own && p.camera) == true;
    if (!allowed() || !await LoomProjection.start()) return;
    _projecting = true;
    try {
      if (!allowed()) return;
      await local.setScreenShareEnabled(true, captureScreenAudio: false);
      if (!allowed()) await local.setScreenShareEnabled(false);
    } finally {
      if (!sharing) await _stopProjection();
      if (!_closed) notifyListeners();
    }
  }

  void _changed() {
    if (_closed) {
      return;
    }
    unawaited(_subscriptions());
    notifyListeners();
  }

  @override
  Future<void> applyPolicy(LoomGroupCallSnapshot call, String ownId) async {
    _policy = call;
    _own = ownId;
    final own = call.participants.where((p) => p.id == ownId).firstOrNull;
    if (own == null || call.phase != 'active') {
      await close();
      return;
    }
    if (!own.microphone && microphoneEnabled) {
      await microphone(false);
    }
    if (!own.camera && sharing) await toggleScreen();
    if (!own.camera && cameraEnabled) {
      await camera(false);
    }
    await _subscriptions();
  }

  bool _encrypted(lk.RemoteTrackPublication p) =>
      p.encryptionType == lk.EncryptionType.kGcm &&
      ((p.source == lk.TrackSource.microphone &&
              p.mimeType.toLowerCase() == 'audio/opus') ||
          ((p.source == lk.TrackSource.camera ||
                  p.source == lk.TrackSource.screenShareVideo) &&
              ['video/vp8', 'video/h264'].contains(p.mimeType.toLowerCase())));
  Future<void> _subscriptions() async {
    final room = _room, policy = _policy;
    if (_syncing) {
      _subscriptionDirty = true;
      return;
    }
    if (_closed ||
        room == null ||
        policy == null ||
        !_encryptionReady ||
        !connected) {
      return;
    }
    _syncing = true;
    try {
      final own = policy.participants.where((p) => p.id == _own).firstOrNull;
      for (final peer in room.remoteParticipants.values.toList()) {
        final sender = policy.participants
            .where((p) => p.id == peer.identity)
            .firstOrNull;
        for (final publication in peer.trackPublications.values.toList()) {
          if (_closed || _policy != policy) {
            return;
          }
          try {
            await syncLoomGroupTrack(
              publication,
              _requested,
              authorized:
                  own?.subscribe == true &&
                  room.localParticipant?.permissions.canSubscribe == true &&
                  own?.state == 'connected' &&
                  allowedGroupSource(sender, publication.source) &&
                  _encrypted(publication),
            );
          } on GroupTrackRevocationFailed {
            if (!_closed) {
              _revocationFailed = true;
              notifyListeners();
            }
            return;
          } catch (_) {
            /* A later grant/policy refresh retries the request. */
          }
        }
      }
    } finally {
      _syncing = false;
      if (_subscriptionDirty) {
        _subscriptionDirty = false;
        unawaited(_subscriptions());
      }
    }
  }

  @override
  Future<void> microphone(bool enabled) async {
    if (_closed) {
      return;
    }
    final own = _policy?.participants.where((p) => p.id == _own).firstOrNull;
    if (enabled && (own?.microphone != true || !connected)) {
      throw StateError('Speaking permission required');
    }
    await _room?.localParticipant?.setMicrophoneEnabled(enabled);
    if (!_closed) {
      notifyListeners();
    }
  }

  @override
  Future<void> camera(bool enabled) async {
    if (_closed) {
      return;
    }
    final own = _policy?.participants.where((p) => p.id == _own).firstOrNull;
    if (enabled && (own?.camera != true || !connected)) {
      throw StateError('Camera permission required');
    }
    await _room?.localParticipant?.setCameraEnabled(enabled);
    if (!_closed) {
      notifyListeners();
    }
  }

  @override
  Future<void> speakerphone(bool enabled) => supportsSpeakerphone
      ? rtc.Helper.setSpeakerphoneOn(enabled)
      : Future<void>.value();
  bool _switchingCamera = false;

  @override
  Future<void> switchCamera() async {
    if (_closed || _switchingCamera) return;
    final track = _room?.localParticipant?.videoTrackPublications
        .where((p) => p.source == lk.TrackSource.camera)
        .firstOrNull
        ?.track;
    if (track is! lk.LocalVideoTrack) return;
    _switchingCamera = true;
    try {
      await track.setCameraPosition(
        track.currentOptions is lk.CameraCaptureOptions &&
                (track.currentOptions as lk.CameraCaptureOptions)
                        .cameraPosition ==
                    lk.CameraPosition.front
            ? lk.CameraPosition.back
            : lk.CameraPosition.front,
      );
    } finally {
      _switchingCamera = false;
    }
  }

  @override
  Widget? video(String id) {
    final room = _room;
    if (_closed || room == null || !_encryptionReady) {
      return null;
    }
    final ownIdentity = room.localParticipant?.identity;
    final isLocal = id == ownIdentity;
    if (isLocal) {
      final track = room.localParticipant?.videoTrackPublications
          .where(
            (p) =>
                p.source == lk.TrackSource.camera &&
                !p.muted &&
                p.encryptionType == lk.EncryptionType.kGcm,
          )
          .firstOrNull
          ?.track;
      // Local preview mirrors like a physical mirror; remote tiles must not.
      return track != null
          ? lk.VideoTrackRenderer(
              track,
              fit: lk.VideoViewFit.cover,
              mirrorMode: lk.VideoViewMirrorMode.mirror,
            )
          : null;
    }
    final policy = _policy;
    if (policy == null ||
        policy.phase != 'active' ||
        room.localParticipant?.permissions.canSubscribe != true ||
        !policy.participants.any(
          (p) => p.id == _own && p.state == 'connected' && p.subscribe,
        )) {
      return null;
    }
    final sender = policy.participants.where((p) => p.id == id).firstOrNull;
    final videos = room.remoteParticipants[id]?.videoTrackPublications.where(
      (p) =>
          !p.muted &&
          p.track != null &&
          p.subscriptionAllowed &&
          allowedGroupSource(sender, p.source) &&
          _encrypted(p),
    );
    final screen = videos
        ?.where((p) => p.source == lk.TrackSource.screenShareVideo)
        .firstOrNull;
    final track =
        screen?.track ??
        videos
            ?.where((p) => p.source == lk.TrackSource.camera)
            .firstOrNull
            ?.track;
    return track != null
        ? lk.VideoTrackRenderer(
            track,
            fit: screen == null
                ? lk.VideoViewFit.cover
                : lk.VideoViewFit.contain,
            mirrorMode: lk.VideoViewMirrorMode.off,
          )
        : null;
  }

  Future<void> _destroyKeys() async {
    final keys = _keys;
    _keys = null;
    keys?.sharedKey?.fillRange(0, keys.sharedKey!.length, 0);
    await keys?.keyProvider.dispose();
  }

  @override
  Future<void> close() async {
    if (_closed) {
      return;
    }
    _closed = true;
    _encryptionReady = false;
    ++_generation;
    final room = _room;
    _room = null;
    room?.removeListener(_changed);
    try {
      final events = _events;
      _events = null;
      try {
        await events?.dispose();
      } finally {
        await Future.wait<void>([
          _stopProjection(),
          if (room != null) room.disconnect(),
        ]);
      }
    } finally {
      try {
        await room?.dispose();
      } finally {
        await _destroyKeys();
      }
    }
    _policy = null;
    _own = null;
    _requested.clear();
  }
}
