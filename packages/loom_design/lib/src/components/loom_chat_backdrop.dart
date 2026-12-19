import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../loom_theme.dart';
import '../loom_tokens.dart';
import '../loom_accessibility.dart';

/// Stable preference IDs for waves, illustrated chat motifs and constellations.
enum LoomThreadPattern { warp, weave, knots }

class LoomChatBackdrop extends StatelessWidget {
  const LoomChatBackdrop({
    required this.child,
    this.pattern = LoomThreadPattern.weave,
    super.key,
  });

  final Widget child;
  final LoomThreadPattern pattern;

  @override
  Widget build(BuildContext context) {
    final palette = context.loom;
    final highContrast = LoomAccessibility.fromContext(context).highContrast;
    final dark = palette.background.computeLuminance() < .2;
    return ColoredBox(
      color: palette.background,
      child: Stack(
        children: [
          if (!highContrast)
            Positioned.fill(
              child: IgnorePointer(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _LoomThreadPainter(
                      pattern: pattern,
                      color: dark
                          ? palette.primary.withAlphaFraction(.14)
                          : palette.textMuted.withAlphaFraction(.16),
                    ),
                  ),
                ),
              ),
            ),
          child,
        ],
      ),
    );
  }
}

class _LoomThreadPainter extends CustomPainter {
  _LoomThreadPainter({required this.pattern, required this.color});

  final LoomThreadPattern pattern;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = 1.45
      ..isAntiAlias = true;
    switch (pattern) {
      case LoomThreadPattern.warp:
        {
          const step = 24.0;
          for (var x = 0.0; x <= size.width + step; x += step) {
            final path = Path()..moveTo(x + 18 * math.sin(x * .45 / 42), 0);
            for (var y = 0.0; y <= size.height; y += 24) {
              path.quadraticBezierTo(
                x + 18 * math.sin((y + x * .45) / 42),
                y + 12,
                x + 18 * math.sin((y + 24 + x * .45) / 42),
                y + 24,
              );
            }
            canvas.drawPath(path, stroke);
          }
        }
      case LoomThreadPattern.weave:
        {
          final shapes = <Path>[
            Path()
              ..moveTo(-13, -3)
              ..lineTo(13, -11)
              ..lineTo(6, 12)
              ..lineTo(-2, 5)
              ..lineTo(6, -5)
              ..lineTo(-5, 3)
              ..close(),
            Path()
              ..moveTo(0, 11)
              ..cubicTo(-24, -4, -7, -17, 0, -7)
              ..cubicTo(7, -17, 24, -4, 0, 11)
              ..close(),
            Path()
              ..addRRect(RRect.fromRectAndRadius(
                  const Rect.fromLTRB(-12, -8, 12, 9),
                  const Radius.circular(4)))
              ..addOval(Rect.fromCircle(center: Offset.zero, radius: 5))
              ..moveTo(-7, -8)
              ..lineTo(-5, -11)
              ..lineTo(4, -11)
              ..lineTo(6, -8),
            Path()
              ..addOval(const Rect.fromCircle(center: Offset.zero, radius: 9))
              ..addOval(const Rect.fromLTRB(-16, -4, 16, 4)),
            Path()
              ..moveTo(-6, 8)
              ..lineTo(-6, -8)
              ..lineTo(9, -11)
              ..lineTo(9, 5)
              ..addOval(const Rect.fromLTRB(-13, 5, -6, 11))
              ..addOval(const Rect.fromLTRB(2, 2, 9, 8)),
            Path()
              ..moveTo(-10, -4)
              ..lineTo(7, -4)
              ..quadraticBezierTo(7, 11, 0, 11)
              ..lineTo(-4, 11)
              ..quadraticBezierTo(-10, 11, -10, -4)
              ..moveTo(7, -2)
              ..cubicTo(15, -4, 14, 6, 6, 6)
              ..moveTo(-4, -7)
              ..quadraticBezierTo(-7, -10, -4, -13)
              ..moveTo(2, -7)
              ..lineTo(2, -11),
            Path()
              ..moveTo(-5, 8)
              ..cubicTo(-24, 1, -7, -18, 8, -8)
              ..quadraticBezierTo(20, 3, 4, 8)
              ..lineTo(-5, 13)
              ..close()
              ..moveTo(-5, -1)
              ..lineTo(5, -1),
            Path()
              ..moveTo(0, -13)
              ..quadraticBezierTo(2, -2, 12, 0)
              ..quadraticBezierTo(2, 2, 0, 13)
              ..quadraticBezierTo(-2, 2, -12, 0)
              ..quadraticBezierTo(-2, -2, 0, -13),
          ];
          final random = math.Random(64);
          for (var row = 0; row * 53 < size.height + 40; row++) {
            for (var col = 0; col * 59 < size.width + 30; col++) {
              canvas.save();
              canvas.translate(col * 59.0 + (row.isEven ? 14 : 43),
                  row * 53.0 + 15 + random.nextDouble() * 9);
              canvas.rotate(random.nextDouble() * 1.1 - .55);
              canvas.drawPath(
                  shapes[(col * 3 + row * 5 + row ~/ 3) % shapes.length],
                  stroke);
              canvas.drawCircle(const Offset(20, 16), 1.6, stroke);
              canvas.restore();
            }
          }
        }
      case LoomThreadPattern.knots:
        {
          for (var y = 8.0; y < size.height + 90; y += 90) {
            for (var x = 5.0; x < size.width + 110; x += 110) {
              final a = Offset(x, y + 20 * math.cos(x + y)),
                  b = Offset(x + 37, y + 28),
                  c = Offset(x + 78, y + 7);
              canvas.drawLine(a, b, stroke);
              canvas.drawLine(b, c, stroke);
              for (final star in [a, b, c]) {
                canvas.drawCircle(star, 3, stroke);
              }
              canvas.drawLine(
                  b + const Offset(24, 25), b + const Offset(24, 37), stroke);
              canvas.drawLine(
                  b + const Offset(18, 31), b + const Offset(30, 31), stroke);
            }
          }
        }
    }
  }

  @override
  bool shouldRepaint(covariant _LoomThreadPainter old) =>
      old.pattern != pattern || old.color != color;
}
