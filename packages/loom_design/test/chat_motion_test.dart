import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/loom_design.dart';

Widget _themed(Widget child, {bool reduceMotion = false}) => MediaQuery(
      data: MediaQueryData(disableAnimations: reduceMotion),
      child: MaterialApp(
        theme: LoomTheme.light(),
        home: Scaffold(body: Center(child: child)),
      ),
    );

void main() {
  group('rubber band', () {
    test('zero and negative distances display nothing', () {
      expect(loomRubberBand(0), 0);
      expect(loomRubberBand(-40), 0);
    });

    test('small travel is close to 1:1 and never exceeds the limit', () {
      expect(loomRubberBand(10), closeTo(10, 0.8));
      expect(loomRubberBand(80), closeTo(50.57, 0.1));
      expect(loomRubberBand(10000), lessThanOrEqualTo(kLoomSwipeLimit));
      expect(loomRubberBand(10000), closeTo(kLoomSwipeLimit, 0.01));
      expect(kLoomSwipeLimit, 80);
    });

    test('is monotonic and matches the threshold math', () {
      var previous = -1.0;
      for (var d = 0.0; d <= 400; d += 4) {
        final shown = loomRubberBand(d);
        expect(shown, greaterThanOrEqualTo(previous));
        previous = shown;
      }
      // The reply arms at 64dp of raw travel and displays about 44dp.
      expect(kLoomSwipeThreshold, 64);
      expect(loomRubberBand(kLoomSwipeThreshold), closeTo(44.05, 0.1));
    });
  });

  group('motion tokens', () {
    Future<Duration> durationUnder(
      WidgetTester tester, {
      required bool reduce,
      Duration duration = LoomMotion.base,
      bool crossFade = false,
    }) async {
      late Duration result;
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: reduce),
          child: Builder(
            builder: (context) {
              result = LoomMotion.durationOf(
                context,
                duration,
                crossFade: crossFade,
              );
              return const SizedBox();
            },
          ),
        ),
      );
      return result;
    }

    testWidgets('normal motion keeps the requested duration', (tester) async {
      expect(await durationUnder(tester, reduce: false), LoomMotion.base);
    });

    testWidgets('reduce-motion collapses durations to zero', (tester) async {
      expect(await durationUnder(tester, reduce: true), Duration.zero);
    });

    testWidgets('reduce-motion cross-fade is capped at 100ms', (tester) async {
      expect(
        await durationUnder(
          tester,
          reduce: true,
          duration: LoomMotion.emphasizedDuration,
          crossFade: true,
        ),
        LoomMotion.reducedFade,
      );
      expect(
        await durationUnder(
          tester,
          reduce: true,
          duration: LoomMotion.instant,
          crossFade: true,
        ),
        LoomMotion.instant,
      );
    });

    test('the token scale matches the chat motion spec', () {
      expect(LoomMotion.instant, const Duration(milliseconds: 90));
      expect(LoomMotion.fast, const Duration(milliseconds: 140));
      expect(LoomMotion.base, const Duration(milliseconds: 220));
      expect(
        LoomMotion.emphasizedDuration,
        const Duration(milliseconds: 340),
      );
      expect(LoomMotion.slow, const Duration(milliseconds: 520));
      expect(LoomMotion.spring.mass, 1);
      expect(LoomMotion.spring.stiffness, 420);
      expect(LoomMotion.spring.damping, 26);
    });
  });

  group('swipe to reply', () {
    testWidgets('a drag past the threshold replies, a short one does not', (
      tester,
    ) async {
      var replies = 0;
      await tester.pumpWidget(
        _themed(
          LoomSwipeToReply(
            onReply: () => replies++,
            child: const SizedBox(width: 200, height: 60),
          ),
        ),
      );
      await tester.drag(find.byType(LoomSwipeToReply), const Offset(40, 0));
      await tester.pumpAndSettle();
      expect(replies, 0);
      await tester.drag(find.byType(LoomSwipeToReply), const Offset(160, 0));
      await tester.pumpAndSettle();
      expect(replies, 1);
    });

    testWidgets('reduce-motion still replies and settles without animation', (
      tester,
    ) async {
      var replies = 0;
      await tester.pumpWidget(
        _themed(
          LoomSwipeToReply(
            onReply: () => replies++,
            child: const SizedBox(width: 200, height: 60),
          ),
          reduceMotion: true,
        ),
      );
      await tester.drag(find.byType(LoomSwipeToReply), const Offset(160, 0));
      await tester.pump();
      expect(replies, 1);
    });
  });

  group('route thread', () {
    testWidgets('shows known hops and a retry on a failed hop', (tester) async {
      var retried = 0;
      await tester.pumpWidget(
        _themed(
          LoomRouteThread(
            steps: [
              LoomRouteStep.route(
                LoomRouteKind.nearby,
                label: 'Nearby',
                time: '12:01',
              ),
              LoomRouteStep(
                label: 'Not delivered',
                icon: LoomIcons.error_outline_rounded,
                failed: true,
                onRetry: () => retried++,
                retryLabel: 'Retry',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nearby'), findsOneWidget);
      expect(find.text('12:01'), findsOneWidget);
      expect(find.text('Not delivered'), findsOneWidget);
      await tester.tap(find.text('Retry'));
      expect(retried, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an empty thread renders nothing', (tester) async {
      await tester.pumpWidget(_themed(const LoomRouteThread(steps: [])));
      expect(find.byType(IntrinsicHeight), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a retry is not offered when the hop has no callback', (
      tester,
    ) async {
      await tester.pumpWidget(
        _themed(
          const LoomRouteThread(
            steps: [
              LoomRouteStep(
                label: 'Failed',
                icon: LoomIcons.error_outline_rounded,
                failed: true,
                retryLabel: 'Retry',
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Retry'), findsNothing);
    });
  });
}
