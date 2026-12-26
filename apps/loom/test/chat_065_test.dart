import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/loom_design.dart';
import 'package:loom_next/features/home/presentation/messenger_shell.dart';
import 'package:loom_next/features/messaging/application/map_tile_preferences.dart';
import 'widget_smoke_test.dart' show host, usePhoneViewport;

void main() {
  test('Snapp viewer uses zoom, latitude and longitude in the fragment', () {
    final uri = LoomMapTilePreferences.snappViewer(
      35.65326,
      51.35471,
      zoom: 12.08,
    );
    expect(
      uri.toString(),
      'https://tile.snappmaps.ir/#12.08/35.65326/51.35471',
    );
  });
  testWidgets('Header search preserves the composer and closes in place', (
    tester,
  ) async {
    usePhoneViewport(tester);
    await tester.pumpWidget(
      host(
        const LoomGlassScope(
          quality: LoomGlassQuality.disabled,
          child: MessengerShell(preview: true),
        ),
      ),
    );
    await tester.tap(find.text('Maya Brooks').first);
    await tester.pumpAndSettle();
    final box = find.byType(LoomGlassComposer);
    final input = find.descendant(of: box, matching: find.byType(TextField));
    final height = tester.getSize(box).height;
    const draft = 'first\nsecond\nthird\nfourth';
    await tester.enterText(input, draft);
    await tester.pumpAndSettle();
    expect(tester.getSize(box).height, greaterThan(height));
    final bounds = tester.getRect(box);
    final send = tester.getRect(find.byKey(const ValueKey('composer-action')));
    expect(bounds.contains(send.center), isTrue);
    expect(send.bottom, lessThanOrEqualTo(bounds.bottom));
    expect(find.byTooltip('Audio call'), findsOneWidget);
    await tester.tap(find.byTooltip('Emoji and GIFs'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('❤️').last);
    await tester.pump();
    expect(tester.widget<TextField>(input).controller!.text, contains('❤️'));
    await tester.tap(find.byTooltip('Backspace'));
    await tester.pump();
    expect(tester.widget<TextField>(input).controller!.text, draft);
    await tester.tap(find.text('GIFs'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Import GIF'), findsOneWidget);
    await tester.tap(find.byTooltip('Keyboard'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Conversation menu'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Search messages'));
    await tester.pumpAndSettle();
    final search = find.byKey(const ValueKey('message-search-preview'));
    expect(tester.getCenter(search).dy, lessThan(120));
    await tester.enterText(search, 'house');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close').first);
    await tester.pumpAndSettle();
    expect(search, findsNothing);
    expect(tester.widget<TextField>(input).controller!.text, draft);
  });
}
