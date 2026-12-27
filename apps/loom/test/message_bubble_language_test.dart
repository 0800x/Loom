import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/loom_design.dart';

Widget _host(
  Widget bubble, {
  Locale locale = const Locale('en'),
  bool disableAnimations = false,
  double textScale = 1,
}) => MaterialApp(
  locale: locale,
  supportedLocales: const [Locale('en'), Locale('fa')],
  localizationsDelegates: const [
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  theme: LoomTheme.light(),
  builder: (context, appChild) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      textScaler: TextScaler.linear(textScale),
      disableAnimations: disableAnimations,
    ),
    child: appChild!,
  ),
  home: Scaffold(
    body: Center(child: SizedBox(width: 420, child: bubble)),
  ),
);

LoomMessageBubble _bubble({
  required bool mine,
  required String text,
  String time = '12:34',
  bool grouped = false,
}) => LoomMessageBubble(text: text, time: time, mine: mine, grouped: grouped);

BoxDecoration _bubbleForeground(WidgetTester tester) {
  final decorated = tester
      .widgetList<Container>(find.byKey(const ValueKey('loom-bubble-surface')))
      .map((container) => container.foregroundDecoration)
      .whereType<BoxDecoration>()
      .toList();
  expect(decorated, hasLength(1));
  return decorated.single;
}

BoxDecoration _bubbleDecoration(WidgetTester tester) {
  final decorated = tester
      .widgetList<Container>(find.byKey(const ValueKey('loom-bubble-surface')))
      .map((container) => container.decoration)
      .whereType<BoxDecoration>()
      .toList();
  expect(decorated, hasLength(1));
  return decorated.single;
}

/// Signed distance of the message text from the bubble column center:
/// positive = physically right, negative = physically left.
double _edge(WidgetTester tester, String text) =>
    tester.getCenter(find.text(text)).dx -
    tester.getCenter(find.byType(LoomMessageBubble)).dx;

