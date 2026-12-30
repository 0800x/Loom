part of 'messenger_shell.dart';

class _NativeVoiceBackend implements VoiceRecorderBackend {
  final transcript = ValueNotifier<String?>(null);
  static const _asr = MethodChannel('loom/tinyasr');
  File? _wav;
  Future<void>? _done;
  int _epoch = 0;
  bool _disposed = false;

  Future<void> _recordPcm(
    Stream<Uint8List> samples,
    File file,
    String lang,
    int epoch,
  ) async {
    final output = await file.open(mode: FileMode.write);
    try {
      await output.writeFrom(Uint8List(44));
      var total = 0;
      var active = true;
      final pending = typed.BytesBuilder(copy: false);
      Future<void> decode() async {
        try {
          await _asr.invokeMethod<String>('open', {'lang': lang});
          while (_epoch == epoch && active) {
            if (pending.length < 3200) {
              await Future<void>.delayed(const Duration(milliseconds: 80));
              continue;
            }
            final text = await _asr.invokeMethod<String>(
              'push',
              pending.takeBytes(),
            );
            if (_epoch == epoch && !_disposed) transcript.value = text ?? '';
          }
          if (_epoch == epoch) {
            if (pending.isNotEmpty) {
              await _asr.invokeMethod<String>('push', pending.takeBytes());
            }
            final text = await _asr.invokeMethod<String>('finish');
            if (_epoch == epoch && !_disposed) transcript.value = text;
          }
        } catch (_) {
          if (_epoch == epoch && !_disposed) transcript.value = null;
        }
      }

      final decoding = decode();
      try {
        await for (final bytes in samples) {
          if (epoch != _epoch) break;
          await output.writeFrom(bytes);
          total += bytes.length;
          if (pending.length + bytes.length <= 256 * 1024) pending.add(bytes);
        }
      } finally {
        active = false;
      }
      if (epoch != _epoch) return;
      final header = typed.ByteData(44);
      void u32(int i, int n) => header.setUint32(i, n, typed.Endian.little);
      void u16(int i, int n) => header.setUint16(i, n, typed.Endian.little);
      u32(4, total + 36);
      u32(16, 16);
      u16(20, 1);
      u16(22, 1);
      u32(24, 16000);
      u32(28, 32000);
      u16(32, 2);
      u16(34, 16);
      u32(40, total);
      final raw = header.buffer.asUint8List();
      raw.setAll(0, 'RIFF'.codeUnits);
      raw.setAll(8, 'WAVEfmt '.codeUnits);
      raw.setAll(36, 'data'.codeUnits);

      await output.setPosition(0);
      await output.writeFrom(raw);
      await decoding.timeout(const Duration(seconds: 2), onTimeout: () {});
    } finally {
      await output.close();
    }
  }

  Future<void> _cancelLive() async {
    _epoch++;
    try {
      await _asr.invokeMethod<void>('cancel');
    } catch (_) {}
  }

  AudioRecorder? _recorder;
  Directory? _folder;
  AudioRecorder get recorder => _recorder ??= AudioRecorder();
  @override
  Future<bool> permission() => recorder.hasPermission();
  @override
  Future<void> start() async {
    await LoomPlaybackController.pauseAll();
    final temp = await getTemporaryDirectory();
    final root = await Directory(
      '${temp.path}/loom_media_record',
    ).create(recursive: true);
    _folder = await root.createTemp('voice_');
    if (Platform.isAndroid) {
      final support = await getApplicationSupportDirectory();
      _restoreLiveLanguage(Directory('${support.path}/tinyasr-v1'));
    }
    final lang = _liveSpeechLanguage.value;
    transcript.value = null;
    if (Platform.isAndroid && lang != null) {
      final stream = await recorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: 16000,
          numChannels: 1,
        ),
      );
      final file = File('${_folder!.path}/voice.wav');
      _wav = file;
      transcript.value = '';
      _done = _recordPcm(stream, file, lang, ++_epoch).whenComplete(() async {
        if (_wav == file && !_disposed) await _cancelLive();
      });
      unawaited(_done!.catchError((Object _) {}));
      return;
    }
    final file = File('${_folder!.path}/voice.m4a');
    await recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 64000,
        sampleRate: 44100,
        numChannels: 1,
      ),
      path: file.path,
    );
  }

  @override
  Stream<double> get amplitudes => recorder
      .onAmplitudeChanged(const Duration(milliseconds: 120))
      .map((a) => ((a.current + 60) / 60).clamp(0.0, 1.0).toDouble());

  @override
  Future<void> pause() async {
    try {
      await recorder.pause();
    } catch (_) {}
  }

  @override
  Future<void> resume() async {
    try {
      await recorder.resume();
    } catch (_) {}
  }

  @override
  Future<File?> stop() async {
    final path = await recorder.stop();
    if (_wav != null) {
      final file = _wav;
      await _done;
      _wav = null;
      _done = null;
      return file;
    }
    return path == null ? null : File(path);
  }

  @override
  Future<void> cancel() async {
    if (_wav != null) {
      _wav = null;
      await _cancelLive();
    }
    try {
      await _recorder?.cancel();
      await _done;
    } catch (_) {}
    try {
      await _folder?.delete(recursive: true);
    } catch (_) {}
    _folder = null;
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    if (_wav != null) await _cancelLive();
    transcript.dispose();
    await _recorder?.dispose();
  }
}

