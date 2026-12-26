import 'package:loom_design/loom_design.dart';
import 'package:loom_next/features/nodes/application/node_directory_controller.dart';
import 'package:loom_next/features/onboarding/application/onboarding_controller.dart';
import 'package:loom_next/features/onboarding/presentation/identity_creation_screen.dart';
import 'package:loom_next/features/onboarding/presentation/username_validation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _Nodes extends LoomNodeDirectoryController {}

class _Onboarding extends LoomOnboardingController {
  _Onboarding({required super.nodes});
  int createCount = 0;
  bool createReturns = false;

  @override
  Future<bool> createIdentity({
    required String username,
    required String displayName,
    required String password,
  }) async {
    createCount++;
    return createReturns;
  }
}

Future<void> _pumpIdentity(
  WidgetTester tester,
  _Nodes nodes,
  _Onboarding onboarding, {
  Locale locale = const Locale('en'),
  double textScale = 1,
  bool keyboardOpen = false,
  Map<String, WidgetBuilder> routes = const {},
}) async {
  await tester.pumpWidget(
    LoomGlassScope(
      quality: LoomGlassQuality.disabled,
      child: LoomNodeDirectoryScope(
        controller: nodes,
        child: LoomOnboardingScope(
          controller: onboarding,
          child: MaterialApp(
            locale: locale,
            supportedLocales: const [Locale('en'), Locale('fa')],
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            theme: LoomTheme.light(),
            routes: routes,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                viewInsets: EdgeInsets.only(bottom: keyboardOpen ? 300 : 0),
              ),
              child: child!,
            ),
            home: const IdentityCreationScreen(),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Finder _usernameField() => _fieldAt(0);
Future<void> _next(WidgetTester tester, String text) async {
  await tester.enterText(_fieldAt(0), text);
  await tester.testTextInput.receiveAction(TextInputAction.next);
  await tester.pumpAndSettle();
}

Finder _fieldAt(int index) => find
    .byWidgetPredicate(
      (widget) => widget is TextFormField && widget.controller != null,
    )
    .at(index);

void main() {
  late _Nodes nodes;
  late _Onboarding onboarding;

  setUp(() {
    nodes = _Nodes();
    onboarding = _Onboarding(nodes: nodes);
  });

  tearDown(() {
    onboarding.dispose();
    nodes.dispose();
  });

  group('username validation rules (UI-only)', () {
    test('valid usernames match the registration pattern', () {
      expect(inspectLoomUsername('abc'), LoomUsernameIssue.none);
      expect(inspectLoomUsername('_ab'), LoomUsernameIssue.none);
      expect(inspectLoomUsername('0ab'), LoomUsernameIssue.none);
      expect(inspectLoomUsername('a_b-c.d'), LoomUsernameIssue.none);
      expect(inspectLoomUsername('user.name-123'), LoomUsernameIssue.none);
    });

    test('boundary lengths 2, 3, 32 and 33', () {
      expect(inspectLoomUsername('ab'), LoomUsernameIssue.tooShort);
      expect(inspectLoomUsername('abc'), LoomUsernameIssue.none);
      expect(inspectLoomUsername('a' * 32), LoomUsernameIssue.none);
      expect(inspectLoomUsername('a' * 33), LoomUsernameIssue.tooLong);
    });

    test('leading dots, dashes, uppercase, spaces and Persian are invalid', () {
      expect(inspectLoomUsername('.abc'), LoomUsernameIssue.badStart);
      expect(inspectLoomUsername('-abc'), LoomUsernameIssue.badStart);
      expect(inspectLoomUsername('Abc'), LoomUsernameIssue.badStart);
      expect(inspectLoomUsername('سلام'), LoomUsernameIssue.badStart);
      expect(inspectLoomUsername('ab cd'), LoomUsernameIssue.badCharacters);
      expect(inspectLoomUsername('abcد'), LoomUsernameIssue.badCharacters);
      expect(inspectLoomUsername(''), LoomUsernameIssue.empty);
    });
  });

  testWidgets('no error before typing', (tester) async {
    await _pumpIdentity(tester, nodes, onboarding);
    expect(find.text('Enter a username.'), findsNothing);
    expect(find.text('Enter the name people will see.'), findsNothing);
    expect(find.text('Use a password with 12–256 characters.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('specific feedback while typing', (tester) async {
    await _pumpIdentity(tester, nodes, onboarding);

    await _next(tester, 'Alice');
    await tester.enterText(_usernameField(), '.abc');
    await tester.pumpAndSettle();
    expect(
      find.text('Start with a lowercase English letter, number, or _.'),
      findsOneWidget,
    );
    expect(find.byIcon(LoomIcons.check_rounded), findsNothing);

    await tester.enterText(_usernameField(), 'ab');
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Use at least 3 characters: English letters, numbers, _ . or -.',
      ),
      findsOneWidget,
    );

    await tester.enterText(_usernameField(), 'Abc');
    await tester.pumpAndSettle();
    expect(
      find.text('Start with a lowercase English letter, number, or _.'),
      findsOneWidget,
    );

    await tester.enterText(_usernameField(), 'abc def');
    await tester.pumpAndSettle();
    expect(
      find.text('Use only English letters, numbers, _ . or -.'),
      findsOneWidget,
    );

    await tester.enterText(_usernameField(), 'valid_name9');
    await tester.pumpAndSettle();
    expect(
      find.text('Use only English letters, numbers, _ . or -.'),
      findsNothing,
    );
    expect(find.byIcon(LoomIcons.check_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('submit explains invalid fields', (tester) async {
    await _pumpIdentity(tester, nodes, onboarding);
    await tester.ensureVisible(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(onboarding.createCount, 0);
    expect(find.text('Enter the name people will see.'), findsOneWidget);
    await _next(tester, 'Alice');
    expect(find.text('Welcome, Alice'), findsOneWidget);
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a username.'), findsOneWidget);
    await _next(tester, 'alice_01');
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Use a password with 12–256 characters.'), findsOneWidget);
    expect(onboarding.createCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('valid form continues to recovery', (tester) async {
    onboarding.createReturns = true;
    await _pumpIdentity(
      tester,
      nodes,
      onboarding,
      routes: {'/recovery': (_) => const Scaffold(body: Text('RECOVERY STEP'))},
    );
    await _next(tester, 'Alice');
    await _next(tester, 'alice_01');
    await tester.enterText(_fieldAt(0), 'longenoughpass');
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Continue'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(onboarding.createCount, 1);
    expect(find.text('RECOVERY STEP'), findsOneWidget);
    expect(find.byType(IdentityCreationScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Persian RTL shows Persian feedback', (tester) async {
    await _pumpIdentity(tester, nodes, onboarding, locale: const Locale('fa'));
    expect(
      Directionality.of(tester.element(find.byType(IdentityCreationScreen))),
      TextDirection.rtl,
    );
    await _next(tester, 'Alice');
    await tester.enterText(_usernameField(), '.abc');
    await tester.pumpAndSettle();
    expect(
      find.text('با حرف کوچک انگلیسی، عدد یا _ شروع کنید.'),
      findsOneWidget,
    );
    await tester.enterText(_usernameField(), 'valid_name9');
    await tester.pumpAndSettle();
    expect(find.text('با حرف کوچک انگلیسی، عدد یا _ شروع کنید.'), findsNothing);
    expect(find.byIcon(LoomIcons.check_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large text keeps the CTA with keyboard open', (tester) async {
    await _pumpIdentity(
      tester,
      nodes,
      onboarding,
      textScale: 1.8,
      keyboardOpen: true,
    );
    expect(find.byType(TextFormField), findsOneWidget);
    await tester.ensureVisible(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Continue'), findsOneWidget);
    expect(
      tester.getRect(find.text('Continue')).bottom,
      lessThan(844),
      reason: 'CTA stays on screen above the keyboard',
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('the username error is exposed to semantics', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpIdentity(tester, nodes, onboarding);
    await _next(tester, 'Alice');
    await tester.enterText(_usernameField(), '.abc');
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(
        'Start with a lowercase English letter, number, or _.',
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    handle.dispose();
  });
}
