part of 'messenger_shell.dart';

class _CameraTile extends StatefulWidget {
  const _CameraTile({required this.active});
  final bool active;
  @override
  State<_CameraTile> createState() => _CameraTileState();
}

class _CameraTileState extends State<_CameraTile> with WidgetsBindingObserver {
  CameraController? camera;
  int serial = 0;
  bool visible = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    LoomAppLock.instance.addListener(refresh);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final front = ModalRoute.isCurrentOf(context) == true;
    if (visible != front) {
      visible = front;
      refresh();
    }
  }

  @override
  void didUpdateWidget(_CameraTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) refresh();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => refresh();
  void refresh() {
    unawaited(update(++serial));
  }

  Future<void> update(int id) async {
    final old = camera;
    camera = null;
    if (old != null) {
      if (mounted) setState(() {});
      await old.dispose();
    }
    if (!mounted ||
        serial != id ||
        !visible ||
        !widget.active ||
        LoomAppLock.instance.locked ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    CameraController? next;
    try {
      if (await const MethodChannel(
            'loom/health',
          ).invokeMethod<bool>('cameraGranted') !=
          true) {
        return;
      }
      final devices = await availableCameras();
      if (!mounted || serial != id || devices.isEmpty) return;
      next = CameraController(
        devices.firstWhere(
          (e) => e.lensDirection == CameraLensDirection.back,
          orElse: () => devices.first,
        ),
        ResolutionPreset.low,
        enableAudio: false,
      );
      await next.initialize();
      if (!mounted || serial != id) return;
      setState(() => camera = next);
      next = null;
    } catch (_) {
      /* Tap still opens the dedicated camera. */
    } finally {
      await next?.dispose();
    }
  }

  @override
  void dispose() {
    ++serial;
    WidgetsBinding.instance.removeObserver(this);
    LoomAppLock.instance.removeListener(refresh);
    unawaited(camera?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final live = camera;
    return Semantics(
      label: tr(context, 'Open camera', 'باز کردن دوربین'),
      button: true,
      child: GestureDetector(
        onTap: !widget.active
            ? null
            : () async {
                visible = false;
                await update(++serial);
                if (context.mounted &&
                    !LoomAppLock.instance.locked &&
                    ModalRoute.of(context)?.isCurrent == true) {
                  Navigator.pop(context, 'camera');
                }
              },
        child: ColoredBox(
          color: Colors.black87,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (live != null)
                FittedBox(
                  fit: BoxFit.cover,
                  clipBehavior: Clip.hardEdge,
                  child: SizedBox(
                    width: live.value.previewSize!.height,
                    height: live.value.previewSize!.width,
                    child: CameraPreview(live),
                  ),
                ),
              Align(
                alignment: live == null ? Alignment.center : Alignment.topRight,
                child: const Padding(
                  padding: EdgeInsets.all(9),
                  child: Icon(
                    LoomIcons.camera_alt_outlined,
                    color: Colors.white,
                    shadows: [Shadow(blurRadius: 6)],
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

class _TrimMovie extends StatefulWidget {
  const _TrimMovie(this.source);
  final File source;
  @override
  State<_TrimMovie> createState() => _TrimMovieState();
}

class _TrimMovieState extends State<_TrimMovie> {
  late final player = VideoPlayerController.file(widget.source);
  RangeValues? range;
  bool mute = false, busy = false, failed = false;
  int length = 1;
  @override
  void initState() {
    super.initState();
    unawaited(init());
  }

  Future<void> init() async {
    try {
      await player.initialize();
      if (!mounted) return;
      length = math.max(
        1,
        (player.value.duration.inMilliseconds / 1000).ceil(),
      );
      player.addListener(stopAtEnd);
      setState(() => range = RangeValues(0, length.toDouble()));
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void stopAtEnd() {
    if (player.value.isPlaying &&
        player.value.position.inSeconds >= (range?.end ?? length)) {
      unawaited(player.pause());
    }
  }

  @override
  void dispose() {
    player.removeListener(stopAtEnd);
    unawaited(player.dispose());
    super.dispose();
  }

  Future<void> save() async {
    final r = range!;
    if (!mute && r.start == 0 && r.end == length) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      busy = true;
      failed = false;
    });
    try {
      await player.pause();
      // Android TrimDataSource takes seconds removed from each end.
      final info = await VideoCompress.compressVideo(
        widget.source.path,
        quality: VideoQuality.DefaultQuality,
        deleteOrigin: false,
        includeAudio: !mute,
        startTime: r.start.toInt(),
        duration: length - r.end.toInt(),
      );
      final output = info?.file;
      if (output == null ||
          info?.isCancel == true ||
          output.path == widget.source.path ||
          await output.length() == 0) {
        throw StateError('export');
      }
      if (mounted && !LoomAppLock.instance.locked) {
        Navigator.pop(context, output);
      } else {
        await output.delete();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = range;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Row(
              children: [
                const BackButton(color: Colors.white),
                const Spacer(),
                IconButton(
                  color: Colors.white,
                  onPressed: r == null || busy ? null : save,
                  icon: const Icon(LoomIcons.check),
                ),
              ],
            ),
            Expanded(
              child: r == null
                  ? const SizedBox()
                  : Center(
                      child: AspectRatio(
                        aspectRatio: player.value.aspectRatio,
                        child: VideoPlayer(player),
                      ),
                    ),
            ),
            if (failed)
              Text(
                tr(context, 'Video editing failed', 'ویرایش ویدیو ناموفق بود'),
                style: const TextStyle(color: Colors.white),
              ),
            if (busy) const LinearProgressIndicator(),
            if (r != null) ...[
              RangeSlider(
                values: r,
                max: length.toDouble(),
                divisions: length,
                onChanged: busy
                    ? null
                    : (v) {
                        if (v.end - v.start < 1) return;
                        setState(() => range = v);
                        unawaited(
                          player.seekTo(
                            Duration(
                              seconds:
                                  (v.start != r.start ? v.start : v.end - 1)
                                      .toInt(),
                            ),
                          ),
                        );
                      },
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  ValueListenableBuilder(
                    valueListenable: player,
                    builder: (_, v, _) => IconButton(
                      color: Colors.white,
                      onPressed: busy
                          ? null
                          : () async {
                              if (v.isPlaying) {
                                await player.pause();
                              } else {
                                await player.seekTo(
                                  Duration(seconds: r.start.toInt()),
                                );
                                if (mounted) await player.play();
                              }
                            },
                      icon: Icon(
                        v.isPlaying ? LoomIcons.pause : LoomIcons.play_arrow,
                      ),
                    ),
                  ),
                  Text(
                    '${r.start.toInt()}s – ${r.end.toInt()}s',
                    style: const TextStyle(color: Colors.white),
                  ),
                  IconButton(
                    color: Colors.white,
                    onPressed: busy
                        ? null
                        : () {
                            setState(() => mute = !mute);
                            unawaited(player.setVolume(mute ? 0 : 1));
                          },
                    icon: Icon(
                      mute
                          ? LoomIcons.volume_off_outlined
                          : LoomIcons.volume_up_rounded,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

typedef _InkMark = ({
  Color color,
  double width,
  List<Offset> points,
  String? label,
});

class _Markup extends StatefulWidget {
  const _Markup(this.source);
  final File source;
  @override
  State<_Markup> createState() => _MarkupState();
}

class _MarkupState extends State<_Markup> {
  ui.Image? image;
  final marks = <_InkMark>[];
  Color ink = Colors.white;
  double width = 5;
  bool busy = false, failed = false;
  String? stamp;
  @override
  void initState() {
    super.initState();
    unawaited(load());
  }

  Future<void> load() async {
    try {
      final buffer = await ui.ImmutableBuffer.fromFilePath(widget.source.path);
      final desc = await ui.ImageDescriptor.encoded(buffer);
      try {
        final scale = math.min(1.0, 3072 / math.max(desc.width, desc.height));
        final codec = await desc.instantiateCodec(
          targetWidth: math.max(1, (desc.width * scale).round()),
        );
        try {
          final frame = await codec.getNextFrame();
          if (!mounted) {
            frame.image.dispose();
            return;
          }
          setState(() => image = frame.image);
        } finally {
          codec.dispose();
        }
      } finally {
        desc.dispose();
        buffer.dispose();
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  void dispose() {
    image?.dispose();
    super.dispose();
  }

  Future<void> save() async {
    final src = image!;
    if (marks.isEmpty) {
      Navigator.pop(context);
      return;
    }
    setState(() => busy = true);
    try {
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder)..drawImage(src, Offset.zero, Paint());
      _InkPainter(
        marks,
      ).paint(canvas, Size(src.width.toDouble(), src.height.toDouble()));
      final picture = recorder.endRecording();
      try {
        final result = await picture.toImage(src.width, src.height);
        try {
          final data = await result.toByteData(format: ui.ImageByteFormat.png);
          final folder = await getTemporaryDirectory();
          if (!mounted || LoomAppLock.instance.locked) return;
          final out = await File(
            '${folder.path}/loom-mark-${DateTime.now().microsecondsSinceEpoch}.png',
          ).writeAsBytes(data!.buffer.asUint8List());
          if (mounted && !LoomAppLock.instance.locked) {
            Navigator.pop(context, out);
          } else {
            await out.delete();
          }
        } finally {
          result.dispose();
        }
      } finally {
        picture.dispose();
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          failed = true;
        });
      }
    }
  }

  Future<void> text() async {
    final label = await showDialog<String>(
      context: context,
      builder: (c) => _MediaPreviewGuard(
        child: AlertDialog(
          content: TextField(
            autofocus: true,
            maxLength: 80,
            textInputAction: TextInputAction.done,
            onSubmitted: (s) => Navigator.pop(c, s.trim()),
          ),
        ),
      ),
    );
    if (mounted && label != null && label.isNotEmpty) {
      setState(() => stamp = label);
    }
  }

  @override
  Widget build(BuildContext context) {
    final src = image;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: IconTheme(
          data: const IconThemeData(color: Colors.white),
          child: Column(
            children: [
              Row(
                children: [
                  const BackButton(color: Colors.white),
                  IconButton(
                    onPressed: busy || marks.isEmpty
                        ? null
                        : () => setState(marks.removeLast),
                    icon: const Icon(LoomIcons.undo_rounded),
                  ),
                  TextButton(
                    onPressed: busy ? null : () => setState(marks.clear),
                    child: Text(tr(context, 'Clear all', 'پاک کردن همه')),
                  ),
                  const Spacer(),
                  IconButton(
                    onPressed: busy || src == null ? null : save,
                    icon: const Icon(LoomIcons.check),
                  ),
                ],
              ),
              if (busy) const LinearProgressIndicator(),
              if (failed)
                Text(
                  tr(
                    context,
                    'Image editing failed',
                    'ویرایش تصویر ناموفق بود',
                  ),
                  style: const TextStyle(color: Colors.white),
                ),
              Expanded(
                child: src == null
                    ? const SizedBox()
                    : Center(
                        child: AspectRatio(
                          aspectRatio: src.width / src.height,
                          child: LayoutBuilder(
                            builder: (_, box) {
                              final size = box.biggest;
                              Offset point(Offset p) =>
                                  Offset(p.dx / size.width, p.dy / size.height);
                              return ClipRect(
                                child: Listener(
                                  onPointerDown: busy
                                      ? null
                                      : (e) => setState(() {
                                          marks.add((
                                            points: [point(e.localPosition)],
                                            color: ink,
                                            width: width / size.width,
                                            label: stamp,
                                          ));
                                          stamp = null;
                                        }),
                                  onPointerMove: busy
                                      ? null
                                      : (e) {
                                          if (marks.isEmpty) return;
                                          setState(() {
                                            if (marks.last.label != null) {
                                              marks.last.points.clear();
                                            }
                                            marks.last.points.add(
                                              point(e.localPosition),
                                            );
                                          });
                                        },
                                  child: CustomPaint(
                                    foregroundPainter: _InkPainter(marks),
                                    child: RawImage(
                                      image: src,
                                      fit: BoxFit.fill,
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
              ),
              if (stamp != null)
                Text(
                  tr(
                    context,
                    'Tap the photo to place',
                    'برای قرار دادن روی عکس بزنید',
                  ),
                  style: const TextStyle(color: Colors.white),
                ),
              Row(
                children: [
                  IconButton(
                    onPressed: () => setState(() => stamp = null),
                    icon: Icon(LoomIcons.draw_rounded, color: ink),
                  ),
                  Expanded(
                    child: Slider(
                      value: width,
                      min: 1,
                      max: 22,
                      onChanged: (v) => setState(() => width = v),
                    ),
                  ),
                  IconButton(
                    onPressed: text,
                    icon: const Icon(LoomIcons.text_fields),
                  ),
                ],
              ),
              LoomGlassSurface(
                radius: 30,
                tint: Colors.white12,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final c in const [
                        Colors.white,
                        Colors.black,
                        Colors.red,
                        Colors.amber,
                        Colors.lightGreen,
                        Colors.cyan,
                        Colors.purple,
                      ])
                        IconButton(
                          onPressed: () => setState(() => ink = c),
                          icon: Icon(
                            c == ink
                                ? LoomIcons.check_circle_rounded
                                : LoomIcons.circle,
                            color: c,
                          ),
                        ),
                      for (final emoji in const ['❤️', '🔥', '😂', '✨', '😎'])
                        TextButton(
                          onPressed: () => setState(() => stamp = emoji),
                          child: Text(
                            emoji,
                            style: const TextStyle(fontSize: 24),
                          ),
                        ),
                    ],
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

class _InkPainter extends CustomPainter {
  _InkPainter(this.marks);
  final List<_InkMark> marks;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    for (final mark in marks) {
      Offset pixel(Offset p) => Offset(p.dx * size.width, p.dy * size.height);
      final start = pixel(mark.points.first);
      final label = mark.label;
      if (label != null) {
        final text = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              color: mark.color,
              fontSize: (.04 + mark.width * 2) * size.width,
            ),
          ),
          textDirection: RegExp(r'[؀-ۿ]').hasMatch(label)
              ? TextDirection.rtl
              : TextDirection.ltr,
        )..layout(maxWidth: size.width * .9);
        text.paint(canvas, start - text.size.center(Offset.zero));
        text.dispose();
        continue;
      }
      final pen = Paint()
        ..color = mark.color
        ..strokeCap = StrokeCap.round
        ..strokeWidth = mark.width * size.width;
      canvas.drawCircle(start, pen.strokeWidth / 2, pen);
      for (int i = 1; i < mark.points.length; i++) {
        canvas.drawLine(pixel(mark.points[i - 1]), pixel(mark.points[i]), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_InkPainter oldDelegate) => true;
}