class _VideoNoteBackend implements VoiceRecorderBackend {
  CameraController? camera;
  Directory? _folder;
  Future<void>? _cameraSwitch;
  final cameraSelection = LoomVideoNoteCameraSelection();
  @override
  Future<bool> permission() async {
    await cameraSelection.loadPreference();
    final devices = await availableCameras();
    final selected = cameraSelection.updateDevices(devices);
    if (selected == null) return false;
    camera = CameraController(
      selected,
      ResolutionPreset.medium,
      enableAudio: true,
    );
    await camera!.initialize();
    await camera!.lockCaptureOrientation(DeviceOrientation.portraitUp);
    return true;
  }

  @override
  Future<void> start() async {
    await LoomPlaybackController.pauseAll();
    _persistent = true;
    final temp = await getTemporaryDirectory();
    final root = await Directory(
      '${temp.path}/loom_media_record',
    ).create(recursive: true);
    _folder = await root.createTemp('video_');
    // Android requires persistent recording to let CameraController switch
    // camera descriptions without terminating the active capture.
    try {
      await camera!.startVideoRecording(enablePersistentRecording: true);
    } on CameraException {
      if (camera!.value.isRecordingVideo) rethrow;
      await camera!.startVideoRecording(enablePersistentRecording: false);
      _persistent = false;
    }
  }

  bool _persistent = true;
  Future<bool> switchCamera() async {
    if (!_persistent) return false;
    if (_cameraSwitch != null) return false;
    final current = camera;
    if (current == null ||
        !current.value.isInitialized ||
        !current.value.isRecordingVideo) {
      return false;
    }
    final lens = cameraSelection.alternateLens;
    if (lens == null) return false;
    final target = cameraSelection.selectLens(lens);
    if (target == null) return false;
    // Publish the in-flight operation before yielding so stop/cancel serialize
    // behind it instead of racing the platform camera session.
    final switching = current.setDescription(target);
    _cameraSwitch = switching;
    try {
      // This is the camera plugin's in-place switch API. Never dispose or
      // recreate the controller here: doing so can truncate the active take.
      await switching;
      unawaited(cameraSelection.savePreference());
      return true;
    } catch (_) {
      cameraSelection.selectLens(current.description.lensDirection);
      return false;
    } finally {
      if (identical(_cameraSwitch, switching)) _cameraSwitch = null;
    }
  }

  Future<void> _waitForCameraSwitch() async {
    try {
      await _cameraSwitch;
    } catch (_) {}
  }

  @override
  Stream<double> get amplitudes => const Stream.empty();

  @override
  Future<void> pause() async {
    await _waitForCameraSwitch();
    try {
      await camera?.pauseVideoRecording();
    } catch (_) {}
  }

  @override
  Future<void> resume() async {
    await _waitForCameraSwitch();
    try {
      await camera?.resumeVideoRecording();
    } catch (_) {}
  }

  @override
  Future<File?> stop() async {
    await _waitForCameraSwitch();
    final capture = await camera!.stopVideoRecording();
    final source = File(capture.path);
    try {
      final output = '${_folder!.path}/video.mp4';
      if (Platform.isAndroid) {
        try {
          await normalizeLoomVideoNote(source.path, output);
          return File(output);
        } on PlatformException catch (error) {
          // A codec may reject a usable camera recording. Preserve only a
          // verified take inside the same disposable private draft directory.
          if (error.code != 'encoding_failed' &&
              error.code != 'invalid_geometry') {
            rethrow;
          }
          final info = await LoomMediaPreparation.dimensions(
            source,
            'video_note',
          );
          if (!loomUsableVideoTake(info)) rethrow;
          return await source.copy('${_folder!.path}/capture.mp4');
        }
      }
      return await source.copy(output);
    } finally {
      try {
        await source.delete();
      } catch (_) {}
      final current = camera;
      camera = null;
      try {
        await current?.dispose();
      } catch (_) {}
    }
  }

  @override
  Future<void> cancel() async {
    await _waitForCameraSwitch();
    final current = camera;
    camera = null;
    try {
      if (current?.value.isRecordingVideo == true) {
        final capture = await current!.stopVideoRecording();
        try {
          await File(capture.path).delete();
        } catch (_) {}
      }
    } finally {
      try {
        await current?.dispose();
      } catch (_) {}
      try {
        await _folder?.delete(recursive: true);
      } catch (_) {}
      _folder = null;
    }
  }

  @override
  Future<void> dispose() => cancel();
}

/// Stays mounted during input/recording/review/sending rebuilds. In particular
/// the action's GestureDetector is never replaced during a held gesture.
class _InlineVoiceComposer extends StatefulWidget {
  const _InlineVoiceComposer({
    required this.controller,
    required this.focusNode,
    required this.enabled,
    required this.sending,
    required this.onSend,
    required this.onAttach,
    required this.expressions,
    required this.onVoiceSend,
    required this.onVideoSend,
    this.onContentInserted,
    this.onAttachmentOrigin,
    super.key,
  });
  final ValueChanged<KeyboardInsertedContent>? onContentInserted;
  final ValueChanged<Rect?>? onAttachmentOrigin;
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool enabled, sending;
  final VoidCallback? onSend, onAttach;
  final Widget expressions;
  final Future<bool> Function(File, Duration) onVideoSend;
  final Future<bool> Function(File, List<double>, Duration) onVoiceSend;
  @override
  State<_InlineVoiceComposer> createState() => _InlineVoiceComposerState();
}

