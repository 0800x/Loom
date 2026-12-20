import 'dart:async';

import 'package:flutter/material.dart';

import 'loom_accessibility.dart';
import 'loom_icons.dart';
import 'loom_theme.dart';
import 'loom_tokens.dart';

/// Adds tactile feedback without replacing a button's gestures or semantics.
class LoomPressable extends StatefulWidget {
  const LoomPressable({
    required this.child,
    this.enabled = true,
    this.emphasis = false,
    super.key,
  });
  final Widget child;
  final bool enabled;

  /// When true, flips on a one-shot scale pulse for highlight feedback.
  final bool emphasis;

  @override
  State<LoomPressable> createState() => _LoomPressableState();
}

class _LoomPressableState extends State<LoomPressable>
    with SingleTickerProviderStateMixin {
  bool _pressed = false;

  late final AnimationController _emphasis = AnimationController(
    vsync: this,
    duration: LoomMotion.slow,
    value: 1,
  );

  @override
  void didUpdateWidget(covariant LoomPressable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.emphasis && !oldWidget.emphasis) {
      _emphasis.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _emphasis.dispose();
    super.dispose();
  }

  void _press(bool value) {
    if (_pressed != value) {
      setState(() => _pressed = value);
    }
  }

  @override
  Widget build(BuildContext context) {
    final reduce = LoomAccessibility.fromContext(context).reduceMotion;
    return Listener(
      onPointerDown: widget.enabled ? (_) => _press(true) : null,
      onPointerUp: (_) => _press(false),
      onPointerCancel: (_) => _press(false),
      child: AnimatedBuilder(
        animation: _emphasis,
        builder: (context, child) {
          final pulse = reduce
              ? 1.0
              : 1 + .03 * (1 - LoomMotion.standard.transform(_emphasis.value));
          return Transform.scale(scale: pulse, child: child);
        },
        child: AnimatedScale(
          scale: widget.enabled && _pressed && !reduce ? .97 : 1,
          duration: reduce ? Duration.zero : LoomMotion.instant,
          curve: LoomMotion.standard,
          child: widget.child,
        ),
      ),
    );
  }
}

/// A one-time entry transition. Rebuilding an existing keyed item does not
/// replay it. Keep long lists unanimated; use this for newly inserted content.
class LoomReveal extends StatelessWidget {
  const LoomReveal({
    required this.child,
    this.animate = true,
    this.offset = 12,
    this.order = 0,
    this.onEnd,
    super.key,
  });
  final Widget child;
  final bool animate;
  final double offset;
  final int order;
  final VoidCallback? onEnd;

  @override
  Widget build(BuildContext context) {
    final moving =
        animate && !LoomAccessibility.fromContext(context).reduceMotion;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: moving ? 0 : 1, end: 1),
      duration: moving
          ? Duration(milliseconds: 280 + order.clamp(0, 4).toInt() * 35)
          : Duration.zero,
      onEnd: onEnd,
      curve: LoomMotion.emphasized,
      child: child,
      builder: (context, progress, child) => Opacity(
        opacity: progress,
        child: Transform.translate(
          offset: Offset(0, offset * (1 - progress)),
          child: child,
        ),
      ),
    );
  }
}

/// A one-time entry transition with a stagger delay: opening choreography
/// brings list items up in sequence instead of all at once. The delay timer
/// is cancelled on dispose so recycling items never leave a pending timer.
class LoomStaggerReveal extends StatefulWidget {
  const LoomStaggerReveal({
    required this.child,
    this.animate = true,
    this.delay = Duration.zero,
    this.duration = LoomMotion.base,
    this.offset = 12,
    this.onEnd,
    super.key,
  });

  final Widget child;
  final bool animate;

  /// How long to wait before the rise starts.
  final Duration delay;
  final Duration duration;
  final double offset;
  final VoidCallback? onEnd;

  @override
  State<LoomStaggerReveal> createState() => _LoomStaggerRevealState();
}

class _LoomStaggerRevealState extends State<LoomStaggerReveal>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  Timer? _pendingDelay;
  var _started = false;

  bool get _moving =>
      widget.animate && !LoomAccessibility.fromContext(context).reduceMotion;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (!_moving) {
      // Reduced motion lands on the final frame without a transition.
      _controller.value = 1;
      widget.onEnd?.call();
      return;
    }
    if (widget.delay == Duration.zero) {
      _run();
      return;
    }
    _pendingDelay = Timer(widget.delay, () {
      _pendingDelay = null;
      if (mounted) _run();
    });
  }

  void _run() {
    _controller.forward().whenComplete(() {
      if (mounted) widget.onEnd?.call();
    });
  }

  @override
  void dispose() {
    _pendingDelay?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = LoomMotion.emphasized.transform(_controller.value);
          return Opacity(
            opacity: t,
            child: Transform.translate(
              offset: Offset(0, widget.offset * (1 - t)),
              child: child,
            ),
          );
        },
        child: widget.child,
      );
}

