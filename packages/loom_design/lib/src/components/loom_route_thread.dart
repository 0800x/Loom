import 'package:flutter/material.dart';

import '../loom_accessibility.dart';
import '../loom_theme.dart';
import '../loom_tokens.dart';
import 'loom_messaging.dart' show loomRouteIcon;

/// One known hop of a message's route. Callers build these ONLY from real
/// delivery and transport fields; unknown hops are simply not added.
@immutable
class LoomRouteStep {
  const LoomRouteStep({
    required this.label,
    required this.icon,
    this.route,
    this.time,
    this.failed = false,
    this.onRetry,
    this.retryLabel,
  });

  /// Human label, already localized by the caller.
  final String label;
  final IconData icon;

  /// Route kind used for the node color; null renders the neutral color.
  final LoomRouteKind? route;

  /// Already formatted time, when known.
  final String? time;

  /// Failed hop: critical node, and a retry action when [onRetry] is set.
  final bool failed;
  final VoidCallback? onRetry;
  final String? retryLabel;

  /// Convenience for the common case: a hop identified by its route kind.
  factory LoomRouteStep.route(
    LoomRouteKind kind, {
    required String label,
    String? time,
  }) =>
      LoomRouteStep(
        label: label,
        icon: loomRouteIcon(kind),
        route: kind,
        time: time,
      );
}

/// Vertical route timeline. Nodes are 12dp, joined by a 2dp line that draws
/// itself top to bottom over [LoomMotion.emphasizedDuration] when first shown
/// (static under reduce-motion). The label carries the meaning; color is
/// secondary to the icon and text.
class LoomRouteThread extends StatefulWidget {
  const LoomRouteThread({required this.steps, this.semanticsLabel, super.key});

  final List<LoomRouteStep> steps;

  /// Full description for screen readers, e.g. "Route: Home Node, then ...".
  final String? semanticsLabel;

  @override
  State<LoomRouteThread> createState() => _LoomRouteThreadState();
}

class _LoomRouteThreadState extends State<LoomRouteThread>
    with SingleTickerProviderStateMixin {
  late final AnimationController _draw = AnimationController(
    vsync: this,
    duration: LoomMotion.emphasizedDuration,
  );
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (LoomAccessibility.fromContext(context).reduceMotion) {
      _draw.value = 1;
    } else {
      _draw.forward();
    }
  }

  @override
  void dispose() {
    _draw.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final theme = Theme.of(context);
    final steps = widget.steps;
    if (steps.isEmpty) return const SizedBox.shrink();
    final semantics = widget.semanticsLabel ??
        steps
            .map((s) => s.time == null ? s.label : '${s.label}, ${s.time}')
            .join('. ');
    return Semantics(
      container: true,
      label: semantics,
      child: AnimatedBuilder(
        animation: _draw,
        builder: (context, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < steps.length; i++)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 12,
                      child: CustomPaint(
                        painter: _ThreadNodePainter(
                          color: _colorOf(p, steps[i]),
                          failed: steps[i].failed,
                          // Segment i draws during its share of the timeline.
                          segment: _segmentProgress(i, steps.length),
                          drawsBelow: i < steps.length - 1,
                          surface: p.surface,
                          line: p.borderStrong,
                        ),
                      ),
                    ),
                    const SizedBox(width: LoomSpacing.sm),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: LoomSpacing.md),
                        child: Row(
                          children: [
                            Icon(
                              steps[i].icon,
                              size: LoomIconSize.compact,
                              color: _colorOf(p, steps[i]),
                            ),
                            const SizedBox(width: LoomSpacing.xs),
                            Expanded(
                              child: Text(
                                steps[i].label,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: steps[i].failed
                                      ? p.critical
                                      : p.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (steps[i].time != null)
                              Text(
                                steps[i].time!,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: p.textMuted,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            if (steps[i].failed &&
                                steps[i].onRetry != null &&
                                steps[i].retryLabel != null)
                              TextButton(
                                onPressed: steps[i].onRetry,
                                style: TextButton.styleFrom(
                                  minimumSize: const Size(48, 48),
                                  foregroundColor: p.critical,
                                ),
                                child: Text(steps[i].retryLabel!),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  double _segmentProgress(int index, int count) {
    final share = 1 / count;
    final start = index * share;
    return ((_draw.value - start) / share).clamp(0.0, 1.0);
  }

  Color _colorOf(LoomPalette p, LoomRouteStep step) {
    if (step.failed) return p.critical;
    final kind = step.route;
    return kind == null ? p.textMuted : p.routeColor(kind);
  }
}

class _ThreadNodePainter extends CustomPainter {
  _ThreadNodePainter({
    required this.color,
    required this.failed,
    required this.segment,
    required this.drawsBelow,
    required this.surface,
    required this.line,
  });

  final Color color;
  final bool failed;
  final double segment;
  final bool drawsBelow;
  final Color surface;
  final Color line;

  @override
  void paint(Canvas canvas, Size size) {
    const nodeRadius = 6.0;
    final center = Offset(size.width / 2, nodeRadius);
    if (drawsBelow && segment > 0) {
      final paint = Paint()
        ..color = line
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      final top = center.dy + nodeRadius;
      final end = top + (size.height - top) * segment;
      canvas.drawLine(Offset(center.dx, top), Offset(center.dx, end), paint);
    }
    // Fill plus ring: the node shape, not only its color, marks a failure.
    canvas.drawCircle(center, nodeRadius, Paint()..color = color);
    if (failed) {
      canvas.drawCircle(center, nodeRadius - 3, Paint()..color = surface);
    }
  }

  @override
  bool shouldRepaint(covariant _ThreadNodePainter old) =>
      old.color != color ||
      old.failed != failed ||
      old.segment != segment ||
      old.drawsBelow != drawsBelow ||
      old.surface != surface ||
      old.line != line;
}
