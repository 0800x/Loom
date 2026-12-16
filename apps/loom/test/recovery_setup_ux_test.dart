import 'dart:io';

import 'package:loom_design/loom_design.dart';
import 'package:loom_models/loom_models.dart';
import 'package:loom_next/features/nodes/application/node_directory_controller.dart';
import 'package:loom_next/features/onboarding/application/onboarding_controller.dart';
import 'package:loom_next/features/onboarding/presentation/recovery_screen.dart';
import 'package:loom_next/features/onboarding/presentation/recovery_verification_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

class _Nodes extends LoomNodeDirectoryController {}

class _TempPaths extends PathProviderPlatform {
  _TempPaths(this.path);
  final String path;
  @override
  Future<String> getTemporaryPath() async => path;
}

// LoomRecoveryBackup rejects anything outside ^[a-z]{1,16}$, so the
// synthetic fixture words stay letter-only (aa..df) while remaining
// obviously fake.
final _words = List<String>.generate(
  24,
  (index) =>
      '${String.fromCharCode(97 + index ~/ 6)}'
      '${String.fromCharCode(97 + index % 6)}',
);

class _Onboarding extends LoomOnboardingController {
  _Onboarding({required super.nodes}) {
    pendingIdentity = LoomPendingIdentity(
      identity: LoomIdentityPublic(
        identityId: 'chn:test',
        publicKey: 'public-key',
        fingerprint: 'FINGERPRINT',
        createdAt: DateTime.utc(2026, 1, 1),
      ),
      recovery: LoomRecoveryMaterial(
        mnemonicWords: _words,
        recoveryId: 'recovery',
      ),
    );
  }

  int commitCount = 0;

  @override
  Future<bool> commitAndRegister() async {
    commitCount++;
    return true;
  }
}