/// New outgoing bubbles rise from the composer edge and settle into place.
/// The stable message key prevents sync acknowledgements replaying the motion.
class LoomSendReveal extends StatelessWidget {
  const LoomSendReveal({
    required this.child,
    this.animate = true,
    this.outgoing = true,
    this.onEnd,
    super.key,
  });
  final Widget child;
  final bool animate;
  final bool outgoing;
  final VoidCallback? onEnd;
  @override
  Widget build(BuildContext context) {
    final moving =
        animate && !LoomAccessibility.fromContext(context).reduceMotion;
    return TweenAnimationBuilder<double>(
      key: ValueKey(moving),
      tween: Tween(begin: moving ? 0 : 1, end: 1),
      duration: moving ? LoomMotion.base : Duration.zero,
      curve: LoomMotion.standard,
      onEnd: onEnd,
      child: child,
      builder: (context, progress, child) => ClipRect(
        child: Align(
          alignment: Alignment.bottomCenter,
          heightFactor: moving ? progress : 1,
          child: Opacity(
            opacity: ((outgoing ? .25 : 0) + progress * (outgoing ? .75 : 1))
                .clamp(0.0, 1.0),
            child: Transform.translate(
              offset: Offset(
                (Directionality.of(context) == TextDirection.rtl ? -1 : 1) *
                    (outgoing ? 6 : 0) *
                    (1 - progress),
                (outgoing ? 18 : 6) * (1 - progress),
              ),
              child: Transform.scale(
                scale: outgoing ? .94 + .06 * progress : 1,
                alignment: AlignmentDirectional.bottomEnd.resolve(
                  Directionality.of(context),
                ),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A decorative connection pulse, never a simulated microphone level.
class LoomConnectionPulse extends StatefulWidget {
  const LoomConnectionPulse({
    required this.child,
    required this.active,
    this.size = 144,
    this.color,
    super.key,
  });
  final Widget child;
  final bool active;
  final double size;
  final Color? color;

  @override
  State<LoomConnectionPulse> createState() => _LoomConnectionPulseState();
}

class _LoomConnectionPulseState extends State<LoomConnectionPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration:
        const Duration(milliseconds: 1800), // repeating: keep literal period
  );

  void _sync() {
    final animate = widget.active &&
        TickerMode.valuesOf(context).enabled &&
        !LoomAccessibility.fromContext(context).reduceMotion;
    if (animate && !_pulse.isAnimating) {
      _pulse.repeat();
    }
    if (!animate) {
      _pulse.stop();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant LoomConnectionPulse oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.loom.primary;
    final moving =
        widget.active && !LoomAccessibility.fromContext(context).reduceMotion;
    return RepaintBoundary(
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _pulse,
          child: Center(child: widget.child),
          builder: (context, child) => Stack(
            alignment: Alignment.center,
            children: [
              for (var i = 0; i < (moving ? 2 : 1); i++)
                ExcludeSemantics(
                  child: Transform.scale(
                    scale: moving
                        ? .74 + .26 * ((_pulse.value + i * .5) % 1)
                        : .85,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: color.withAlphaFraction(
                            moving
                                ? .35 * (1 - ((_pulse.value + i * .5) % 1))
                                : .25,
                          ),
                          width: 1.5,
                        ),
                      ),
                      child: const SizedBox.expand(),
                    ),
                  ),
                ),
              child!,
            ],
          ),
        ),
      ),
    );
  }
}

/// Preserve native swipe-back on iOS; other platforms share a quiet page entry.
class LoomPageTransitionsBuilder extends PageTransitionsBuilder {
  const LoomPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (LoomAccessibility.fromContext(context).reduceMotion) {
      return child;
    }
    if (Theme.of(context).platform == TargetPlatform.iOS) {
      // Use this SDK's native builder: its concrete class moved out of the
      // material library in newer Flutter versions. Do not use the ambient
      // theme here, which points back to this builder.
      final nativeBuilder =
          const PageTransitionsTheme().builders[TargetPlatform.iOS]!;
      return nativeBuilder.buildTransitions<T>(
        route,
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
    final direction =
        Directionality.of(context) == TextDirection.rtl ? -1.0 : 1.0;
    final curve = animation.drive(CurveTween(curve: LoomMotion.emphasized));
    final leaving =
        secondaryAnimation.drive(CurveTween(curve: LoomMotion.emphasized));
    return SlideTransition(
      position:
          Tween<Offset>(begin: Offset.zero, end: Offset(-.075 * direction, 0))
              .animate(leaving),
      child: FadeTransition(
          opacity: curve,
          child: SlideTransition(
              position: Tween<Offset>(
                      begin: Offset(.14 * direction, 0), end: Offset.zero)
                  .animate(curve),
              child: child)),
    );
  }
}

/// Amicons glyphs do not mirror automatically. Use this for directional chrome.
class LoomDirectionalIcon extends StatelessWidget {
  const LoomDirectionalIcon(this.icon, {this.size, this.color, super.key});
  final IconData icon;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) => Transform.flip(
        flipX: Directionality.of(context) == TextDirection.rtl,
        child: Icon(icon, size: size, color: color),
      );
}

class LoomBusyIndicator extends StatelessWidget {
  const LoomBusyIndicator({this.color, this.size = 20, super.key});
  final Color? color;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: size,
        child: LoomAccessibility.fromContext(context).reduceMotion
            ? Icon(LoomIcons.schedule_rounded, size: size, color: color)
            : CircularProgressIndicator(strokeWidth: 2, color: color),
      );
}

/// Small, shared transition for composer and preview action icons.
/// Keys identify the action; gestures and accessibility stay with the button.
class LoomComposerMorph extends StatelessWidget {
  const LoomComposerMorph({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final reduced = LoomAccessibility.fromContext(context).reduceMotion;
    return AnimatedSize(
      duration: reduced ? Duration.zero : LoomMotion.base,
      curve: LoomMotion.emphasized,
      alignment: Alignment.bottomCenter,
      child: AnimatedSwitcher(
        duration: reduced ? Duration.zero : LoomMotion.base,
        reverseDuration: reduced ? Duration.zero : LoomMotion.fast,
        switchInCurve: LoomMotion.standard,
        switchOutCurve: LoomMotion.exit,
        transitionBuilder: (child, animation) => reduced
            ? child
            : FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0, .12),
                    end: Offset.zero,
                  ).animate(animation),
                  child: ScaleTransition(
                    scale: Tween<double>(begin: .86, end: 1).animate(animation),
                    child: child,
                  ),
                ),
              ),
        child: child,
      ),
    );
  }
}
