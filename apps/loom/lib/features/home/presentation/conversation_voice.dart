part of 'messenger_shell.dart';

class _VoiceMessage extends StatefulWidget {
  const _VoiceMessage({
    required this.bytes,
    required this.messageId,
    this.duration,
    this.mine = false,
    this.title,
    this.music = false,
    this.waveform = const [],
  });
  final String messageId;
  final Duration? duration;
  final bool mine;
  final String? title;
  final bool music;
  final List<double> waveform;
  final Uint8List bytes;
  @override
  State<_VoiceMessage> createState() => _VoiceMessageState();
}

class _VoiceMessageState extends State<_VoiceMessage> {
  String? _transcript;
  bool _expanded = false;

  Future<void> _toggleText() async {
    final id = widget.messageId;
    if (_transcript != null) {
      setState(() => _expanded = !_expanded);
      return;
    }
    final result = await _showTinyAsr(context, widget.bytes, true);
    if (!mounted ||
        id != widget.messageId ||
        LoomAppLock.instance.locked ||
        result == null ||
        result.isEmpty) {
      return;
    }
    setState(() {
      _transcript = result;
      _expanded = true;
    });
  }

  @override
  void didUpdateWidget(covariant _VoiceMessage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.messageId != widget.messageId) {
      _transcript = null;
      _expanded = false;
    }
  }

  File? _file;
  Directory? _folder;
  bool _failed = false, _preparing = false;
  @override
  void initState() {
    super.initState();
    LoomAppLock.instance.addListener(_locked);
    unawaited(_prepare());
  }

  void _locked() {
    if (LoomAppLock.instance.locked) {
      _transcript = null;
      _expanded = false;
      unawaited(_remove());
    }
  }

  Future<void> _prepare() async {
    if (_preparing || !mounted || LoomAppLock.instance.locked) return;
    _preparing = true;
    try {
      final temp = await getTemporaryDirectory();
      final root = await Directory(
        '${temp.path}/loom_media_view',
      ).create(recursive: true);
      final folder = await root.createTemp('voice_');
      _folder = folder;
      if (!mounted || LoomAppLock.instance.locked) {
        await _remove();
        return;
      }
      final file = File('${folder.path}/voice.m4a');
      await file.writeAsBytes(widget.bytes, flush: true);
      if (!mounted || LoomAppLock.instance.locked) {
        await _remove();
        return;
      }
      // Show the row before metadata extraction / playlist storage finishes.
      setState(() => _file = file);
      if (widget.music) {
        await LoomPlaybackController.instance.registerMusic(
          file,
          widget.messageId,
          widget.title ?? 'Music',
          '',
        );
        if (!mounted || LoomAppLock.instance.locked) {
          await _remove();
          return;
        }
      }
    } catch (_) {
      await _remove();
      if (mounted) {
        setState(() => _failed = true);
      }
    } finally {
      _preparing = false;
    }
  }

  Future<void> _remove({bool notify = true}) async {
    final folder = _folder;
    _folder = null;
    _file = null;
    if (notify && mounted) {
      setState(() {});
    }
    try {
      await folder?.delete(recursive: true);
    } catch (_) {}
  }

  @override
  void dispose() {
    LoomAppLock.instance.removeListener(_locked);
    unawaited(_remove(notify: false));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LoomAppLock.instance.locked
      ? const SizedBox.shrink()
      : ConstrainedBox(
          constraints: const BoxConstraints(minHeight: LoomSizing.audioRowMin),
          child: _file != null
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      textDirection: TextDirection.ltr,
                      children: [
                        Expanded(
                          child: LoomAudioTile(
                            file: _file!,
                            music: widget.music,
                            sourceId: widget.messageId,
                            duration: widget.duration,
                            foreground: widget.mine
                                ? context.loom.textPrimary
                                : null,
                            title:
                                widget.title ??
                                tr(context, 'Voice message', 'پیام صوتی'),
                            subtitle: '',
                            embedded: widget.music,
                            waveform: widget.waveform,
                          ),
                        ),
                        if (Platform.isAndroid && !widget.music)
                          IconButton(
                            tooltip: tr(context, 'Transcribe', 'تبدیل به متن'),
                            onPressed: _toggleText,
                            icon: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: context.loom.primary.withValues(
                                  alpha: .13,
                                ),
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Text(
                                _expanded ? '↑' : '→A',
                                textDirection: TextDirection.ltr,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    AnimatedSize(
                      duration: const Duration(milliseconds: 180),
                      alignment: Alignment.topCenter,
                      child: _expanded && _transcript != null
                          ? Padding(
                              padding: const EdgeInsets.fromLTRB(8, 6, 8, 4),
                              child: SelectableText(
                                _transcript!,
                                textDirection:
                                    RegExp(r'[؀-ۿ]').hasMatch(_transcript!)
                                    ? TextDirection.rtl
                                    : TextDirection.ltr,
                                style: const TextStyle(height: 1.55),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                )
              : _failed
              ? IconButton(
                  tooltip: tr(
                    context,
                    'Retry preparing audio',
                    'تلاش دوباره برای آماده‌سازی صدا',
                  ),
                  icon: const Icon(LoomIcons.refresh_rounded),
                  onPressed: () {
                    setState(() => _failed = false);
                    unawaited(_prepare());
                  },
                )
              : Row(
                  children: [
                    const SizedBox.square(
                      dimension: LoomIconSize.standard,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: LoomSpacing.sm),
                    Expanded(
                      child: Text(
                        tr(
                          context,
                          'Preparing audio…',
                          'در حال آماده‌سازی صدا…',
                        ),
                      ),
                    ),
                  ],
                ),
        );
}

class _RoundVideoMessage extends StatefulWidget {
  const _RoundVideoMessage({
    required this.bytes,
    this.onOpen,
    this.round = true,
    this.loop = false,
    this.aspectRatio = 1.3,
  });
  final Uint8List bytes;
  final VoidCallback? onOpen;
  final bool round, loop;
  final double aspectRatio;
  @override
  State<_RoundVideoMessage> createState() => _RoundVideoMessageState();
}

class _RoundVideoMessageState extends State<_RoundVideoMessage>
    with WidgetsBindingObserver {
  VideoPlayerController? _player;
  Directory? _folder;
  bool _ready = false, _failed = false, _pausedByUser = false, _visible = false;
  ScrollPosition? _scrollPosition;
  Future<void> _pauseVideo() async {
    await _player?.pause();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final position = Scrollable.maybeOf(context)?.position;
    if (_scrollPosition != position) {
      _scrollPosition?.removeListener(_checkVisibility);
      _scrollPosition = position;
      _scrollPosition?.addListener(_checkVisibility);
    }
    if (!TickerMode.valuesOf(context).enabled) unawaited(_pauseVideo());
  }

  void _checkVisibility() {
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final visible =
        rect.overlaps(Offset.zero & MediaQuery.sizeOf(context)) &&
        TickerMode.valuesOf(context).enabled;
    if (visible == _visible) return;
    _visible = visible;
    if (!visible) {
      unawaited(_pauseVideo());
    } else if (widget.loop &&
        _ready &&
        !_pausedByUser &&
        !MediaQuery.disableAnimationsOf(context) &&
        !LoomAppLock.instance.locked &&
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed &&
        ModalRoute.of(context)?.isCurrent == true) {
      unawaited(_player?.play());
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    LoomAppLock.instance.addListener(_locked);
    unawaited(_prepare());
  }

  void _locked() {
    if (LoomAppLock.instance.locked) {
      unawaited(_cleanup());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) {
      unawaited(_player?.pause());
    }
  }

  Future<void> _prepare() async {
    try {
      final temp = await getTemporaryDirectory();
      final root = await Directory(
        '${temp.path}/loom_media_view',
      ).create(recursive: true);
      final folder = await root.createTemp('round_');
      _folder = folder;
      if (!mounted || LoomAppLock.instance.locked) {
        await _cleanup();
        return;
      }
      final file = File('${folder.path}/video.mp4');
      await file.writeAsBytes(widget.bytes, flush: true);
      if (!mounted || LoomAppLock.instance.locked) {
        await _cleanup();
        return;
      }
      final player = VideoPlayerController.file(file);
      _player = player;
      await player.initialize();
      if (!mounted || LoomAppLock.instance.locked) {
        await _cleanup();
        return;
      }
      if (widget.loop) {
        await player.setVolume(0);
        await player.setLooping(true);
        if (!mounted || LoomAppLock.instance.locked) return;
      }
      setState(() => _ready = true);
      _visible = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _checkVisibility();
      });
    } catch (_) {
      await _cleanup();
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  Future<void> _cleanup() async {
    LoomPlaybackController.instance.releaseVideo(_pauseVideo);
    final player = _player, folder = _folder;
    _player = null;
    _folder = null;
    _ready = false;
    try {
      await player?.dispose();
    } catch (_) {}
    try {
      await folder?.delete(recursive: true);
    } catch (_) {}
  }

  @override
  void dispose() {
    _scrollPosition?.removeListener(_checkVisibility);
    LoomAppLock.instance.removeListener(_locked);
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_cleanup());
    super.dispose();
  }

  Future<void> _toggle() async {
    final player = _player;
    if (player == null || LoomAppLock.instance.locked) {
      return;
    }
    try {
      if (player.value.isPlaying) {
        _pausedByUser = true;
        await player.pause();
      } else {
        if (player.value.position >= player.value.duration) {
          await player.seekTo(Duration.zero);
        }
        _pausedByUser = false;
        if (!widget.loop &&
            !await LoomPlaybackController.instance.claimVideo(_pauseVideo)) {
          return;
        }
        if (!mounted || LoomAppLock.instance.locked) return;
        await player.play();
      }
      if (mounted) {
        setState(() {});
      }
    } catch (_) {
      if (mounted) {
        setState(() => _failed = true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (LoomAppLock.instance.locked) {
      return const SizedBox.shrink();
    }
    if (_failed) {
      return Column(
        children: [
          Text(
            tr(
              context,
              'Inline video playback unavailable on this device',
              'پخش ویدیو در چت روی این دستگاه ممکن نیست',
            ),
          ),
          TextButton.icon(
            onPressed: () async {
              setState(() => _failed = false);
              await _cleanup();
              if (mounted && !LoomAppLock.instance.locked) await _prepare();
            },
            icon: const Icon(LoomIcons.refresh_rounded),
            label: Text(tr(context, 'Retry playback', 'تلاش دوباره برای پخش')),
          ),
          TextButton.icon(
            onPressed: widget.onOpen,
            icon: const Icon(LoomIcons.open_in_new),
            label: Text(tr(context, 'Open video', 'باز کردن ویدیو')),
          ),
        ],
      );
    }
    final player = _player;
    final frame = AspectRatio(
      aspectRatio: LoomMediaPreparation.videoPreviewAspect(
        round: widget.round,
        playerAspect: _ready && player != null
            ? player.value.aspectRatio
            : null,
        fallback: widget.aspectRatio,
      ),
      child: Material(
        color: Colors.black,
        child: InkWell(
          onTap: _ready ? _toggle : null,
          child: !_ready || player == null
              ? const Center(child: CircularProgressIndicator())
              : ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: player,
                  builder: (context, value, _) {
                    final progress = value.duration.inMilliseconds == 0
                        ? 0.0
                        : (value.position.inMilliseconds /
                                  value.duration.inMilliseconds)
                              .clamp(0.0, 1.0)
                              .toDouble();
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        // Video notes are edge-to-edge circular thumbnails:
                        // center-crop like a camera preview instead of
                        // letterboxing the clip with dark wedges.
                        const ColoredBox(color: Colors.black),
                        FittedBox(
                          fit: widget.round ? BoxFit.cover : BoxFit.contain,
                          child: SizedBox(
                            width: value.size.width,
                            height: value.size.height,
                            child: VideoPlayer(player),
                          ),
                        ),
                        if (widget.loop)
                          const PositionedDirectional(
                            top: 8,
                            start: 8,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: Colors.black54,
                                borderRadius: BorderRadius.all(
                                  Radius.circular(9),
                                ),
                              ),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                child: Text(
                                  'GIF',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        if (!value.isPlaying)
                          const Center(
                            child: Icon(
                              LoomIcons.play_circle_filled_rounded,
                              color: Colors.white,
                              size: 54,
                            ),
                          ),
                        Positioned(
                          bottom: widget.round ? 28 : 12,
                          left: widget.round ? 40 : 10,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: .45),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              mediaTime(
                                value.isPlaying
                                    ? value.position
                                    : value.duration,
                              ),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                        if (!widget.round && widget.onOpen != null)
                          Positioned(
                            top: 4,
                            right: 4,
                            child: IconButton(
                              tooltip: tr(context, 'Fullscreen', 'تمام‌صفحه'),
                              onPressed: () {
                                unawaited(_pauseVideo());
                                widget.onOpen!();
                              },
                              icon: const Icon(
                                LoomIcons.fullscreen_rounded,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        if (widget.round)
                          IgnorePointer(
                            child: CustomPaint(
                              painter: _VideoProgressRing(
                                progress,
                                context.loom.primary,
                              ),
                            ),
                          )
                        else
                          Positioned(
                            bottom: 0,
                            left: 0,
                            right: 0,
                            child: LinearProgressIndicator(
                              value: progress,
                              minHeight: 2,
                              backgroundColor: Colors.white24,
                            ),
                          ),
                      ],
                    );
                  },
                ),
        ),
      ),
    );
    return widget.round
        ? Stack(
            children: [
              ClipOval(child: frame),
              if (Platform.isAndroid)
                PositionedDirectional(
                  bottom: 0,
                  end: 0,
                  child: _SpeechButton(widget.bytes),
                ),
            ],
          )
        : ClipRRect(borderRadius: BorderRadius.circular(16), child: frame);
  }
}

class _VideoProgressRing extends CustomPainter {
  const _VideoProgressRing(this.progress, this.color);
  final double progress;
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = Colors.white24;
    canvas.drawOval(rect, paint);
    paint.color = color;
    canvas.drawArc(
      rect,
      -1.57079632679,
      6.28318530718 * progress,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _VideoProgressRing old) =>
      old.progress != progress || old.color != color;
}
