import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:loom_design/loom_design.dart';
import 'package:path_provider/path_provider.dart';

import '../../../app/loom_strings.dart';

Future<File?> showLoomImageEditor(
  BuildContext context, {
  required File source,
  bool adjust = false,
}) {
  return Navigator.of(context).push<File>(
    MaterialPageRoute<File>(
      fullscreenDialog: true,
      builder: (_) => _LoomImageEditor(source: source, adjust: adjust),
    ),
  );
}

typedef _Edit = ({
  Rect crop,
  Rect view,
  double? ratio,
  int turns,
  bool mirror,
  double angle,
  double light,
  double contrast,
  double saturation,
});
const _unit = Rect.fromLTWH(0, 0, 1, 1);
const _Edit _original = (
  crop: _unit,
  view: _unit,
  ratio: null,
  turns: 0,
  mirror: false,
  angle: 0.0,
  light: 0.0,
  contrast: 0.0,
  saturation: 0.0,
);

/// Rectangle in oriented image coordinates. Screen units never enter export.
Rect loomCropRect(Rect view, Rect crop) => Rect.fromLTWH(
  view.left + crop.left * view.width,
  view.top + crop.top * view.height,
  crop.width * view.width,
  crop.height * view.height,
);

class _LoomImageEditor extends StatefulWidget {
  const _LoomImageEditor({required this.source, required this.adjust});
  final bool adjust;
  final File source;
  @override
  State<_LoomImageEditor> createState() => _LoomImageEditorState();
}

class _LoomImageEditorState extends State<_LoomImageEditor> {
  ui.Image? image;
  bool saving = false, failed = false;
  late int tool = widget.adjust ? 1 : 0;
  _Edit state = _original;
  final undo = <_Edit>[], redo = <_Edit>[];
  _Edit? start;
  Offset origin = Offset.zero;
  int x = 0, y = 0;
  double get aspect {
    final a = image!.width / image!.height;
    return state.turns.isOdd ? 1 / a : a;
  }

  void update({
    Rect? crop,
    Rect? view,
    double? ratio,
    bool clearRatio = false,
    int? turns,
    bool? mirror,
    double? angle,
    double? light,
    double? contrast,
    double? saturation,
  }) {
    setState(
      () => state = (
        crop: crop ?? state.crop,
        view: view ?? state.view,
        ratio: clearRatio ? null : ratio ?? state.ratio,
        turns: turns ?? state.turns,
        mirror: mirror ?? state.mirror,
        angle: angle ?? state.angle,
        light: light ?? state.light,
        contrast: contrast ?? state.contrast,
        saturation: saturation ?? state.saturation,
      ),
    );
  }

  void remember() {
    if (undo.isEmpty || undo.last != state) undo.add(state);
    if (undo.length > 64) undo.removeAt(0);
    redo.clear();
  }

  void restore(List<_Edit> from, List<_Edit> to) => setState(() {
    to.add(state);
    state = from.removeLast();
  });
  @override
  void initState() {
    super.initState();
    load();
  }

  @override
  void dispose() {
    image?.dispose();
    super.dispose();
  }