void main() {
  for (final locale in const [Locale('en'), Locale('fa')]) {
    testWidgets('Music keeps the clock and menu beside the track in $locale', (
      tester,
    ) async {
      var opened = false;
      await tester.pumpWidget(
        _host(
          LoomMessageBubble(
            time: '12:34',
            mine: true,
            music: true,
            text: '',
            presentation: LoomMessagePresentation.voice,
            onActions: () => opened = true,
            content: const SizedBox(height: 60, key: ValueKey('track')),
          ),
          locale: locale,
        ),
      );
      final row = tester.getRect(find.byKey(const ValueKey('track')));
      expect(
        tester.getCenter(find.text('12:34')).dy,
        lessThanOrEqualTo(row.bottom),
      );
      await tester.tap(find.byIcon(LoomIcons.more_vert_rounded));
      await tester.pump();
      expect(opened, isTrue);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets(
    'short text bubbles are symmetric and fit their contents in both scripts',
    (tester) async {
      for (final text in ['Hello', 'سلام']) {
        await tester.pumpWidget(
          _host(
            LoomMessageBubble(
              text: text,
              time: '10:00',
              mine: true,
              onActions: () {},
            ),
          ),
        );
        final surface = tester.widget<Container>(
          find.byKey(const ValueKey('loom-bubble-surface')),
        );
        final padding = surface.padding!.resolve(TextDirection.ltr);
        expect(padding.top, padding.bottom);
        expect(padding.bottom, lessThanOrEqualTo(5));
        expect(surface.constraints!.minHeight, 0);
        final radius = _bubbleDecoration(tester).borderRadius! as BorderRadius;
        expect(radius.bottomLeft, radius.bottomRight);
      }
    },
  );
  testWidgets(
    'composer uses first strong character without changing UI direction',
    (tester) async {
      await tester.pumpWidget(
        _host(
          LoomGlassComposer(
            hintText: 'Message',
            attachTooltip: 'Attach',
            voiceTooltip: 'Voice',
            sendTooltip: 'Send',
            onSend: () {},
          ),
        ),
      );
      final field = find.byType(TextField);
      await tester.enterText(field, '42 سلام');
      await tester.pump();
      expect(tester.widget<TextField>(field).textDirection, TextDirection.rtl);
      await tester.enterText(field, 'Hi سلام');
      await tester.pump();
      expect(tester.widget<TextField>(field).textDirection, TextDirection.ltr);
    },
  );

  testWidgets('short replies stay below quotes even with room beside them', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const LoomMessageBubble(
          text: 'Yes',
          quotedText: 'Tea?',
          time: '10:00',
          mine: true,
          continues: true,
        ),
      ),
    );
    expect(
      tester.getTopLeft(find.text('Yes')).dy,
      greaterThan(tester.getBottomLeft(find.text('Tea?')).dy),
    );
    final shape = _bubbleDecoration(tester).borderRadius! as BorderRadius;
    expect(shape.bottomRight, const Radius.circular(LoomRadii.bubbleTail));
  });

  testWidgets('Persian in English UI uses RTL after a numeric prefix', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const LoomMessageBubble(text: '42 سلام', time: '10:00', mine: false),
      ),
    );
    expect(
      tester.widget<EditableText>(find.text('42 سلام')).textDirection,
      TextDirection.rtl,
    );
  });

  testWidgets('outgoing stays on the same edge in both directions', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(_bubble(mine: true, text: 'Hello from home')),
    );
    expect(
      Directionality.of(tester.element(find.text('Hello from home'))),
      TextDirection.ltr,
    );
    expect(_edge(tester, 'Hello from home'), greaterThan(0));

    await tester.pumpWidget(
      _host(_bubble(mine: false, text: 'Reply from them')),
    );
    expect(_edge(tester, 'Reply from them'), lessThan(0));

    await tester.pumpWidget(
      _host(_bubble(mine: true, text: 'پیام من'), locale: const Locale('fa')),
    );
    expect(
      Directionality.of(tester.element(find.text('پیام من'))),
      TextDirection.rtl,
    );
    // The shipped spec keeps outgoing physically on the right in RTL too;
    // only entrance motion and quote markers follow the reading direction.
    expect(_edge(tester, 'پیام من'), greaterThan(0));

    await tester.pumpWidget(
      _host(
        _bubble(mine: false, text: 'پاسخ آن‌ها'),
        locale: const Locale('fa'),
      ),
    );
    expect(_edge(tester, 'پاسخ آن‌ها'), lessThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('grouped sender corners stay on the sender edge', (tester) async {
    await tester.pumpWidget(
      _host(_bubble(mine: true, text: 'grouped', grouped: true)),
    );
    var radius = _bubbleDecoration(tester).borderRadius! as BorderRadius;
    expect(radius.topRight, const Radius.circular(LoomRadii.bubbleTail));
    expect(radius.topLeft, const Radius.circular(LoomRadii.bubble));

    // Sender corners stay physical with the side spec above.
    await tester.pumpWidget(
      _host(
        _bubble(mine: true, text: 'گروهی', grouped: true),
        locale: const Locale('fa'),
      ),
    );
    radius = _bubbleDecoration(tester).borderRadius! as BorderRadius;
    expect(radius.topRight, const Radius.circular(LoomRadii.bubbleTail));
    expect(radius.topLeft, const Radius.circular(LoomRadii.bubble));
  });

  testWidgets('bubbles paint flat paired fills with a whisper of shadow', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_bubble(mine: true, text: 'Flat mine')));
    final mine = _bubbleDecoration(tester);
    expect(mine.gradient, isNull);
    final mineColor = mine.color!;
    expect(mineColor, isNot(const Color(0xFF263441)));
    // Outgoing has no outline; incoming carries the hairline border.
    expect(_bubbleForeground(tester).border, isNull);
    expect(mineColor, const Color(0xFFCEF3ED));
    // Flat means flat: one soft shadow, never the old heavy drop.
    expect(mine.boxShadow, hasLength(1));
    expect(mine.boxShadow!.single.blurRadius, lessThanOrEqualTo(8));
    expect(mine.boxShadow!.single.color.a, lessThanOrEqualTo(.12));

    await tester.pumpWidget(_host(_bubble(mine: false, text: 'Flat theirs')));
    final theirs = _bubbleDecoration(tester);
    expect(theirs.gradient, isNull);
    expect(_bubbleForeground(tester).border, isNotNull);
    // The pair is a pair: outgoing reads stronger than incoming on both
    // fill and border, without any gradient depth.
    expect(theirs.color, isNot(mineColor));
    expect(theirs.color, const Color(0xFFFFFFFF));
    expect(tester.takeException(), isNull);
  });

  testWidgets('English and Persian text render with their own direction', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(_bubble(mine: false, text: 'Hello there', time: '09:41')),
    );
    expect(find.text('Hello there'), findsOneWidget);
    expect(find.text('09:41'), findsOneWidget);

    await tester.pumpWidget(
      _host(
        _bubble(mine: true, text: 'سلام دنیا', time: '۰۹:۴۱'),
        locale: const Locale('fa'),
      ),
    );
    expect(find.text('سلام دنیا'), findsOneWidget);
    expect(find.text('۰۹:۴۱'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('entrance motion runs, and collapses under reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        LoomSendReveal(
          animate: true,
          outgoing: true,
          child: _bubble(mine: true, text: 'Animated in'),
        ),
      ),
    );
    await tester.pump();
    final midOpacity = tester
        .widget<Opacity>(
          find.ancestor(
            of: find.byType(LoomMessageBubble),
            matching: find.byType(Opacity),
          ),
        )
        .opacity;
    expect(midOpacity, lessThan(1));
    await tester.pumpAndSettle();
    final settled = tester
        .widget<Opacity>(
          find.ancestor(
            of: find.byType(LoomMessageBubble),
            matching: find.byType(Opacity),
          ),
        )
        .opacity;
    expect(settled, 1);

    await tester.pumpWidget(
      _host(
        LoomSendReveal(
          animate: true,
          outgoing: true,
          child: _bubble(mine: true, text: 'Animated in'),
        ),
        disableAnimations: true,
      ),
    );
    await tester.pump();
    final reduced = tester
        .widget<Opacity>(
          find.ancestor(
            of: find.byType(LoomMessageBubble),
            matching: find.byType(Opacity),
          ),
        )
        .opacity;
    expect(reduced, 1);
    expect(find.text('Animated in'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large text keeps the bubble readable and semantics intact', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      _host(_bubble(mine: true, text: 'Scaled bubble text'), textScale: 1.5),
    );
    expect(find.text('Scaled bubble text'), findsOneWidget);
    expect(tester.getSemantics(find.text('Scaled bubble text')), isNotNull);
    expect(tester.takeException(), isNull);
    semantics.dispose();
  });
}
