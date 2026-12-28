import 'dart:async';
import 'dart:io';
import 'dart:convert';

import '../../calls/application/call_platform_bridge.dart';
import 'music_queue.dart';
import 'media_audio_route.dart';
import 'playback_volume.dart';
import 'music_system_publisher.dart';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:audio_metadata_reader/audio_metadata_reader.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show MethodChannel;

import 'package:loom_crypto_bridge/loom_crypto_bridge.dart';
import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:path_provider/path_provider.dart';

/// Separate music and voice sessions, independent of recycled chat rows/routes.
/// A private copy keeps the session alive when a decrypted chat row is disposed.
class LoomPlaybackController extends ChangeNotifier
    with WidgetsBindingObserver {
  LoomPlaybackController._({this._voiceSession = false}) {
    WidgetsBinding.instance.addObserver(this);
    LoomAppLock.instance.addListener(_lockChanged);
    if (_voiceSession && Platform.isAndroid) {
      final bridge = LoomCallPlatformBridge();
      var active = false;
      addListener(() {
        final next = playing && !music && !_blocked;
        if (next == active) return;
        active = next;
        unawaited(bridge.voicePlayback(active));
      });
    }
  }
  static int _focusEpoch = 0;
  static final instance = LoomPlaybackController._();
  static final voice = LoomPlaybackController._(voiceSession: true);
  final bool _voiceSession;
  final volume = LoomPlaybackVolume();
  final ValueNotifier<Duration> timeline = ValueNotifier(Duration.zero);
  Duration get position => timeline.value;
  set position(Duration value) => timeline.value = value;
  Duration _lastSystemPosition = Duration.zero;
  LoomMusicSystemPublisher? _systemPublisher;

  // ── Smooth timeline ──────────────────────────────────────────────────────
  // The decoder reports position at its own cadence (often slower than the
  // display refresh), which made the slider and waveform advance in visible
  // steps. A light interpolation clock now extrapolates between decoder
  // ticks so every consumer of [timeline] glides at ~20 Hz.
  Timer? _positionClock;
  Duration _positionAnchor = Duration.zero;
  DateTime _positionAnchorTime = DateTime.now();

  void _resetPositionAnchor([Duration? value]) {
    _positionAnchor = value ?? timeline.value;
    _positionAnchorTime = DateTime.now();
  }

  void _startPositionClock() {
    _positionClock ??= Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (!playing || _blocked) return;
      final elapsed = DateTime.now().difference(_positionAnchorTime);
      var next =
          _positionAnchor +
          Duration(microseconds: (elapsed.inMicroseconds * speed).round());
      if (duration > Duration.zero && next > duration) next = duration;
      if ((next - timeline.value).abs() >= const Duration(milliseconds: 40)) {
        timeline.value = next;
      }
    });
  }

  void _stopPositionClock() {
    _positionClock?.cancel();
    _positionClock = null;
  }

  static Future<void> pauseAll() async {
    ++_focusEpoch;
    await instance.pause();
    await voice.pause();
  }

  static Future<void> closeAll() async {
    await instance.close();
    await voice.close();
  }

  Future<void> Function()? _activeVideo;
  bool Function()? blockedByCall;
  bool get _blocked =>
      LoomAppLock.instance.locked ||
      ((_voiceSession ? instance.blockedByCall : blockedByCall)?.call() ??
          false);
  Future<bool> claimVideo(Future<void> Function() pauseVideo) async {
    ++_focusEpoch;
    final previous = _activeVideo;
    _activeVideo = pauseVideo;
    try {
      await _player?.pause();
      await voice.pause();
      if (previous != null && previous != pauseVideo) await previous();
      return _activeVideo == pauseVideo && !_blocked;
    } catch (_) {
      releaseVideo(pauseVideo);
      rethrow;
    }
  }

  void releaseVideo(Future<void> Function() pauseVideo) {
    if (_activeVideo == pauseVideo) _activeVideo = null;
  }

  static Future<(String?, String?, Uint8List?)> inspectMusic(File file) =>
      compute(_musicTags, file.path);

  /// Probe the actual container/decoder without starting audible playback.
  /// Recorder wall time and a nonempty file alone do not prove a playable clip.
  static Future<Duration> inspectDuration(File file) async {
    MediaKit.ensureInitialized();
    final player = Player();
    final result = Completer<Duration>();
    final durationSub = player.stream.duration.listen((value) {
      if (value > Duration.zero && !result.isCompleted) result.complete(value);
    });
    final errorSub = player.stream.error.listen((_) {
      if (!result.isCompleted) {
        result.completeError(StateError('Invalid media'));
      }
    });
    try {
      final results = await Future.wait<dynamic>([
        player.open(Media(file.path), play: false),
        result.future.timeout(const Duration(seconds: 8)),
      ]);
      return results.last as Duration;
    } finally {
      await durationSub.cancel();
      await errorSub.cancel();
      await player.dispose();
    }
  }

  bool music = false;
  bool expanded = false;
  void setExpanded(bool value) {
    expanded = value;
    notifyListeners();
  }

  File? artwork;
  final List<LoomMusicTrack> _library = [];
  final LoomMusicQueue _queue = LoomMusicQueue();
  Map<String, List<String>> playlists = {};
  String? _playlistKey;
  Future<void>? _playlistLoad;
  int _libraryEpoch = 0;
  bool get shuffle => _queue.shuffle;
  int get repeat => _queue.repeat;
  bool get liked => playlists['Favorites']?.contains(sourceId) ?? false;
  Future<void> toggleLiked() async {
    final id = sourceId;
    if (id == null) return;
    await _loadPlaylists();
    final key = _playlistKey;
    if (key == null || id != sourceId) return;
    final ids = List<String>.of(playlists['Favorites'] ?? const []);
    if (!ids.remove(id)) ids.insert(0, id);
    final next = {...playlists, 'Favorites': ids.take(500).toList()};
    await LoomSecretStorage().write(key: key, value: jsonEncode(next));
    if (_playlistKey != key) return;
    playlists = next;
    notifyListeners();
  }

  _SystemAudioHandler? _handler;
  AudioSession? _session;

  /// Whether the interruption that just paused us was transient, so playback
  /// should resume when the OS hands audio back.
  bool _resumeAfterInterruption = false;

  /// Best-effort OS audio focus claim. Only meaningful once the session is
  /// configured (mobile); desktops and voice sessions are unaffected.
  Future<void> _activateAudioSession() async {
    final session = _session;
    if (session == null || _voiceSession) return;
    try {
      await session.setActive(true);
    } catch (_) {
      // Focus denial must not break playback.
    }
  }

  Future<void>? _systemSetup;
  final List<StreamSubscription<dynamic>> _sessionSubscriptions = [];
  List<LoomMusicTrack> get queue =>
      List.unmodifiable(_queue.ids.map(track).whereType<LoomMusicTrack>());
  LoomMusicTrack? track(String id) {
    for (final value in _library) {
      if (value.id == id) return value;
    }
    return null;
  }

  final Map<String, Future<LoomMusicTrack?>> _registrations = {};
  Future<void> _registrationOperations = Future.value();

  Future<LoomMusicTrack?> registerMusic(
    File file,
    String id,
    String title,
    String subtitle,
  ) {
    if (_voiceSession) return Future.value(null);
    return _registrations.putIfAbsent(id, () {
      final generation = _libraryEpoch;
      final result = _registrationOperations.then<LoomMusicTrack?>((_) async {
        if (generation != _libraryEpoch || LoomAppLock.instance.locked) {
          return null;
        }
        try {
          return await _registerMusic(file, id, title, subtitle);
        } catch (_) {
          return null;
        }
      });
      _registrationOperations = result.then<void>((_) {});
      unawaited(
        result.then<void>((_) {
          _registrations.remove(id);
        }),
      );
      return result;
    });
  }

  Future<LoomMusicTrack?> _registerMusic(
    File file,
    String id,
    String title,
    String subtitle,
  ) async {
    final existing = track(id);
    if (existing != null) {
      if (await existing.file.exists()) return existing;
      _library.remove(existing);
    }
    final generation = _libraryEpoch;
    if (LoomAppLock.instance.locked ||
        await file.length() > 128 * 1024 * 1024) {
      return null;
    }
    final temp = await getTemporaryDirectory();
    final root = await Directory(
      '${temp.path}/loom_music_library',
    ).create(recursive: true);
    final folder = await root.createTemp('track_');
    try {
      final format = await _audioFormat(file);
      final copy = await file.copy('${folder.path}/track.$format');
      final tags = await compute(_musicTags, copy.path);
      File? cover;
      var bytes = tags.$3;
      if (bytes == null && Platform.isAndroid) {
        try {
          bytes = await const MethodChannel(
            'loom/music_art',
          ).invokeMethod<Uint8List>('embedded', copy.path);
        } catch (_) {
          /* A missing picture must not break playback. */
        }
      }
      if (bytes != null) {
        cover = File('${folder.path}/cover');
        await cover.writeAsBytes(bytes, flush: true);
      }
      if (generation != _libraryEpoch || LoomAppLock.instance.locked) {
        await folder.delete(recursive: true);
        return null;
      }
      final raced = track(id);
      if (raced != null) {
        await folder.delete(recursive: true);
        return raced;
      }
      final result = LoomMusicTrack(
        id,
        copy,
        tags.$1 ?? title,
        tags.$2 ?? subtitle,
        cover,
        await copy.length(),
      );
      _library.add(result);
      // Registration can finish after the track already started playing
      // (chat rows register in the background). Promote the tag-derived
      // metadata so the player shows the real title, artist and artwork.
      if (id == sourceId && music) {
        if (result.title.isNotEmpty) this.title = result.title;
        if (result.artist.isNotEmpty) this.subtitle = result.artist;
        artwork ??= result.artwork;
      }
      // Bound decrypted cache. The active session has a separate private copy.
      while (_library.fold<int>(0, (sum, item) => sum + item.bytes) >
          256 * 1024 * 1024) {
        final victim = _library.firstWhere(
          (item) => item.id != sourceId,
          orElse: () => _library.first,
        );
        _library.remove(victim);
        _queue.remove(victim.id);
        await victim.file.parent.delete(recursive: true);
      }
      try {
        await _loadPlaylists();
      } catch (_) {}
      if (generation != _libraryEpoch || LoomAppLock.instance.locked) {
        return null;
      }
      notifyListeners();
      return result;
    } catch (_) {
      try {
        await folder.delete(recursive: true);
      } catch (_) {}
      return null;
    }
  }

  Future<void> _loadPlaylists() async {
    if (_playlistKey != null) return;
    try {
      await (_playlistLoad ??= _readPlaylists());
    } catch (_) {
      _playlistLoad = null;
      rethrow;
    }
  }

  Future<void> _readPlaylists() async {
    if (_playlistKey != null) return;
    final generation = _libraryEpoch;
    final identity = await LoomIdentityCoreV1().readIdentity();
    if (identity == null || LoomAppLock.instance.locked) return;
    final key = 'loom.music.playlists.v1.${identity.identityId}';
    final raw = await LoomSecretStorage().read(key: key);
    if (LoomAppLock.instance.locked || generation != _libraryEpoch) return;
    _playlistKey = key;
    try {
      final decoded = raw == null
          ? <String, dynamic>{}
          : jsonDecode(raw) as Map<String, dynamic>;
      playlists = decoded.map(
        (name, ids) => MapEntry(
          name,
          (ids as List).whereType<String>().take(500).toList(),
        ),
      );
    } catch (_) {
      playlists = {};
    }
  }

  Future<void> savePlaylist(String name) async {
    name = name.trim();
    if (name.isEmpty || name.length > 80 || _queue.ids.isEmpty) return;
    await _loadPlaylists();
    if (_playlistKey == null) return;
    playlists[name] = List.of(_queue.ids);
    await LoomSecretStorage().write(
      key: _playlistKey!,
      value: jsonEncode(playlists),
    );
    notifyListeners();
  }

  Future<void> deletePlaylist(String name) async {
    playlists.remove(name);
    if (_playlistKey != null) {
      await LoomSecretStorage().write(
        key: _playlistKey!,
        value: jsonEncode(playlists),
      );
    }
    notifyListeners();
  }

  Future<void> playPlaylist(String name) async {
    final ids =
        playlists[name]?.where((id) => track(id) != null).toList() ?? [];
    if (ids.isEmpty) return;
    _queue.replace(ids);
    await playTrack(ids.first);
  }

  Future<void> playTrack(String id) async {
    final item = track(id);
    if (item != null) {
      _queue.select(id);
      await open(
        item.file,
        id: id,
        title: item.title,
        subtitle: item.artist,
        music: true,
      );
    }
  }

  /// Opens a music file that has no message identity (file manager, generic
  /// attachment): registers it into the library first so tags, artwork and the
  /// queue behave exactly like chat-shared music. [id] should be stable for
  /// the same logical file so replays reuse the cached library copy.
  Future<void> openMusicFile(
    File file, {
    required String title,
    String subtitle = '',
    String? id,
  }) async {
    final trackId =
        id ?? 'files:${file.absolute.path.hashCode.toRadixString(36)}';
    final registered = await registerMusic(file, trackId, title, subtitle);
    await open(
      file,
      id: trackId,
      title: registered?.title ?? title,
      subtitle: registered?.artist ?? subtitle,
      music: true,
    );
  }

  void removeFromQueue(String id) {
    _queue.remove(id);
    notifyListeners();
  }

  void reorderQueue(int oldIndex, int newIndex) {
    _queue.reorder(oldIndex, newIndex);
    notifyListeners();
  }

  void toggleShuffle() {
    _queue.shuffle = !shuffle;
    notifyListeners();
  }

  void cycleRepeat() {
    _queue.repeat = (repeat + 1) % 3;
    notifyListeners();
  }

  Future<void> next({bool completed = false}) async {
    if (_blocked) return;
    if (!music) return;
    final nextId = _queue.next(completed: completed);
    if (nextId == sourceId && completed) {
      await seek(Duration.zero);
      await _player?.play();
    } else if (nextId != null) {
      await playTrack(nextId);
    }
  }

  Future<void> previous() async {
    if (_blocked) return;
    if (position > const Duration(seconds: 3)) {
      await seek(Duration.zero);
      return;
    }
    // Voice notes have no queue: restart instead of hopping the stale
    // music queue (parity with next()'s !music guard).
    if (!music) {
      await seek(Duration.zero);
      return;
    }
    final id = _queue.previous();
    if (id != null) await playTrack(id);
  }

  Future<void> clearLibrary() => _clearLibrary(keepPlaying: false);
  Future<void> _clearLibrary({required bool keepPlaying}) async {
    ++_libraryEpoch;
    final items = List.of(_library);
    _library.clear();
    _queue.replace([]);
    playlists = {};
    _playlistKey = null;
    _playlistLoad = null;
    if (!keepPlaying) await closeAll();
    for (final item in items) {
      try {
        await item.file.parent.delete(recursive: true);
      } catch (_) {}
    }
  }

  bool _askedForNotifications = false;
  Future<void> prepareSystemPlayback() async {
    if (_voiceSession || (!Platform.isAndroid && !Platform.isIOS)) return;
    final pending = _systemSetup ??= _initializeSystem();
    try {
      await pending;
    } catch (error) {
      if (identical(_systemSetup, pending)) _systemSetup = null;
      debugPrint('Loom media session unavailable: ${error.runtimeType}');
    }
  }

  Future<void> _initializeSystem() async {
    if (_voiceSession || (!Platform.isAndroid && !Platform.isIOS)) return;
    _session = await AudioSession.instance;
    await _session!.configure(const AudioSessionConfiguration.music());
    // Initialise before audible playback, while the Activity is foreground.
    // Install focus listeners only after init succeeds, avoiding duplicates on
    // a retry (for example a missing notification resource in a release APK).
    _handler = await AudioService.init<_SystemAudioHandler>(
      builder: () => _SystemAudioHandler(this),
      config: const AudioServiceConfig(
        androidNotificationChannelId: 'app.loom.messenger.music',
        androidNotificationChannelName: 'Music playback',
        androidNotificationIcon: 'drawable/ic_stat_music',
        androidNotificationOngoing: true,
        androidStopForegroundOnPause: true,
        androidShowNotificationBadge: false,
        artDownscaleWidth: 512,
        artDownscaleHeight: 512,
      ),
    );
    _systemPublisher = LoomMusicSystemPublisher(_handler!);
    _sessionSubscriptions.add(
      _session!.interruptionEventStream.listen((event) {
        if (event.begin) {
          _resumeAfterInterruption = playing;
          unawaited(pauseAll());
        } else if (_resumeAfterInterruption) {
          // Transient interruptions (ringtone, Siri) hand audio back; a real
          // pause by the user never sets the resume flag.
          _resumeAfterInterruption = false;
          unawaited(toggle());
        }
      }),
    );
    _sessionSubscriptions.add(
      _session!.becomingNoisyEventStream.listen((_) => unawaited(pauseAll())),
    );
    addListener(_syncSystem);
    // Loading/title may have changed before the service listener existed.
    _syncSystem();
  }

  void _syncSystem() {
    final publisher = _systemPublisher;
    if (publisher == null) return;
    final hidden = LoomAppLock.instance.locked;
    final item = music && visible
        ? hidden
              ? MediaItem(
                  id: 'loom-playback',
                  title: 'Loom',
                  duration: duration,
                  extras: const {'mediaType': 'music'},
                )
              : MediaItem(
                  id: sourceId ?? sourcePath!,
                  title: title,
                  artist: subtitle,
                  duration: duration,
                  album: 'Loom',
                  artUri: artwork?.uri,
                  playable: true,
                  extras: const {'mediaType': 'music'},
                )
        : null;
    final systemQueue = music && visible && !hidden
        ? queue
              .map(
                (track) => MediaItem(
                  id: track.id,
                  title: track.title,
                  artist: track.artist,
                  artUri: track.artwork?.uri,
                  playable: true,
                  duration: track.id == sourceId ? duration : null,
                  extras: const {'mediaType': 'music'},
                ),
              )
              .toList()
        : <MediaItem>[];
    if (item != null && !systemQueue.any((track) => track.id == item.id)) {
      systemQueue.add(item);
    }
    final queueIndex = systemQueue.indexWhere((track) => track.id == sourceId);
    publisher.publish(
      item: item,
      queue: systemQueue,
      state: PlaybackState(
        controls: music && visible
            ? [
                if (!hidden) MediaControl.skipToPrevious,
                playing ? MediaControl.pause : MediaControl.play,
                if (!hidden) MediaControl.skipToNext,
                MediaControl.stop,
              ]
            : [],
        systemActions: music && visible && !hidden
            ? const {MediaAction.seek}
            : const {},
        queueIndex: queueIndex < 0 ? null : queueIndex,
        repeatMode: repeat == 2
            ? AudioServiceRepeatMode.one
            : repeat == 1
            ? AudioServiceRepeatMode.all
            : AudioServiceRepeatMode.none,
        shuffleMode: shuffle
            ? AudioServiceShuffleMode.all
            : AudioServiceShuffleMode.none,
        androidCompactActionIndices: music && visible
            ? hidden
                  ? const [0, 1]
                  : const [0, 1, 2]
            : const [],
        processingState: !music || !visible
            ? AudioProcessingState.idle
            : error != null
            ? AudioProcessingState.error
            : loading
            ? AudioProcessingState.loading
            : AudioProcessingState.ready,
        errorCode: error == null ? null : 1,
        errorMessage: error == null ? null : 'Music playback unavailable',
        playing: music && visible && playing,
        updatePosition: position,
        speed: speed,
      ),
    );
  }

  Player? _player;
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  File? _file;
  String? sourcePath;
  String? sourceId;
  String title = '', subtitle = '';
  bool playing = false, loading = false;
  String? error;
  Duration duration = Duration.zero;
  double speed = 1;
  List<double> waveform = const [];
  int _epoch = 0;
  Future<void> _operations = Future<void>.value();
  bool get visible => sourcePath != null;
  bool isSource(File file, {String? id}) =>
      id == null ? sourcePath == file.path : sourceId == id;
  void _lockChanged() {
    if (LoomAppLock.instance.locked) {
      if (_voiceSession) {
        unawaited(close());
        return;
      }
      // The decoder owns its own temporary copy. Drop all other account media.
      final keepPlaying = music && playing && !loading && _player != null;
      unawaited(_clearLibrary(keepPlaying: keepPlaying));
    }
    if (!_voiceSession) _syncSystem();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && !music) {
      unawaited(pause());
    }
  }

  Future<void> open(
    File source, {
    required String title,
    String? id,
    String subtitle = '',
    List<double> waveform = const [],
    bool music = false,
  }) {
    if (_blocked) return Future<void>.value();
    final request = ++_epoch;
    final focusRequest = ++_focusEpoch;
    return _operations = _operations.catchError((Object _) {}).then((_) async {
      // A superseded request must not pause a newer session in the other player.
      if (request != _epoch || focusRequest != _focusEpoch || _blocked) return;
      await (_voiceSession ? instance : voice).pause();
      await instance._activeVideo?.call();
      instance._activeVideo = null;
      await _release();
      if (request != _epoch || focusRequest != _focusEpoch || _blocked) {
        return;
      }
      sourcePath = source.path;
      sourceId = id;
      this.title = title;
      this.subtitle = subtitle;
      this.waveform = List.unmodifiable(waveform);
      this.music = music;
      artwork = music && id != null ? track(id)?.artwork : null;
      if (music && id != null && !_queue.ids.contains(id)) {
        final group = _musicGroup(id);
        final ids = _library
            .where((item) => _musicGroup(item.id) == group)
            .map((item) => item.id)
            .toList();
        if (!ids.contains(id)) ids.add(id);
        _queue.replace(ids, start: id);
      }
      loading = true;
      error = null;
      position = Duration.zero;
      _resetPositionAnchor(Duration.zero);
      duration = Duration.zero;
      speed = 1;
      _startPositionClock();
      notifyListeners();
      try {
        if (music) {
          if (Platform.isAndroid && !_askedForNotifications) {
            _askedForNotifications = true;
            await LoomCallPlatformBridge().requestNotificationPermission();
          }
          await prepareSystemPlayback();
          if (request != _epoch || focusRequest != _focusEpoch || _blocked) {
            return;
          }
          _syncSystem();
        }
        await LoomMediaAudioRoute.prepare();
        MediaKit.ensureInitialized();
        final temp = await getTemporaryDirectory();
        final root = await Directory(
          '${temp.path}/loom_media_playback',
        ).create(recursive: true);
        final folder = await root.createTemp('session_');
        _file = File(
          '${folder.path}/media${RegExp(r'\.[a-zA-Z0-9]{1,8}$').firstMatch(source.path)?.group(0) ?? '.bin'}',
        );
        await source.copy(_file!.path);
        if (request != _epoch || focusRequest != _focusEpoch || _blocked) {
          await _release();
          return;
        }
        final player = Player();
        _player = player;
        await volume.attach(player.setVolume);
        _subscriptions.addAll([
          player.stream.playing.listen((v) {
            if (playing == v) return;
            playing = v;
            // Pausing stops the extrapolation clock's reference: re-anchor on
            // every transport change so resuming continues from the decoder's
            // own position instead of accumulated wall time.
            _resetPositionAnchor();
            notifyListeners();
          }),
          player.stream.position.listen((v) {
            // Ticks only move the anchor; the interpolation clock is the
            // single writer of [timeline], so chatter never stutters the UI.
            _resetPositionAnchor(v);
            if ((v - _lastSystemPosition).abs() >= const Duration(seconds: 1)) {
              _lastSystemPosition = v;
              _syncSystem();
            }
          }),
          player.stream.duration.listen((v) {
            if (duration == v) return;
            duration = v;
            notifyListeners();
          }),
          player.stream.completed.listen((completed) {
            if (!completed) return;
            position = duration;
            playing = false;
            notifyListeners();
            if (this.music) {
              if (LoomAppLock.instance.locked) {
                unawaited(close());
              } else {
                unawaited(next(completed: true));
              }
            }
          }),
          player.stream.error.listen((_) {
            error = 'unsupported_media';
            loading = false;
            notifyListeners();
          }),
        ]);
        // The native demuxer probes the contents, rather than trusting extension.
        await player.open(Media(_file!.path), play: false);
        if (request != _epoch || focusRequest != _focusEpoch || _blocked) {
          await _release();
          return;
        }
        await player.play();
        // Read back the transport snapshot immediately as well as listening to
        // streams. Some backends emit their first `playing`/duration tick
        // before the next Flutter frame, which otherwise leaves the chat row
        // looking paused until a later notification arrives.
        _syncPlayerSnapshot(player);
        // Claim OS audio focus now that playback actually started; other
        // apps (and calls) then duck or pause us correctly.
        unawaited(_activateAudioSession());
        loading = false;
        notifyListeners();
      } catch (_) {
        await _release();
        if (request == _epoch) {
          error = 'unsupported_media';
          loading = false;
          notifyListeners();
        }
      }
    });
  }

  void _syncPlayerSnapshot(Player player) {
    if (!identical(_player, player)) return;
    final state = player.state;
    playing = state.playing;
    position = state.position;
    if (state.duration > Duration.zero) duration = state.duration;
    _resetPositionAnchor(position);
    notifyListeners();
  }

  Future<void> toggle() async {
    try {
      if (_blocked) {
        return;
      }
      final focusRequest = ++_focusEpoch;
      if (!playing) {
        await (_voiceSession ? instance : voice).pause();
        await instance._activeVideo?.call();
        instance._activeVideo = null;
      }
      if (!playing && duration > Duration.zero && position >= duration) {
        await _player?.seek(Duration.zero);
      }
      if (!playing) {
        if (music) await prepareSystemPlayback();
        await LoomMediaAudioRoute.prepare();
      }
      if (_blocked || focusRequest != _focusEpoch) {
        return;
      }
      final player = _player;
      await player?.playOrPause();
      if (player != null) _syncPlayerSnapshot(player);
      if (playing) unawaited(_activateAudioSession());
    } catch (_) {
      error = 'playback_failed';
      notifyListeners();
    }
  }

  Future<void> pause() async {
    try {
      await _activeVideo?.call();
      await _player?.pause();
    } catch (_) {}
  }

  Future<void> seek(Duration target) async {
    try {
      if (!LoomAppLock.instance.locked) {
        // Optimistically re-anchor so the smooth clock reflects the seek
        // immediately instead of extrapolating across it.
        _resetPositionAnchor(target);
        timeline.value = target;
        await _player?.seek(target);
        if (music) _syncSystem();
      }
    } catch (_) {}
  }

  Future<void> changeSpeed() async {
    speed = speed == 1
        ? 1.5
        : speed == 1.5
        ? 2
        : 1;
    _resetPositionAnchor();
    try {
      await _player?.setRate(speed);
    } catch (_) {
      speed = 1;
    }
    notifyListeners();
  }

  Future<void> close() {
    unawaited(pause());
    ++_epoch;
    sourcePath = null;
    sourceId = null;
    title = '';
    subtitle = '';
    music = false;
    artwork = null;
    if (!_voiceSession && !voice.playing) {
      unawaited(_session?.setActive(false) ?? Future<bool>.value(false));
    }
    _resumeAfterInterruption = false;
    waveform = const [];
    position = Duration.zero;
    _resetPositionAnchor(Duration.zero);
    _stopPositionClock();
    _lastSystemPosition = Duration.zero;
    loading = false;
    error = null;
    playing = false;
    notifyListeners();
    return _operations = _operations
        .catchError((Object _) {})
        .then((_) => _release());
  }

  Future<void> _release() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    _stopPositionClock();
    final player = _player;
    volume.detach();
    _player = null;
    try {
      await player?.dispose();
    } catch (_) {}
    final file = _file;
    _file = null;
    if (file != null) {
      try {
        await file.parent.delete(recursive: true);
      } catch (_) {}
    }
    playing = false;
    loading = false;
    notifyListeners();
  }
}

