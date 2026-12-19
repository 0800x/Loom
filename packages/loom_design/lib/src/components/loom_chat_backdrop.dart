import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../loom_theme.dart';
import '../loom_tokens.dart';
import '../loom_accessibility.dart';

/// Original procedural thread patterns for chat wallpapers. Nothing is loaded
/// from bitmap assets; every stroke is drawn with [CustomPainter] so the
/// patterns stay crisp at any density and never ship a Telegram-like doodle.
enum LoomThreadPattern {
  /// Fine vertical threads with a gentle sway ("warp").
  warp,

  /// Interlaced diagonal threads ("weave") — the default in light themes.
  weave,

  /// Sparse small knots joined by thin curves.
  knots,
}

/// Ultra-low-contrast thread wallpaper. High contrast keeps the plain
/// background; the pattern never sits behind text at more than ~6% strength.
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
                      // Light: textMuted threads. Dark/OLED: primary threads,
                      // which read as faint green weave rather than grey noise.
                      color: dark
                          ? palette.primary.withAlphaFraction(.06)
                          : palette.textMuted.withAlphaFraction(.06),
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
      ..strokeWidth = 1
      ..isAntiAlias = true;
    switch (pattern) {
      case LoomThreadPattern.warp:
        const step = 18.0;
        for (var x = 0.0; x <= size.width + step; x += step) {
          final path = Path()..moveTo(x, 0);
          for (var y = 0.0; y <= size.height; y += 24) {
            path.quadraticBezierTo(
              x + 3 * math.sin(y / 60),
              y + 12,
              x,
              y + 24,
            );
          }
          canvas.drawPath(path, stroke);
        }
      case LoomThreadPattern.weave:
        const step = 22.0;
        // Two diagonal thread families crossing at low contrast.
        for (final dir in const [1.0, -1.0]) {
          for (var k = -size.height; k <= size.width; k += step) {
            final path = Path()
              ..moveTo(k, 0)
              ..lineTo(k + dir * size.height, size.height);
            canvas.drawPath(path, stroke);
          }
        }
      case LoomThreadPattern.knots:
        const cell = 64.0;
        final knot = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..isAntiAlias = true;
        var row = 0;
        for (var y = cell / 2; y < size.height + cell; y += cell) {
          final offset = row.isEven ? 0.0 : cell / 2;
          for (var x = cell / 2 + offset; x < size.width + cell; x += cell) {
            canvas.drawCircle(Offset(x, y), 3, knot);
            final curve = Path()
              ..moveTo(x + 3, y)
              ..quadraticBezierTo(x + cell / 2, y - 10, x + cell - 3, y + 2);
            canvas.drawPath(curve, knot);
          }
          row++;
        }
    }
  }

  @override
  bool shouldRepaint(covariant _LoomThreadPainter old) =>
      old.pattern != pattern || old.color != color;
}
