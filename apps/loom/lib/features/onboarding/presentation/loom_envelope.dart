import 'package:flutter/material.dart';
import 'package:loom_design/loom_design.dart';

/// The launcher paths are traced once, without an idle ticker.
class LoomEnvelope extends StatelessWidget {
  const LoomEnvelope({required this.size, this.bare = false, super.key});
  final double size;
  final bool bare;

  @override
  Widget build(BuildContext context) {
    final still =
        MediaQuery.disableAnimationsOf(context) ||
        LoomAccessibility.fromContext(context).reduceMotion;
    if (still && bare) {
      return CustomPaint(
        key: const ValueKey('loom-still-mark'),
        size: Size.square(size),
        painter: const _EnvelopePainter(1, true),
      );
    }
    if (still) return LoomBrandMark(size: size, glow: false);
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 860),
          builder: (context, progress, _) => CustomPaint(
            size: Size.square(size),
            painter: _EnvelopePainter(progress, bare),
          ),
        ),
      ),
    );
  }
}

class _EnvelopePainter extends CustomPainter {
  const _EnvelopePainter(this.t, this.bare);
  final bool bare;
  final double t;

  static final _body =
      (Path()
            ..moveTo(22, 40)
            ..lineTo(22, 61)
            ..cubicTo(22, 67, 26, 69, 31, 69)
            ..lineTo(69, 69)
            ..cubicTo(74, 69, 78, 67, 78, 61)
            ..lineTo(78, 40))
          .computeMetrics()
          .first;
  static final _thread =
      (Path()
            ..moveTo(53.8, 45.8)
            ..cubicTo(61, 50.2, 65, 51, 70, 49)
            ..cubicTo(75, 47, 78, 43, 78, 40)
            ..cubicTo(78, 35, 73, 31, 66, 31)
            ..cubicTo(55, 31, 45, 51, 34, 51)
            ..cubicTo(27, 51, 22, 44, 22, 40)
            ..cubicTo(22, 35, 27, 31, 34, 31)
            ..cubicTo(38, 31, 41, 32.5, 46.2, 35.8))
          .computeMetrics()
          .first;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100);
    if (bare) {
      canvas.translate(-15, -15);
      canvas.scale(1.3);
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(0, 0, 100, 100),
          const Radius.circular(28),
        ),
        Paint()..color = const Color(0xff00b4cb),
      );
    }
    final ink = Paint()
      ..color = bare ? const Color(0xff00a8bf) : Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeJoin = StrokeJoin.round;
    final span = const Interval(
      0,
      .52,
      curve: Curves.easeOutCubic,
    ).transform(t);
    final knot = const Interval(
      .18,
      1,
      curve: Curves.easeInOutCubic,
    ).transform(t);
    canvas.drawPath(
      _body.extractPath(
        _body.length * (1 - span) / 2,
        _body.length * (1 + span) / 2,
      ),
      ink,
    );
    canvas.drawPath(_thread.extractPath(0, _thread.length * knot), ink);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_EnvelopePainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.bare != bare;
}