class LoomMusicTrack {
  const LoomMusicTrack(
    this.id,
    this.file,
    this.title,
    this.artist,
    this.artwork,
    this.bytes,
  );
  final String id, title, artist;
  final File file;
  final File? artwork;
  final int bytes;
}

Future<String> _audioFormat(File file) async {
  final header = await file.open();
  try {
    final bytes = await header.read(12);
    final magic = String.fromCharCodes(bytes);
    if (magic.startsWith('ID3') ||
        (bytes.length > 1 && bytes.first == 255 && (bytes[1] & 224) == 224)) {
      return 'mp3';
    }
    if (magic.startsWith('fLaC')) return 'flac';
    if (magic.startsWith('OggS')) return 'ogg';
    if (magic.startsWith('RIFF')) return 'wav';
    return 'm4a';
  } finally {
    await header.close();
  }
}

(String?, String?, Uint8List?) _musicTags(String path) {
  try {
    final tags = readMetadata(File(path), getImage: true);
    final covers = tags.pictures.where(
      (p) => p.bytes.isNotEmpty && p.bytes.length <= 8 * 1024 * 1024,
    );
    return (
      tags.title,
      tags.artist,
      covers.isEmpty ? null : covers.first.bytes,
    );
  } catch (_) {
    return (null, null, null);
  }
}

class _SystemAudioHandler extends BaseAudioHandler with SeekHandler {
  _SystemAudioHandler(this.controller);
  final LoomPlaybackController controller;
  @override
  Future<void> play() async {
    if (!controller.playing) await controller.toggle();
  }

  @override
  Future<void> pause() => controller.pause();
  @override
  Future<void> stop() => controller.close();
  @override
  Future<void> seek(Duration position) => controller.seek(position);
  @override
  Future<void> skipToNext() => controller.next();
  @override
  Future<void> skipToPrevious() => controller.previous();
}

String _musicGroup(String id) =>
    id.contains(':') ? id.substring(0, id.lastIndexOf(':')) : id;
