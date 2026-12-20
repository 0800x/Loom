import 'package:loom_calls/loom_calls.dart';
import 'package:loom_design/loom_design.dart';
import 'package:loom_models/loom_models.dart';
import 'package:loom_next/features/calls/presentation/active_call_screen.dart';
import 'package:loom_protocol/loom_protocol.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'widget_smoke_test.dart' show host;

class _UnusedApi implements LoomCallApi {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected network call');
}

class _UnusedSignaling implements LoomCallSignalingConnection {
  @override
  Future<void> dispose() async {}
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw StateError('Unexpected signaling');
}

class PreviewCallEngine extends LoomCallEngine {
  PreviewCallEngine(this.snapshot)
    : super(
        api: _UnusedApi(),
        signaling: _UnusedSignaling(),
        localIdentityId: 'self',
      );
  LoomCallSnapshot snapshot;
  @override
  LoomCallSnapshot get state => snapshot;
  void finish() {
    snapshot = snapshot.copyWith(
      lifecycle: LoomCallLifecycle.ended,
      endedAt: DateTime.now().toUtc(),
    );
    notifyListeners();
  }
}

void main() {
  for (final kind in [LoomCallKind.audio, LoomCallKind.video]) {
    testWidgets(
      'Persian $kind controls fit a narrow phone in light app theme',
      (tester) async {
        tester.view.physicalSize = const Size(320, 740);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final engine = PreviewCallEngine(
          LoomCallSnapshot(kind: kind, lifecycle: LoomCallLifecycle.connected),
        );
        addTearDown(engine.dispose);
        await tester.pumpWidget(
          host(
            LoomGlassScope(
              quality: LoomGlassQuality.disabled,
              child: MediaQuery(
                data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
                child: LoomActiveCallScreen(
                  engine: engine,
                  peerLabel: 'نام مخاطب برای آزمایش چیدمان',
                ),
              ),
            ),
            locale: const Locale('fa'),
          ),
        );
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
        expect(find.byTooltip('پایان تماس'), findsOneWidget);
        expect(find.byTooltip('قطع تصویر'), findsNothing);
        if (kind == LoomCallKind.audio) {
          expect(find.byIcon(LoomIcons.cameraswitch_rounded), findsNothing);
        }
        final buttonContext = tester.element(find.byTooltip('پایان تماس'));
        expect(Theme.of(buttonContext).brightness, Brightness.dark);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }

  testWidgets(
    'ending a video call after hiding controls requires no close action',
    (tester) async {
      final engine = PreviewCallEngine(
        const LoomCallSnapshot(
          kind: LoomCallKind.video,
          lifecycle: LoomCallLifecycle.connected,
        ),
      );
      addTearDown(engine.dispose);
      await tester.pumpWidget(
        host(
          Builder(
            builder: (context) => TextButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => LoomGlassScope(
                      quality: LoomGlassQuality.disabled,
                      child: LoomActiveCallScreen(
                        engine: engine,
                        peerLabel: 'Alice',
                      ),
                    ),
                  ),
                );
              },
              child: const Text('Start'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Start'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tapAt(const Offset(400, 350));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byTooltip('End call').hitTestable(), findsNothing);
      engine.finish();
      await tester.pumpAndSettle();
      await tester.pump(const Duration(milliseconds: 1200));
      await tester.pumpAndSettle();
      expect(find.byType(LoomActiveCallScreen), findsNothing);
      expect(find.text('Start'), findsOneWidget);
      expect(find.text('Close'), findsNothing);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );
}
