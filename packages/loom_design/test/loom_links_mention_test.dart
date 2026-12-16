import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/loom_design.dart';

void main() {
  test('a bare mention becomes a loom-mention URI', () {
    final links = loomDetectLinks('hey @ali, see this');
    expect(links, hasLength(1));
    final link = links.single;
    expect(link.start, 4);
    expect(link.end, 8);
    expect(link.uri.scheme, 'loom-mention');
    expect(Uri.decodeComponent(link.uri.path), '@ali');
  });

  test('a full address mention keeps the host and drops punctuation', () {
    final links = loomDetectLinks('ping @ali:devnu.ir.');
    expect(links, hasLength(1));
    expect(Uri.decodeComponent(links.single.uri.path), '@ali:devnu.ir');
    expect(links.single.end, 'ping @ali:devnu.ir'.length);
  });

  test('an email address is not a mention', () {
    expect(loomDetectLinks('mail ali@example.com now'), isEmpty);
  });

  test('address-shaped text without a host separator stays untappable', () {
    expect(loomDetectLinks('write @ali.com here'), isEmpty);
  });

  test('mentions and http links stay ordered and non-overlapping', () {
    final links = loomDetectLinks(
      'open https://a.io then talk to @zed:devnu.ir',
    );
    expect(links.map((link) => link.uri.scheme).toList(), [
      'https',
      'loom-mention',
    ]);
    expect(links.first.start < links.last.start, isTrue);
  });

  testWidgets('bubble tap on a mention reports the mention URI', (
    tester,
  ) async {
    Uri? tapped;
    await tester.pumpWidget(
      MaterialApp(
        theme: LoomTheme.dark(),
        home: Scaffold(
          body: Center(
            child: LoomMessageBubble(
              text: 'ping @ali:devnu.ir',
              time: '12:00',
              mine: false,
              onLinkTap: (uri) => tapped = uri,
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ping @ali:devnu.ir'));
    await tester.pump();
    expect(tapped, isNotNull);
    expect(tapped!.scheme, 'loom-mention');
    expect(Uri.decodeComponent(tapped!.path), '@ali:devnu.ir');
  });

  testWidgets('mention tap wins with actions and quick-taps active', (
    tester,
  ) async {
    Uri? tapped;
    await tester.pumpWidget(
      MaterialApp(
        theme: LoomTheme.dark(),
        home: Scaffold(
          body: Center(
            child: LoomMessageBubble(
              text: 'ping @ali:devnu.ir',
              time: '12:00',
              mine: false,
              onLinkTap: (uri) => tapped = uri,
              onActions: () {},
              onReply: () {},
              onQuickTaps: (count) {},
              quickReactionEmoji: (count) => '\u{1f44d}',
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('ping @ali:devnu.ir'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(
      tapped,
      isNotNull,
      reason: 'the mention span must beat the quick-tap host arena',
    );
    expect(tapped!.scheme, 'loom-mention');
    expect(Uri.decodeComponent(tapped!.path), '@ali:devnu.ir');
  });
}