  Future<ui.Image> decode(bool preview) async {
    if (await widget.source.length() > 64 * 1024 * 1024) {
      throw const FormatException();
    }
    final buffer = await ui.ImmutableBuffer.fromFilePath(widget.source.path);
    try {
      final info = await ui.ImageDescriptor.encoded(buffer);
      try {
        if (info.width * info.height > 24000000) throw const FormatException();
        final scale = preview
            ? math.min(1.0, 1440 / math.max(info.width, info.height))
            : 1.0;
        final codec = await info.instantiateCodec(
          targetWidth: math.max(1, (info.width * scale).round()),
          targetHeight: math.max(1, (info.height * scale).round()),
        );
        try {
          if (codec.frameCount != 1) throw const FormatException();
          return (await codec.getNextFrame()).image;
        } finally {
          codec.dispose();
        }
      } finally {
        info.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }

  Future<void> load() async {
    try {
      final decoded = await decode(true);
      if (!mounted) {
        decoded.dispose();
        return;
      }
      setState(() => image = decoded);
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> save() async {
    if (image == null || saving) return;
    final edit = state;
    setState(() => saving = true);
    ui.Image? source, output;
    ui.Picture? picture;
    File? file;
    try {
      source = await decode(false);
      if (!mounted) return;
      final size = edit.turns.isOdd
          ? Size(source.height.toDouble(), source.width.toDouble())
          : Size(source.width.toDouble(), source.height.toDouble());
      final rect = loomCropRect(edit.view, edit.crop);
      final width = math.max(1, (size.width * rect.width).round());
      final height = math.max(1, (size.height * rect.height).round());
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.translate(
        -edit.crop.left * size.width * edit.view.width,
        -edit.crop.top * size.height * edit.view.height,
      );
      _ImagePainter(source, edit).paint(
        canvas,
        Size(size.width * edit.view.width, size.height * edit.view.height),
      );
      picture = recorder.endRecording();
      output = await picture.toImage(width, height);
      final data = await output.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw const FormatException();
      final root = await getTemporaryDirectory();
      file = File(
        '${root.path}/loom-edited-${DateTime.now().microsecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(
        data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        flush: true,
      );
      if (!mounted || ModalRoute.of(context)?.isCurrent != true) {
        await file.delete();
        return;
      }
      Navigator.pop(context, file);
    } catch (_) {
      try {
        await file?.delete();
      } catch (_) {}
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(context, 'Could not save this image', 'ذخیرهٔ عکس ممکن نشد'),
            ),
          ),
        );
      }
    } finally {
      source?.dispose();
      output?.dispose();
      picture?.dispose();
      if (mounted) setState(() => saving = false);
    }
  }

  void begin(ScaleStartDetails d, Size size) {
    start = state;
    origin = d.localFocalPoint;
    remember();
    final c = state.crop;
    int edge(double v, double a, double b) {
      if ((v - a).abs() < 24 && (v - a).abs() <= (v - b).abs()) {
        return -1;
      }
      if ((v - b).abs() < 24) return 1;
      return 0;
    }

    x = edge(origin.dx, c.left * size.width, c.right * size.width);
    y = edge(origin.dy, c.top * size.height, c.bottom * size.height);
  }

  void change(ScaleUpdateDetails d, Size size) {
    final base = start;
    if (base == null || size.isEmpty) return;
    final delta = d.localFocalPoint - origin;
    final dx = delta.dx / size.width, dy = delta.dy / size.height;
    final r = base.crop;
    if (d.pointerCount > 1 || (x == 0 && y == 0 && base.view.width < 1)) {
      final v = base.view;
      final z = (v.width / math.max(.001, d.scale)).clamp(.05, 1.0);
      final left = v.left + (v.width - z) * origin.dx / size.width - dx * z;
      final top = v.top + (v.width - z) * origin.dy / size.height - dy * z;
      update(
        view: Rect.fromLTWH(left.clamp(0, 1 - z), top.clamp(0, 1 - z), z, z),
      );
      return;
    }
    if (x == 0 && y == 0) {
      update(
        crop: Rect.fromLTWH(
          (r.left + dx).clamp(0, 1 - r.width),
          (r.top + dy).clamp(0, 1 - r.height),
          r.width,
          r.height,
        ),
      );
      return;
    }
    final mx = math.min(r.width, 36 / size.width),
        my = math.min(r.height, 36 / size.height);
    final raw = Rect.fromLTRB(
      x < 0 ? (r.left + dx).clamp(0, r.right - mx) : r.left,
      y < 0 ? (r.top + dy).clamp(0, r.bottom - my) : r.top,
      x > 0 ? (r.right + dx).clamp(math.min(1.0, r.left + mx), 1) : r.right,
      y > 0 ? (r.bottom + dy).clamp(math.min(1.0, r.top + my), 1) : r.bottom,
    );
    if (state.ratio == null) {
      update(crop: raw);
      return;
    }
    final k = state.ratio! / aspect;
    final maxW = x < 0
        ? r.right
        : x > 0
        ? 1 - r.left
        : 2 * math.min(r.center.dx, 1 - r.center.dx);
    final maxH = y < 0
        ? r.bottom
        : y > 0
        ? 1 - r.top
        : 2 * math.min(r.center.dy, 1 - r.center.dy);
    final w = math.min(
      math.min(maxW, maxH * k),
      x == 0 || (y != 0 && dy.abs() > dx.abs()) ? raw.height * k : raw.width,
    );
    final h = w / k;
    update(
      crop: Rect.fromLTWH(
        x < 0
            ? r.right - w
            : x > 0
            ? r.left
            : r.center.dx - w / 2,
        y < 0
            ? r.bottom - h
            : y > 0
            ? r.top
            : r.center.dy - h / 2,
        w.toDouble(),
        h,
      ),
    );
  }

