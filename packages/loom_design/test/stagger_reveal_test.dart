import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/loom_design.dart';

Widget _host(Widget child, {bool disableAnimations = false}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: Scaffold(body: child),
    ),
  );
}

Opacity _opacity(WidgetTester tester) {
  return tester.widget<Opacity>(
    find.descendant(
      of: find.byType(LoomStaggerReveal),
      matching: find.byType(Opacity),
    ),
  );
}

void main() {
  testWidgets('stagger reveal waits out its delay before rising', (
    tester,
  ) async {
    var ended = false;
    await tester.pumpWidget(
      _host(
        LoomStaggerReveal(
          delay: const Duration(milliseconds: 120),
          onEnd: () => ended = true,
          child: const Text('later'),
        ),
      ),
    );
    await tester.pump();
    expect(_opacity(tester).opacity, 0);
    expect(ended, isFalse);
    await tester.pump(const Duration(milliseconds: 60));
    expect(_opacity(tester).opacity, 0);
    expect(ended, isFalse);
    // The delay elapses mid-pump; settle so the rise actually plays out
    // (a ticker only starts counting on the frame after forward()).
    await tester.pumpAndSettle();
    expect(_opacity(tester).opacity, 1);
    expect(ended, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion lands on the final frame immediately', (
    tester,
  ) async {
    var ended = false;
    await tester.pumpWidget(
      _host(
        LoomStaggerReveal(
          onEnd: () => ended = true,
          child: const Text('still'),
        ),
        disableAnimations: true,
      ),
    );
    await tester.pump();
    expect(_opacity(tester).opacity, 1);
    expect(ended, isTrue);
    expect(tester.takeException(), isNull);
  });
}