Future<void> _pumpFlow(
  WidgetTester tester,
  _Nodes nodes,
  _Onboarding onboarding, {
  required String initialRoute,
  required Map<String, WidgetBuilder> routes,
  Locale locale = const Locale('en'),
  double textScale = 1,
  bool keyboardOpen = false,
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
            routes: {
              '/': (_) => const Scaffold(body: Text('START')),
              ...routes,
            },
            initialRoute: initialRoute,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                viewInsets: EdgeInsets.only(bottom: keyboardOpen ? 300 : 0),
              ),
              child: child!,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Map<String, WidgetBuilder> _routes() => {
  '/recovery': (_) => const RecoveryScreen(),
  '/recovery-verify': (_) => const RecoveryVerificationScreen(),
  '/ready': (_) => const Scaffold(body: Text('READY')),
};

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

  for (final locale in [const Locale('en'), const Locale('fa')]) {
    testWidgets('numbered phrase grid stays LTR in ${locale.languageCode}', (
      tester,
    ) async {
      await _pumpFlow(
        tester,
        nodes,
        onboarding,
        initialRoute: '/recovery',
        routes: _routes(),
        locale: locale,
      );
      final reveal = locale.languageCode == 'fa' ? 'نمایش' : 'Reveal';
      await tester.ensureVisible(find.text(reveal));
      await tester.tap(find.text(reveal));
      await tester.pumpAndSettle();
      expect(find.text('1.'), findsOneWidget);
      expect(find.text('24.'), findsOneWidget);
      expect(find.text('aa'), findsOneWidget);
      expect(find.text('df'), findsOneWidget);
      final direction = Directionality.of(tester.element(find.text('aa')));
      expect(direction, TextDirection.ltr);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('copy needs confirmation and hides words', (tester) async {
    final log = <MethodCall>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        log.add(call);
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    Iterable<MethodCall> clipboardWrites() =>
        log.where((call) => call.method == 'Clipboard.setData');
    await _pumpFlow(
      tester,
      nodes,
      onboarding,
      initialRoute: '/recovery',
      routes: _routes(),
    );
    await tester.ensureVisible(find.text('Reveal'));
    await tester.tap(find.text('Reveal'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Copy 24 words'));
    await tester.tap(find.text('Copy 24 words'));
    await tester.pumpAndSettle();
    expect(find.text('Copy all 24 words?'), findsOneWidget);
    expect(find.textContaining('clipboard'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(clipboardWrites(), isEmpty);
    expect(find.text('Copy 24 words'), findsOneWidget);
    await tester.tap(find.text('Copy 24 words'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Copy'));
    await tester.pumpAndSettle();
    expect(clipboardWrites(), hasLength(1));
    final message = clipboardWrites().single.arguments as Map<Object?, Object?>;
    expect(message['text'], _words.join(' '));
    expect(find.text('aa'), findsNothing, reason: 'hidden after copying');
    expect(find.text('Reveal'), findsOneWidget);
    expect(find.textContaining('Words copied'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('header back asks before leaving', (tester) async {
    await _pumpFlow(
      tester,
      nodes,
      onboarding,
      initialRoute: '/recovery',
      routes: _routes(),
    );
    await tester.tap(find.byIcon(LoomIcons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Leave setup for now?'), findsOneWidget);
    await tester.tap(find.text('Keep setting up'));
    await tester.pumpAndSettle();
    expect(find.byType(RecoveryScreen), findsOneWidget);
    await tester.tap(find.byIcon(LoomIcons.arrow_back_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Leave for now'));
    await tester.pumpAndSettle();
    expect(find.byType(RecoveryScreen), findsNothing);
    expect(find.text('START'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('system back asks before leaving', (tester) async {
    await _pumpFlow(
      tester,
      nodes,
      onboarding,
      initialRoute: '/recovery',
      routes: _routes(),
    );
    // The canonical Android/system back simulation in widget tests.
    // ignore: invalid_use_of_protected_member
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Leave setup for now?'), findsOneWidget);
    await tester.tap(find.text('Leave for now'));
    await tester.pumpAndSettle();
    expect(find.byType(RecoveryScreen), findsNothing);
    expect(find.text('START'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('backing up later still finishes setup', (tester) async {
    await _pumpFlow(
      tester,
      nodes,
      onboarding,
      initialRoute: '/recovery',
      routes: _routes(),
    );
    await tester.ensureVisible(find.text('Back up later'));
    await tester.tap(find.text('Back up later'));
    await tester.pumpAndSettle();
    expect(find.text('Keep a recovery backup'), findsOneWidget);
    final temp = Directory.systemTemp.createTempSync('loom_recovery_defer_');
    final oldPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TempPaths(temp.path);
    addTearDown(() {
      PathProviderPlatform.instance = oldPaths;
      temp.deleteSync(recursive: true);
    });
    await tester.tap(find.text('Continue for now'));
    // The reminder file write is real IO, which only lands between
    // runAsync windows; pump until the ready screen takes over.
    for (
      var attempt = 0;
      attempt < 30 && find.text('READY').evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
    }
    await tester.pumpAndSettle();
    expect(onboarding.commitCount, 1);
    expect(find.text('READY'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // Drain any queued reminder snackbars before the test ends.
    await tester.pump(const Duration(seconds: 12));
    await tester.pumpAndSettle();
  });

  testWidgets('large text keeps the phrase usable', (tester) async {
    await _pumpFlow(
      tester,
      nodes,
      onboarding,
      initialRoute: '/recovery',
      routes: _routes(),
      textScale: 1.8,
    );
    await tester.ensureVisible(find.text('Reveal'));
    await tester.tap(find.text('Reveal'));
    await tester.pumpAndSettle();
    expect(find.text('1.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('wrong words do not register', (tester) async {
    await _pumpFlow(
      tester,
      nodes,
      onboarding,
      initialRoute: '/recovery-verify',
      routes: _routes(),
    );
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'wrong-one');
    await tester.enterText(fields.at(1), 'wrong-two');
    await tester.tap(find.text('Finish setup'));
    await tester.pumpAndSettle();
    expect(
      find.text('Those words do not match your recovery phrase.'),
      findsOneWidget,
    );
    expect(onboarding.commitCount, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('correct words finish setup once', (tester) async {
    await _pumpFlow(
      tester,
      nodes,
      onboarding,
      initialRoute: '/recovery-verify',
      routes: _routes(),
    );
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), _words[3]);
    await tester.enterText(fields.at(1), _words[16]);
    await tester.tap(find.text('Finish setup'));
    await tester.pumpAndSettle();
    expect(onboarding.commitCount, 1);
    expect(find.byType(RecoveryVerificationScreen), findsNothing);
    expect(find.text('READY'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('keyboard keeps slots and CTA reachable', (tester) async {
    await _pumpFlow(
      tester,
      nodes,
      onboarding,
      initialRoute: '/recovery-verify',
      routes: _routes(),
      keyboardOpen: true,
    );
    expect(find.byType(TextField), findsNWidgets(2));
    await tester.ensureVisible(find.text('Finish setup'));
    await tester.pumpAndSettle();
    expect(find.text('Finish setup'), findsOneWidget);
    expect(
      tester.getRect(find.text('Finish setup')).bottom,
      lessThan(844),
      reason: 'CTA stays on screen above the keyboard',
    );
    expect(tester.takeException(), isNull);
  });
}