  Widget stage() => LayoutBuilder(
    builder: (context, b) {
      final w = math.min(b.maxWidth, b.maxHeight * aspect);
      final size = Size(w, w / aspect);
      final c = state.crop;
      return Center(
        child: SizedBox.fromSize(
          size: size,
          child: GestureDetector(
            onScaleStart: (d) => begin(d, size),
            onScaleUpdate: (d) => change(d, size),
            onDoubleTap: () {
              remember();
              update(view: _unit, crop: _unit, clearRatio: true);
            },
            child: CustomPaint(
              painter: _ImagePainter(image!, state),
              foregroundPainter: _CropMaskPainter(
                rect: Rect.fromLTWH(
                  c.left * w,
                  c.top * size.height,
                  c.width * w,
                  c.height * size.height,
                ),
                color: Colors.black54,
              ),
            ),
          ),
        ),
      );
    },
  );
  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    Widget slider(String label, double value, ValueChanged<double> on) => Row(
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            maxLines: 2,
            style: TextStyle(fontSize: 12, color: p.textSecondary),
          ),
        ),
        Expanded(
          child: Slider(
            value: value,
            min: -1,
            max: 1,
            onChangeStart: (_) => remember(),
            onChanged: on,
          ),
        ),
      ],
    );
    Widget choice(String label, bool active, VoidCallback on) => TextButton(
      onPressed: on,
      style: TextButton.styleFrom(
        shape: const StadiumBorder(),
        minimumSize: const Size(44, 36),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        foregroundColor: active ? p.onPrimary : p.textSecondary,
        backgroundColor: active ? p.primary : Colors.transparent,
      ),
      child: Text(label),
    );
    return Scaffold(
      backgroundColor: p.background,
      appBar: LoomGlassAppBar(
        backgroundColor: p.background,
        foregroundColor: p.textPrimary,
        leading: IconButton(
          tooltip: tr(context, 'Cancel', 'انصراف'),
          onPressed: saving ? null : () => Navigator.maybePop(context),
          icon: const Icon(LoomIcons.close),
        ),
        actions: [
          IconButton(
            tooltip: tr(context, 'Undo', 'واگرد'),
            onPressed: saving || undo.isEmpty
                ? null
                : () => restore(undo, redo),
            icon: const Icon(LoomIcons.undo_rounded),
          ),
          IconButton(
            tooltip: tr(context, 'Redo', 'ازنو'),
            onPressed: saving || redo.isEmpty
                ? null
                : () => restore(redo, undo),
            icon: Transform.flip(
              flipX: true,
              child: const Icon(LoomIcons.undo_rounded),
            ),
          ),
          IconButton(
            tooltip: tr(context, 'Reset', 'بازنشانی'),
            onPressed: saving || state == _original
                ? null
                : () {
                    remember();
                    setState(() => state = _original);
                  },
            icon: const Icon(LoomIcons.refresh),
          ),
          IconButton(
            tooltip: tr(context, 'Save', 'ذخیره'),
            onPressed: saving || image == null ? null : save,
            icon: saving
                ? const SizedBox.square(
                    dimension: 20,
                    child: CircularProgressIndicator(),
                  )
                : const Icon(LoomIcons.check_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: image == null
              ? Center(
                  child: failed
                      ? Text(
                          tr(
                            context,
                            'Use a still photo up to 24 MP',
                            'عکس ثابت تا ۲۴ مگاپیکسل انتخاب کن',
                          ),
                          style: TextStyle(color: p.textPrimary),
                        )
                      : const CircularProgressIndicator(),
                )
              : IgnorePointer(
                  ignoring: saving,
                  child: Column(
                    children: [
                      Expanded(child: stage()),
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          maxHeight: MediaQuery.sizeOf(context).height * .29,
                        ),
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (tool == 0)
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      for (final ratio in <String, double?>{
                                        tr(context, 'Free', 'آزاد'): null,
                                        '1:1': 1,
                                        '3:4': .75,
                                        '4:3': 4 / 3,
                                        '16:9': 16 / 9,
                                      }.entries)
                                        choice(
                                          ratio.key,
                                          state.ratio == ratio.value,
                                          () {
                                            remember();
                                            final a = ratio.value;
                                            if (a == null) {
                                              update(clearRatio: true);
                                              return;
                                            }
                                            final k = a / aspect;
                                            update(
                                              ratio: a,
                                              crop: Rect.fromCenter(
                                                center: const Offset(.5, .5),
                                                width: math.min(1, k),
                                                height: math.min(1, 1 / k),
                                              ),
                                            );
                                          },
                                        ),
                                    ],
                                  ),
                                ),
                              if (tool == 1) ...[
                                slider(
                                  tr(context, 'Brightness', 'روشنایی'),
                                  state.light,
                                  (v) => update(light: v),
                                ),
                                slider(
                                  tr(context, 'Contrast', 'کنتراست'),
                                  state.contrast,
                                  (v) => update(contrast: v),
                                ),
                                slider(
                                  tr(context, 'Saturation', 'اشباع'),
                                  state.saturation,
                                  (v) => update(saturation: v),
                                ),
                              ],
                              if (tool == 2)
                                SingleChildScrollView(
                                  scrollDirection: Axis.horizontal,
                                  child: Row(
                                    children: [
                                      for (final preset in [
                                        (
                                          tr(context, 'Natural', 'طبیعی'),
                                          0.0,
                                          0.0,
                                          0.0,
                                        ),
                                        (
                                          tr(context, 'Mono', 'سیاه و سفید'),
                                          0.0,
                                          .12,
                                          -1.0,
                                        ),
                                        (
                                          tr(context, 'Vivid', 'زنده'),
                                          .03,
                                          .12,
                                          .38,
                                        ),
                                        (
                                          tr(context, 'Soft', 'ملایم'),
                                          .13,
                                          -.14,
                                          -.12,
                                        ),
                                      ])
                                        choice(
                                          preset.$1,
                                          (
                                                state.light,
                                                state.contrast,
                                                state.saturation,
                                              ) ==
                                              (preset.$2, preset.$3, preset.$4),
                                          () {
                                            remember();
                                            update(
                                              light: preset.$2,
                                              contrast: preset.$3,
                                              saturation: preset.$4,
                                            );
                                          },
                                        ),
                                    ],
                                  ),
                                ),
                              if (tool == 3) ...[
                                slider(
                                  tr(context, 'Straighten', 'صاف کردن'),
                                  state.angle,
                                  (v) => update(angle: v),
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceEvenly,
                                  children: [
                                    IconButton(
                                      tooltip: tr(context, 'Rotate', 'چرخش'),
                                      icon: const Icon(
                                        LoomIcons.rotate_right_rounded,
                                      ),
                                      onPressed: () {
                                        remember();
                                        update(
                                          turns: (state.turns + 1) % 4,
                                          view: _unit,
                                          crop: _unit,
                                          clearRatio: true,
                                        );
                                      },
                                    ),
                                    IconButton(
                                      tooltip: tr(context, 'Flip', 'آینه'),
                                      icon: const Icon(LoomIcons.flip_rounded),
                                      onPressed: () {
                                        remember();
                                        update(mirror: !state.mirror);
                                      },
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      LoomGlassSurface(
                        radius: 28,
                        liveBackdrop: true,
                        padding: const EdgeInsets.all(4),
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: [
                              for (final entry in [
                                tr(context, 'Crop', 'برش'),
                                tr(context, 'Adjust', 'تنظیم'),
                                tr(context, 'Filters', 'فیلتر'),
                                tr(context, 'Rotate', 'چرخش'),
                              ].indexed)
                                choice(
                                  entry.$2,
                                  entry.$1 == tool,
                                  () => setState(() => tool = entry.$1),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
        ),
      ),
    );
  }
}

class _ImagePainter extends CustomPainter {
  const _ImagePainter(this.image, this.edit);
  final ui.Image image;
  final _Edit edit;
  @override
  void paint(Canvas canvas, Size size) {
    final v = edit.view;
    final w = size.width / v.width, h = size.height / v.height;
    final a = edit.angle * math.pi / 4;
    final scale = math.cos(a) + math.sin(a).abs() * math.max(w / h, h / w);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.translate((.5 - v.left) * w, (.5 - v.top) * h);
    canvas.rotate(a);
    canvas.scale(edit.mirror ? -scale : scale, scale);
    canvas.rotate(edit.turns * math.pi / 2);
    final dst = Rect.fromCenter(
      center: Offset.zero,
      width: edit.turns.isOdd ? h : w,
      height: edit.turns.isOdd ? w : h,
    );
    final c = 1 + edit.contrast,
        s = 1 + edit.saturation,
        b = edit.light * 96 + 128 * (1 - c);
    final r = .2126 * (1 - s), g = .7152 * (1 - s), blue = .0722 * (1 - s);
    final paint = Paint()
      ..filterQuality = FilterQuality.medium
      ..colorFilter = ColorFilter.matrix([
        c * (r + s),
        c * g,
        c * blue,
        0,
        b,
        c * r,
        c * (g + s),
        c * blue,
        0,
        b,
        c * r,
        c * g,
        c * (blue + s),
        0,
        b,
        0,
        0,
        0,
        1,
        0,
      ]);
    canvas.drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      dst,
      paint,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ImagePainter old) =>
      old.image != image || old.edit != edit;
}

class _CropMaskPainter extends CustomPainter {
  _CropMaskPainter({required this.rect, required this.color});

  final Rect rect;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final inner = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(4)));
    canvas.drawPath(
      Path.combine(PathOperation.difference, outer, inner),
      Paint()..color = color,
    );
    final stroke = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(4)),
      stroke,
    );
    final handles = Paint()
      ..color = Colors.white
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final point in [
      rect.topLeft,
      rect.topRight,
      rect.bottomLeft,
      rect.bottomRight,
    ]) {
      canvas.drawLine(
        point,
        point + Offset(point.dx == rect.left ? 12 : -12, 0),
        handles,
      );
      canvas.drawLine(
        point,
        point + Offset(0, point.dy == rect.top ? 12 : -12),
        handles,
      );
    }
    for (final point in [
      rect.topCenter,
      rect.bottomCenter,
      rect.centerLeft,
      rect.centerRight,
    ]) {
      canvas.drawCircle(point, 3, handles);
    }
    // Rule-of-thirds grid inside the crop rect.
    final grid = Paint()
      ..color = Colors.white.withValues(alpha: .28)
      ..strokeWidth = .7;
    for (var i = 1; i < 3; i++) {
      final x = rect.left + rect.width * i / 3;
      final y = rect.top + rect.height * i / 3;
      canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), grid);
      canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), grid);
    }
  }

  @override
  bool shouldRepaint(_CropMaskPainter old) => old.rect != rect;
}
