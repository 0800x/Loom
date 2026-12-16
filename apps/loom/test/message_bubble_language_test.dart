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
      .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
      .map((container) => container.foregroundDecoration)
      .whereType<BoxDecoration>()
      .toList();
  expect(decorated, hasLength(1));
  return decorated.single;
}

BoxDecoration _bubbleDecoration(WidgetTester tester) {
  final decorated = tester
      .widgetList<AnimatedContainer>(find.byType(AnimatedContainer))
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
    var radius = (_bubbleDecoration(tester).borderRadius! as BorderRadius);
    expect(radius.topRight, const Radius.circular(6));
    expect(radius.topLeft, const Radius.circular(LoomRadii.surface));

    // Sender corners stay physical with the side spec above.
    await tester.pumpWidget(
      _host(
        _bubble(mine: true, text: 'گروهی', grouped: true),
        locale: const Locale('fa'),
      ),
    );
    radius = _bubbleDecoration(tester).borderRadius! as BorderRadius;
    expect(radius.topRight, const Radius.circular(6));
    expect(radius.topLeft, const Radius.circular(LoomRadii.surface));
  });

  testWidgets('bubbles paint the paired gradient recipe, not a fixed slate', (
    tester,
  ) async {
    await tester.pumpWidget(_host(_bubble(mine: true, text: 'Gradient mine')));
    final mine = _bubbleDecoration(tester);
    final mineGradient = mine.gradient! as LinearGradient;
    expect(mineGradient.colors, hasLength(2));
    expect(mineGradient.colors.first, isNot(mineGradient.colors.last));
    expect(mineGradient.colors.contains(const Color(0xFF263441)), isFalse);
    expect(_bubbleForeground(tester).border, isNotNull);

    await tester.pumpWidget(
      _host(_bubble(mine: false, text: 'Gradient theirs')),
    );
    final theirs = _bubbleDecoration(tester);
    final theirsGradient = theirs.gradient! as LinearGradient;
    expect(theirsGradient.colors, hasLength(2));
    expect(theirsGradient.colors.first, isNot(theirsGradient.colors.last));
    expect(theirsGradient.colors.contains(const Color(0xFF263441)), isFalse);
    // The pair is a pair: outgoing reads stronger than incoming on both
    // gradient and border.
    expect(theirsGradient.colors.first, isNot(mineGradient.colors.first));
    expect(
      LoomBubbleRecipes.mine.strongAlpha,
      greaterThan(LoomBubbleRecipes.theirs.strongAlpha),
    );
    expect(
      LoomBubbleRecipes.mine.borderAlpha,
      greaterThan(LoomBubbleRecipes.theirs.borderAlpha),
    );
    expect(
      LoomBubbleRecipes.theirs.softAlpha,
      lessThan(LoomBubbleRecipes.theirs.strongAlpha),
    );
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