class _InlineVoiceComposerState extends State<_InlineVoiceComposer>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _previewMotion;
  final _recordActionKey = GlobalKey();
  final _attachmentKey = GlobalKey();
  String? _lastVisualState;
  final _backend = _NativeVoiceBackend();
  late final VoiceDraftController _audio, _videoDraft;
  late final _VideoNoteBackend _camera;
  VoiceDraftController get _voice => _video ? _videoDraft : _audio;
  final _overlay = OverlayPortalController();
  int _gestureEpoch = 0;
  bool _previewAllowed = true;
  bool _retaking = false;
  bool _switchingCamera = false;
  LoomCallSessionController? _calls;
  bool _video = false;
  bool _held = false;
  Offset _origin = Offset.zero;
  @override
  void initState() {
    super.initState();
    _previewMotion = AnimationController(
      vsync: this,
      duration: LoomMotion.base,
      reverseDuration: LoomMotion.fast,
    );
    _audio = VoiceDraftController(_backend)..addListener(_changed);
    _camera = _VideoNoteBackend();
    _videoDraft = VoiceDraftController(
      _camera,
      maxDuration: const Duration(seconds: 60),
    )..addListener(_changed);
    widget.controller.addListener(_changed);
    WidgetsBinding.instance.addObserver(this);
    LoomAppLock.instance.addListener(_locked);
  }

  void _changed() {
    if (mounted) {
      final showPreview =
          _previewAllowed && _videoDraft.active && !LoomAppLock.instance.locked;
      if (showPreview &&
          (!_overlay.isShowing ||
              _previewMotion.status == AnimationStatus.reverse ||
              _previewMotion.status == AnimationStatus.dismissed)) {
        final opening = !_overlay.isShowing;
        if (opening) _overlay.show();
        if (LoomAccessibility.fromContext(context).reduceMotion) {
          _previewMotion.value = 1;
        } else {
          unawaited(_previewMotion.forward(from: opening ? 0 : null));
        }
      }
      if (!showPreview && _overlay.isShowing) {
        if (LoomAppLock.instance.locked) {
          _overlay.hide();
        } else {
          unawaited(
            _previewMotion.reverse().then((_) {
              if (mounted && !_videoDraft.active && _overlay.isShowing) {
                _overlay.hide();
              }
            }),
          );
        }
      }
      // Native camera textures animate independently. Amplitude callbacks do
      // not need to rebuild the composer and overlay many times each second.
      final visual =
          '${_voice.phase}:${_voice.duration.inSeconds}:${_voice.file?.path}:${_voice.error}:${widget.controller.text}';
      if (visual != _lastVisualState) {
        _lastVisualState = visual;
        setState(() {});
      }
    }
  }

  void _locked() {
    if (LoomAppLock.instance.locked) _cancel();
  }

  void _cancel({bool immediately = false}) {
    _previewAllowed = false;
    if (_overlay.isShowing) {
      if (immediately || LoomAppLock.instance.locked) {
        _overlay.hide();
      } else {
        unawaited(
          _previewMotion.reverse().then((_) {
            if (mounted && !_previewAllowed && _overlay.isShowing) {
              _overlay.hide();
            }
          }),
        );
      }
    }
    _recordPointer = null;
    _held = false;
    _gestureEpoch++;
    unawaited(_closePreview());
    unawaited(_voice.cancel());
  }

  Future<void> _closePreview() async {
    final file = _voice.file;
    if (file != null && LoomPlaybackController.voice.isSource(file)) {
      await LoomPlaybackController.voice.close();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A native permission dialog briefly makes the app inactive. Cancel an
    // in-progress capture there, but let permission initialization finish.
    final background =
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached;
    if ((background &&
            (_voice.capturing ||
                _voice.phase == VoicePhase.starting ||
                _retaking)) ||
        (state == AppLifecycleState.inactive && _voice.capturing)) {
      _cancel(immediately: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final calls = context
        .dependOnInheritedWidgetOfExactType<LoomCallSessionScope>()
        ?.notifier;
    if (_calls != calls) {
      _calls?.removeListener(_callChanged);
      _calls = calls;
      _calls?.addListener(_callChanged);
    }
    _callChanged();
    if (!TickerMode.valuesOf(context).enabled &&
        (_voice.capturing ||
            _voice.phase == VoicePhase.starting ||
            _retaking)) {
      _cancel();
    }
  }

  void _callChanged() {
    if ((_calls?.incomingCall != null ||
            _calls?.engine?.state.active == true) &&
        (_voice.capturing ||
            _voice.phase == VoicePhase.starting ||
            _retaking)) {
      _cancel();
    }
  }

  @override
  void didUpdateWidget(covariant _InlineVoiceComposer old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
    // Parent sending changes are intentionally NOT cancellation signals.
  }

  void _begin(LongPressStartDetails details) {
    if (!widget.enabled ||
        widget.sending ||
        _retaking ||
        widget.controller.text.trim().isNotEmpty ||
        _voice.active) {
      return;
    }
    _previewAllowed = true;
    _gestureEpoch++;
    _held = true;
    _origin = details.globalPosition;
    widget.focusNode.unfocus();
    unawaited(HapticFeedback.selectionClick());
    unawaited(_voice.start());
  }

  void _move(LongPressMoveUpdateDetails details) {
    if (!_held || _voice.phase == VoicePhase.locked) return;
    final delta = details.globalPosition - _origin;
    final cancelDirection = Directionality.of(context) == TextDirection.rtl
        ? 1
        : -1;
    if (delta.dy < -54 && -delta.dy >= delta.dx.abs() * .75) {
      // Latch the gesture even during camera permission and initialization.
      // Later pointer-up/cancel events no longer own a locked capture.
      _held = false;
      _voice.lock();
      unawaited(HapticFeedback.selectionClick());
    } else if (delta.dx * cancelDirection > 90 &&
        delta.dx.abs() > delta.dy.abs()) {
      _cancel();
      unawaited(HapticFeedback.selectionClick());
    }
  }

  // Measure from pointer-down, including the distance before gesture slop.
  // Keep the lock latch independent of the recognizer that wins the arena.
  int? _recordPointer;
  Offset _down = Offset.zero;
  void _trackSlide(Offset position) {
    final delta = position - _down;
    if (!_video ||
        delta.dy > -46 ||
        -delta.dy < delta.dx.abs() ||
        !_canRetake(_gestureEpoch)) {
      return;
    }
    if (_held) {
      _held = false;
      _voice.lock();
    } else if (!_voice.active &&
        !_retaking &&
        widget.controller.text.trim().isEmpty) {
      _gestureEpoch++;
      _previewAllowed = true;
      widget.focusNode.unfocus();
      unawaited(_voice.start(locked: true));
    } else {
      return;
    }
    _recordPointer = null;
    unawaited(HapticFeedback.selectionClick());
  }

  Future<void> _sendVoice() async {
    if (_retaking) return;
    await _closePreview();
    if (!mounted || _retaking || LoomAppLock.instance.locked) return;
    await _voice.send(
      (file, peaks, duration) => _video
          ? widget.onVideoSend(file, duration)
          : widget.onVoiceSend(file, peaks, duration),
    );
  }

  /// Direct send (locked recording bar): stops capture and uploads without
  /// opening the review draft — Telegram's "send without listening".
  Future<void> _sendNow() async {
    if (_retaking || !_voice.capturing && !_voice.paused) return;
    await _closePreview();
    if (!mounted || LoomAppLock.instance.locked) return;
    await _voice.stop();
    if (!mounted || LoomAppLock.instance.locked) return;
    await _voice.send(
      (file, peaks, duration) => _video
          ? widget.onVideoSend(file, duration)
          : widget.onVoiceSend(file, peaks, duration),
    );
  }

  @override
  void dispose() {
    _gestureEpoch++;
    widget.controller.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
    LoomAppLock.instance.removeListener(_locked);
    _calls?.removeListener(_callChanged);
    _audio.removeListener(_changed);
    _videoDraft.removeListener(_changed);
    unawaited(_closePreview());
    _audio.dispose();
    _videoDraft.dispose();
    _previewMotion.dispose();
    super.dispose();
  }

  Widget _recordingOverlay(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = media.size;
    final overlayBox = Overlay.of(context).context.findRenderObject();
    var source =
        LoomOrigin.of(_recordActionKey.currentContext) ??
        Rect.fromCenter(center: _origin, width: 48, height: 48);
    if (overlayBox is RenderBox) {
      source = overlayBox.globalToLocal(source.topLeft) & source.size;
    }
    final bottom = math.min(
      source.top - 8,
      size.height - media.viewInsets.bottom - 64,
    );
    final available = Rect.fromLTRB(
      16,
      media.padding.top + 16,
      size.width - 16,
      math.max(media.padding.top + 17, bottom),
    );
    final controlsHeight =
        media.textScaler.scale(14) * 3 + 92 + (available.width < 260 ? 56 : 0);
    final previewSize = LoomVideoNoteGeometry.circularPreviewSize(
      Size(available.width, math.max(1, available.height - controlsHeight)),
    );
    final destination = Rect.fromCenter(
      center: available.center,
      width: math.min(440, available.width),
      height: math.min(available.height, previewSize.height + controlsHeight),
    );
    final camera = _camera.camera;
    final alternateLens = _camera.cameraSelection.alternateLens;
    final capturing = _voice.capturing;
    final paused = _voice.paused;
    final reduceMotion = LoomAccessibility.fromContext(context).reduceMotion;
    return Positioned.fill(
      child: Stack(
        children: [
          // Frosted dark backdrop: the chat stays visible but unreadable, so
          // overlay controls keep full contrast (Telegram recording style).
          Positioned.fill(
            // Cover the composer too. IgnorePointer keeps the active gesture alive.
            child: IgnorePointer(
              child: FadeTransition(
                opacity: _previewMotion,
                child: ClipRect(
                  child: BackdropFilter(
                    filter: ui.ImageFilter.blur(
                      sigmaX: reduceMotion ? 0 : 18,
                      sigmaY: reduceMotion ? 0 : 18,
                    ),
                    child: ColoredBox(
                      color: Colors.black.withValues(alpha: .42),
                    ),
                  ),
                ),
              ),
            ),
          ),
          LoomContainerTransform(
            animation: _previewMotion,
            origin: source,
            destination: destination,
            curvedStretch: true,
            child: Material(
              color: Colors.transparent,
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    RepaintBoundary(
                      child: SizedBox(
                        width: previewSize.width,
                        height: previewSize.height,
                        child: LoomCircularVideoPreview(
                          diameter: previewSize.width,
                          progress: capturing
                              ? _voice.duration.inMilliseconds /
                                    const Duration(seconds: 60).inMilliseconds
                              : null,
                          child: !_previewAllowed
                              ? const SizedBox.shrink()
                              : _voice.file != null
                              ? _LocalVideoPreview(
                                  file: _voice.file!,
                                  fill: true,
                                  active: _voice.phase == VoicePhase.draft,
                                )
                              : camera?.value.isInitialized == true
                              ? Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    FittedBox(
                                      fit: BoxFit.cover,
                                      child: SizedBox(
                                        width: 480,
                                        height: 480 * camera!.value.aspectRatio,
                                        child: CameraPreview(camera),
                                      ),
                                    ),
                                  ],
                                )
                              : const ColoredBox(
                                  color: Colors.black,
                                  child: Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                      child: Semantics(
                        liveRegion: true,
                        child: Text(
                          _voice.phase == VoicePhase.starting
                              ? tr(
                                  context,
                                  'Preparing camera…',
                                  'آماده‌سازی دوربین…',
                                )
                              : _voice.phase == VoicePhase.stopping
                              ? tr(
                                  context,
                                  'Preparing video…',
                                  'آماده‌سازی ویدیو…',
                                )
                              : _voice.phase == VoicePhase.draft
                              ? tr(
                                  context,
                                  'Review before sending',
                                  'قبل از ارسال بازبینی کنید',
                                )
                              : '${paused
                                    ? tr(context, 'Paused', 'متوقف')
                                    : capturing
                                    ? tr(context, 'Recording', 'در حال ضبط')
                                    : tr(context, 'Video draft', 'پیش‌نویس ویدیو')} · ${mediaTime(_voice.duration)}',
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
                            shadows: [
                              Shadow(color: Colors.black45, blurRadius: 8),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_voice.phase == VoicePhase.draft || capturing || paused)
                      _OverlayControlsCard(
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 6,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            if (_voice.phase == VoicePhase.draft) ...[
                              IconButton(
                                tooltip: tr(context, 'Discard', 'حذف'),
                                onPressed: _cancel,
                                icon: const Icon(LoomIcons.delete_outline),
                              ),
                              IconButton(
                                tooltip: tr(context, 'Retake', 'ضبط مجدد'),
                                onPressed: _retaking ? null : () => _retake(),
                                icon: const Icon(LoomIcons.refresh_rounded),
                              ),
                              if (alternateLens != null)
                                IconButton(
                                  tooltip: tr(
                                    context,
                                    'Retake with other camera',
                                    'ضبط با دوربین دیگر',
                                  ),
                                  onPressed: _retaking
                                      ? null
                                      : () => _retake(lens: alternateLens),
                                  icon: const Icon(
                                    LoomIcons.cameraswitch_outlined,
                                  ),
                                ),
                              IconButton.filled(
                                tooltip: tr(context, 'Send', 'ارسال'),
                                onPressed: _retaking
                                    ? null
                                    : () => unawaited(_sendVoice()),
                                icon: const Icon(LoomIcons.send_rounded),
                              ),
                            ] else ...[
                              if (capturing &&
                                  alternateLens != null &&
                                  _camera._persistent)
                                IconButton(
                                  tooltip: tr(
                                    context,
                                    'Switch camera',
                                    'تعویض دوربین',
                                  ),
                                  onPressed: _switchingCamera
                                      ? null
                                      : () => unawaited(_switchCamera()),
                                  icon: const Icon(
                                    LoomIcons.cameraswitch_outlined,
                                  ),
                                ),
                              if (_voice.phase == VoicePhase.recording)
                                IconButton(
                                  tooltip: tr(context, 'Lock', 'قفل'),
                                  onPressed: () {
                                    _held = false;
                                    _voice.lock();
                                  },
                                  icon: const Icon(
                                    LoomIcons.lock_outline_rounded,
                                  ),
                                ),
                              IconButton(
                                tooltip: paused
                                    ? tr(context, 'Resume', 'ادامه')
                                    : tr(context, 'Pause', 'مکث'),
                                onPressed: () => unawaited(
                                  paused ? _voice.resume() : _voice.pause(),
                                ),
                                icon: Icon(
                                  paused
                                      ? LoomIcons.play_arrow_rounded
                                      : LoomIcons.pause_rounded,
                                ),
                              ),
                              IconButton.filled(
                                style: IconButton.styleFrom(
                                  backgroundColor: context.loom.critical,
                                  foregroundColor: Colors.white,
                                ),
                                tooltip: tr(
                                  context,
                                  'Stop and review',
                                  'توقف و بازبینی',
                                ),
                                onPressed: () => unawaited(_voice.stop()),
                                icon: const Icon(LoomIcons.stop),
                              ),
                            ],
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  bool _canRetake(int epoch) {
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    return mounted &&
        epoch == _gestureEpoch &&
        widget.enabled &&
        !widget.sending &&
        !LoomAppLock.instance.locked &&
        _calls?.incomingCall == null &&
        _calls?.engine?.state.active != true &&
        lifecycle != AppLifecycleState.paused &&
        lifecycle != AppLifecycleState.hidden &&
        lifecycle != AppLifecycleState.detached;
  }

  Future<void> _switchCamera() async {
    if (_switchingCamera ||
        LoomAppLock.instance.locked ||
        !_video ||
        !_voice.capturing) {
      return;
    }
    setState(() => _switchingCamera = true);
    try {
      final switched = await _camera.switchCamera();
      if (!switched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                context,
                'This camera cannot be switched while recording',
                'در این دستگاه هنگام ضبط نمی‌توان دوربین را عوض کرد',
              ),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _switchingCamera = false);
    }
  }

  Future<void> _retake({CameraLensDirection? lens}) async {
    if (_retaking || !_video || _voice.phase != VoicePhase.draft) return;
    final epoch = _gestureEpoch;
    if (!_canRetake(epoch)) return;
    setState(() => _retaking = true);
    try {
      await _closePreview();
      if (!_canRetake(epoch) || _voice.phase != VoicePhase.draft) return;
      await _voice.cancel();
      if (!_canRetake(epoch)) return;
      if (lens != null) {
        _camera.cameraSelection.preferredLens = lens;
        await _camera.cameraSelection.savePreference();
      }
      _previewAllowed = true;
      await _voice.start(locked: true);
    } finally {
      if (mounted) setState(() => _retaking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final phase = _voice.phase;
    final busy =
        _retaking ||
        phase == VoicePhase.starting ||
        phase == VoicePhase.stopping ||
        phase == VoicePhase.sending;
    final hasText = widget.controller.text.trim().isNotEmpty;
    final active = _voice.active;
    final p = context.loom;
    final tooltip = phase == VoicePhase.locked
        ? _video
              ? tr(context, 'Stop and review', 'توقف و بازبینی')
              : tr(context, 'Send recording', 'ارسال ضبط')
        : phase == VoicePhase.draft || hasText
        ? tr(context, 'Send', 'ارسال')
        : !LoomMediaCapabilities.cameraCapture
        ? tr(context, 'Click to record voice', 'برای ضبط صدا کلیک کنید')
        : _video
        ? tr(
            context,
            'Hold to record video · slide up to lock · tap for voice',
            'برای ضبط ویدیو نگه دارید · بالا بکشید تا قفل شود · برای صدا بزنید',
          )
        : tr(
            context,
            'Hold to record · slide up to lock · tap for video',
            'برای ضبط نگه دارید · بالا بکشید تا قفل شود · برای ویدیو بزنید',
          );
    Widget? input;
    if (active && _video) {
      input = Row(
        children: [
          IconButton(
            tooltip: tr(context, 'Discard', 'حذف'),
            onPressed: phase == VoicePhase.sending ? null : _cancel,
            icon: const Icon(LoomIcons.close),
          ),
          if (_voice.capturing)
            _RecordingPulse(color: p.critical, paused: false),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              phase == VoicePhase.recording
                  ? tr(context, '↑ Lock recording', '↑ قفل ضبط')
                  : phase == VoicePhase.starting
                  ? tr(context, 'Opening camera…', 'در حال باز کردن دوربین…')
                  : mediaTime(_voice.duration),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
            ),
          ),
        ],
      );
    } else if (active) {
      if (phase == VoicePhase.draft || phase == VoicePhase.sending) {
        input = Row(
          children: [
            IconButton(
              tooltip: tr(context, 'Delete recording', 'حذف ضبط'),
              onPressed: busy ? null : _cancel,
              icon: const Icon(LoomIcons.delete_outline),
            ),
            Expanded(
              child: _video
                  ? Text(
                      '${tr(context, 'Video draft · tap preview', 'پیش‌نویس ویدیو · پیش‌نمایش را بزنید')} · ${mediaTime(_voice.duration)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    )
                  : _voice.file == null
                  ? const SizedBox.shrink()
                  : LoomAudioTile(
                      file: _voice.file!,
                      title: tr(context, 'Voice draft', 'پیش‌نویس'),
                      compact: true,
                      waveform: _voice.waveform,
                      duration: _voice.duration,
                    ),
            ),
          ],
        );
      } else {
        input = Row(
          children: [
            IconButton(
              tooltip: tr(context, 'Cancel recording', 'لغو ضبط'),
              onPressed: _cancel,
              icon: const Icon(LoomIcons.close),
            ),
            _RecordingPulse(color: p.critical, paused: _voice.paused),
            const SizedBox(width: 6),
            Text(
              mediaTime(_voice.duration),
              textDirection: TextDirection.ltr,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
                fontFeatures: [const FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(width: 10),
            // Live input level: the already-captured peaks painted as bars,
            // so the composer shows what is actually being recorded. The widget
            // listens to the draft controller directly and repaints at the
            // native amplitude cadence (~8 Hz) instead of the 1 Hz text guard.
            Expanded(
              child: _LiveWaveform(controller: _voice, color: p.critical),
            ),
            if (phase == VoicePhase.locked || phase == VoicePhase.paused) ...[
              const SizedBox(width: 6),
              _RecordActionButton(
                tooltip: _voice.paused
                    ? tr(context, 'Resume', 'ادامه')
                    : tr(context, 'Pause', 'توقف موقت'),
                icon: _voice.paused
                    ? LoomIcons.play_arrow_rounded
                    : LoomIcons.pause_rounded,
                onTap: () =>
                    unawaited(_voice.paused ? _voice.resume() : _voice.pause()),
              ),
              const SizedBox(width: 8),
              _RecordActionButton(
                tooltip: tr(context, 'Stop and review', 'توقف و بازبینی'),
                icon: LoomIcons.stop,
                onTap: () => unawaited(_voice.stop()),
              ),
            ] else ...[
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  tr(
                    context,
                    '‹ Slide to cancel · ↑ Lock',
                    'لغو با کشیدن · ↑ قفل',
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall,
                ),
              ),
            ],
          ],
        );
      }
    }
    return OverlayPortal(
      controller: _overlay,
      overlayChildBuilder: (context) => _recordingOverlay(context),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (Platform.isAndroid && active && !_video)
            ValueListenableBuilder<String?>(
              valueListenable: _backend.transcript,
              builder: (context, text, _) => text == null
                  ? const SizedBox.shrink()
                  : Container(
                      margin: const EdgeInsets.fromLTRB(12, 4, 12, 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: p.surfaceElevated.withValues(alpha: .94),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: p.primary.withValues(alpha: .65),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: p.primary.withValues(alpha: .18),
                            blurRadius: 14,
                          ),
                        ],
                      ),
                      child: Text(
                        text.isEmpty
                            ? tr(context, 'Listening…', 'در حال شنیدن…')
                            : text,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
            ),
          if (_voice.error != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Text(
                tr(
                  context,
                  _voice.error == 'send_failed'
                      ? 'Not sent. Your draft is kept; tap Send to retry.'
                      : _voice.error == 'recording_too_short'
                      ? 'Record for at least one second after capture starts.'
                      : _voice.error == 'recording_failed'
                      ? 'Could not save this take. Check available storage and try again.'
                      : _video
                      ? 'Video recording unavailable or too short. Check camera and microphone permissions.'
                      : 'Recording unavailable or too short. Check microphone permission and retry.',
                  _voice.error == 'send_failed'
                      ? 'ارسال نشد؛ پیش‌نویس حفظ شد. دوباره ارسال کنید.'
                      : _voice.error == 'recording_too_short'
                      ? 'بعد از شروع ضبط، حداقل یک ثانیه صبر کنید.'
                      : _voice.error == 'recording_failed'
                      ? 'ضبط ذخیره نشد. فضای خالی دستگاه را بررسی کنید و دوباره تلاش کنید.'
                      : _video
                      ? 'ضبط ویدیو ممکن نشد یا کوتاه بود؛ مجوز دوربین و میکروفون را بررسی کنید.'
                      : 'ضبط ممکن نشد یا خیلی کوتاه بود؛ مجوز میکروفون را بررسی کنید.',
                ),
                style: Theme.of(
                  context,
                ).textTheme.labelSmall?.copyWith(color: p.critical),
              ),
            ),
          LoomGlassComposer(
            leading: active || _retaking ? null : widget.expressions,
            onContentInserted: widget.onContentInserted,
            controller: widget.controller,
            focusNode: widget.focusNode,
            enabled: widget.enabled && !active && !_retaking,
            sending: widget.sending,
            hintText: tr(context, 'Message', 'پیام'),
            attachTooltip: tr(context, 'Attach', 'پیوست'),
            voiceTooltip: tooltip,
            sendTooltip: tr(context, 'Send', 'ارسال'),
            attachmentKey: _attachmentKey,
            onAttach: active || _retaking
                ? null
                : () {
                    widget.onAttachmentOrigin?.call(
                      LoomOrigin.of(_attachmentKey.currentContext),
                    );
                    widget.onAttach?.call();
                  },
            onSend: widget.onSend,
            inputOverride: input,
            actionOverride: Tooltip(
              key: _recordActionKey,
              message: tooltip,
              child: Semantics(
                button: true,
                label: tooltip,
                onLongPress:
                    widget.enabled &&
                        !widget.sending &&
                        !_retaking &&
                        !active &&
                        !hasText
                    ? () {
                        _previewAllowed = true;
                        unawaited(_voice.start(locked: true));
                      }
                    : null,
                child: Listener(
                  behavior: HitTestBehavior.opaque,
                  onPointerDown: (e) {
                    if (_recordPointer == null &&
                        _video &&
                        !active &&
                        !hasText &&
                        widget.enabled &&
                        !widget.sending) {
                      _recordPointer = e.pointer;
                      _down = e.position;
                    }
                  },
                  onPointerMove: (e) {
                    if (_recordPointer == e.pointer) _trackSlide(e.position);
                  },
                  onPointerUp: (e) {
                    if (_recordPointer == e.pointer) {
                      _trackSlide(e.position);
                      _recordPointer = null;
                    }
                  },
                  onPointerCancel: (e) {
                    if (_recordPointer == e.pointer) _recordPointer = null;
                  },
                  child: LoomHoldRecordAction(
                    onStart: _begin,
                    onMove: _move,
                    onEnd: (details) async {
                      if (_held && _video) _trackSlide(details.globalPosition);
                      final epoch = _gestureEpoch;
                      final held = _held;
                      _held = false;
                      if (!held || _voice.phase == VoicePhase.locked) return;
                      final preparing =
                          _video && _voice.phase == VoicePhase.starting;
                      await _voice.release();
                      if (preparing &&
                          context.mounted &&
                          epoch == _gestureEpoch &&
                          !_voice.active &&
                          !LoomAppLock.instance.locked) {
                        ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                          SnackBar(
                            content: Text(
                              tr(
                                context,
                                'Hold until the camera opens, or swipe up to lock recording.',
                                'تا باز شدن دوربین نگه دارید یا برای قفل ضبط، دکمه را بالا بکشید.',
                              ),
                            ),
                          ),
                        );
                      }
                      if (mounted && epoch == _gestureEpoch) {
                        // Releasing stops into a local preview. Send is always
                        // explicit so a user can inspect or discard the recording.
                        _changed();
                      }
                    },
                    onCancel: () {
                      if (_held) _cancel();
                    },
                    onTap: !widget.enabled || busy || widget.sending
                        ? null
                        : () {
                            if (phase == VoicePhase.draft) {
                              unawaited(_sendVoice());
                            } else if (phase == VoicePhase.locked ||
                                phase == VoicePhase.paused) {
                              // The lock bar owns pause/stop; the circle sends.
                              if (_video) {
                                unawaited(_voice.stop());
                              } else {
                                unawaited(_sendNow());
                              }
                            } else if (!active && hasText) {
                              widget.onSend?.call();
                            } else if (!active &&
                                LoomMediaCapabilities.cameraCapture) {
                              unawaited(HapticFeedback.selectionClick());
                              setState(() => _video = !_video);
                            } else if (!active) {
                              unawaited(_voice.start(locked: true));
                            }
                          },
                    child: LoomPressable(
                      enabled: widget.enabled && !busy && !widget.sending,
                      child: AnimatedContainer(
                        duration:
                            LoomAccessibility.fromContext(context).reduceMotion
                            ? Duration.zero
                            : LoomMotion.base,
                        margin: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: _voice.capturing
                              ? p.critical
                              : !active && !hasText
                              ? p.primaryContainer
                              : p.primary,
                          shape: BoxShape.circle,
                        ),
                        child: busy || widget.sending
                            ? Padding(
                                padding: const EdgeInsets.all(14),
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: p.onPrimary,
                                ),
                              )
                            : LoomComposerMorph(
                                child: Icon(
                                  phase == VoicePhase.locked ||
                                          phase == VoicePhase.paused
                                      ? _video
                                            ? LoomIcons.stop
                                            : LoomIcons.send_rounded
                                      : phase == VoicePhase.draft || hasText
                                      ? LoomIcons.arrow_upward_rounded
                                      : _video
                                      ? LoomIcons.videocam_rounded
                                      : LoomIcons.mic_rounded,
                                  key: ValueKey(
                                    phase == VoicePhase.locked ||
                                            phase == VoicePhase.paused
                                        ? 'send'
                                        : phase == VoicePhase.draft || hasText
                                        ? 'send'
                                        : _video
                                        ? 'video'
                                        : 'voice',
                                  ),
                                  color: !active && !hasText
                                      ? p.primaryStrong
                                      : p.onPrimary,
                                ),
                              ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Live recording level indicator. Mirrors the playback waveform look so the
/// recorded voice draft and the draft player read as the same material.
/// Listens to the draft controller itself so bars glide at the amplitude
/// stream cadence without rebuilding the surrounding composer.
class _LiveWaveform extends StatefulWidget {
  const _LiveWaveform({required this.controller, required this.color});

  final VoiceDraftController controller;
  final Color color;

  @override
  State<_LiveWaveform> createState() => _LiveWaveformState();
}

class _LiveWaveformState extends State<_LiveWaveform> {
  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void didUpdateWidget(covariant _LiveWaveform oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_changed);
      widget.controller.addListener(_changed);
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = LoomAccessibility.fromContext(context).reduceMotion;
    final peaks = widget.controller.waveform;
    return CustomPaint(
      size: const Size(double.infinity, 26),
      painter: _LiveWaveformPainter(
        peaks: peaks,
        color: widget.color,
        baseline: reduceMotion || peaks.isEmpty,
      ),
    );
  }
}

/// A compact circular recording action in the same material language as the
/// voice-sender button: tinted red for secondary acts (pause, stop-to-review)
/// and solid red for the primary one.
class _RecordActionButton extends StatelessWidget {
  const _RecordActionButton({
    required this.tooltip,
    required this.icon,
    required this.onTap,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: p.critical.withValues(alpha: .14),
        shape: const CircleBorder(side: BorderSide(color: Colors.transparent)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 19, color: p.critical),
          ),
        ),
      ),
    );
  }
}

/// Pulsing red dot that keeps the recording bar feeling alive while capture
/// runs, and rests as a hollow ring while paused.
class _RecordingPulse extends StatefulWidget {
  const _RecordingPulse({required this.color, required this.paused});

  final Color color;
  final bool paused;

  @override
  State<_RecordingPulse> createState() => _RecordingPulseState();
}

class _RecordingPulseState extends State<_RecordingPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(
    vsync: this,
    duration: const Duration(
      milliseconds: 850,
    ), // repeating: keep literal period
  );
  bool _reduceMotion = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = LoomAccessibility.fromContext(context).reduceMotion;
    _sync();
  }

  @override
  void didUpdateWidget(covariant _RecordingPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (!widget.paused && !_reduceMotion) {
      if (!_motion.isAnimating) _motion.repeat(reverse: true);
    } else {
      _motion.stop();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.paused) {
      return Container(
        width: 11,
        height: 11,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.color.withValues(alpha: .25),
        ),
      );
    }
    return AnimatedBuilder(
      animation: _motion,
      builder: (context, _) {
        final t = LoomMotion.inOut.transform(_motion.value);
        return Transform.scale(
          scale: _reduceMotion ? 1 : .8 + .35 * t,
          child: Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color.withValues(alpha: .5 + .5 * t),
            ),
          ),
        );
      },
    );
  }
}

class _LiveWaveformPainter extends CustomPainter {
  _LiveWaveformPainter({
    required this.peaks,
    required this.color,
    required this.baseline,
  });

  final List<double> peaks;
  final Color color;
  final bool baseline;

  @override
  void paint(Canvas canvas, Size size) {
    if (baseline) {
      final track = Paint()
        ..color = color.withAlphaFraction(.22)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(0, size.height / 2),
        Offset(size.width, size.height / 2),
        track,
      );
      return;
    }
    final paint = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    const gap = 2.6;
    final count = (size.width / (2.4 + gap)).floor().clamp(2, 96);
    final middle = size.height / 2;
    for (var i = 0; i < count; i++) {
      // Newest sample at the leading edge (right in LTR, left in RTL).
      final sourceIndex = peaks.length - 1 - i;
      if (sourceIndex < 0) break;
      final peak = peaks[sourceIndex].clamp(0.0, 1.0);
      final height = (size.height * .92 * peak).clamp(2.5, size.height * .92);
      final x = size.width - (i * (2.4 + gap)) - 1.2;
      canvas.drawLine(
        Offset(x, middle - height / 2),
        Offset(x, middle + height / 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_LiveWaveformPainter old) =>
      old.baseline != baseline ||
      old.color != color ||
      old.peaks.length != peaks.length ||
      (peaks.isNotEmpty &&
          old.peaks.isNotEmpty &&
          old.peaks.last != peaks.last);
}

/// Flat elevated card hosting the recording overlay controls, so buttons stay
/// readable over the blurred chat backdrop.
class _OverlayControlsCard extends StatelessWidget {
  const _OverlayControlsCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
      child: Material(
        color: p.surfaceElevated,
        elevation: 6,
        shadowColor: Colors.black45,
        borderRadius: BorderRadius.circular(32),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: child,
        ),
      ),
    );
  }
}
