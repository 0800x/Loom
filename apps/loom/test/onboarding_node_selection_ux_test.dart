import 'package:loom_design/loom_design.dart';
import 'package:loom_next/features/nodes/application/node_directory_controller.dart';
import 'package:loom_next/features/nodes/data/node_directory_repository.dart';
import 'package:loom_next/features/onboarding/application/onboarding_controller.dart';
import 'package:loom_next/features/onboarding/presentation/onboarding_node_selection_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestNodes extends LoomNodeDirectoryController {
  _TestNodes()
    : super(
        repository: LoomNodeDirectoryRepository(
          config: const LoomNodeDirectoryConfig(
            registryManifest: null,
            registrySignature: null,
            registryPublicKey: null,
          ),
        ),
      ) {
    state = LoomNodeDirectoryState.ready;
  }
}

Widget _screen(
  _TestNodes nodes,
  LoomOnboardingController onboarding, {
  Locale locale = const Locale('en'),
  double textScale = 1,
  bool keyboardOpen = false,
}) => LoomGlassScope(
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
        theme: LoomTheme.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            viewInsets: EdgeInsets.only(bottom: keyboardOpen ? 300 : 0),
          ),
          child: Directionality(
            textDirection: locale.languageCode == 'fa'
                ? TextDirection.rtl
                : TextDirection.ltr,
            child: child!,
          ),
        ),
        home: const LoomOnboardingNodeSelectionScreen(),
      ),
    ),
  ),
);

void main() {
  late _TestNodes nodes;
  late LoomOnboardingController onboarding;

  setUp(() {
    nodes = _TestNodes();
    onboarding = LoomOnboardingController(nodes: nodes);
  });
  tearDown(() {
    onboarding.dispose();
    nodes.dispose();
  });

  testWidgets('local HTTPS details stay advanced but retain explicit import', (
    tester,
  ) async {
    await tester.pumpWidget(_screen(nodes, onboarding));
    await tester.pumpAndSettle();

    expect(find.text('Import local HTTPS certificate'), findsNothing);
    final advanced = find.byKey(const ValueKey('advanced-server-options'));
    await tester.ensureVisible(advanced);
    await tester.tap(advanced);
    await tester.pumpAndSettle();
    expect(find.text('Import local HTTPS certificate'), findsOneWidget);
    expect(find.textContaining('SHA256 fingerprint'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('changed server fingerprint is a clear non-accepting warning', (
    tester,
  ) async {
    nodes.state = LoomNodeDirectoryState.error;
    nodes.errorMessage =
        'Well-known Node fingerprint does not match the signed registry entry';
    await tester.pumpWidget(_screen(nodes, onboarding));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('It was not trusted automatically.'),
      findsOneWidget,
    );
    expect(
      find.textContaining(
        'fingerprint does not match the signed registry entry',
      ),
      findsNothing,
    );
    expect(find.text('Check this server'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TLS error keeps a direct local-certificate recovery action', (
    tester,
  ) async {
    nodes.state = LoomNodeDirectoryState.error;
    nodes.errorMessage = 'tls_handshake';
    await tester.pumpWidget(_screen(nodes, onboarding));
    await tester.pumpAndSettle();

    expect(find.text('Import local HTTPS certificate'), findsOneWidget);
    expect(find.textContaining('doesn\'t trust this server'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Persian RTL form remains available with large text and keyboard',
    (tester) async {
      await tester.pumpWidget(
        _screen(
          nodes,
          onboarding,
          locale: const Locale('fa'),
          textScale: 2,
          keyboardOpen: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.byWidgetPredicate(
          (widget) =>
              widget is Directionality &&
              widget.textDirection == TextDirection.rtl,
        ),
        findsWidgets,
      );
      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('نشانی سرور'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('loading feedback is announced without relying on motion', (
    tester,
  ) async {
    nodes.state = LoomNodeDirectoryState.loading;
    await tester.pumpWidget(
      LoomAccessibilityScope(
        overrides: const LoomAccessibilityOverrides(reduceMotion: true),
        child: _screen(nodes, onboarding),
      ),
    );
    await tester.pump();

    expect(find.text('Loading verified server list…'), findsOneWidget);
    expect(find.byIcon(LoomIcons.sync_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
