import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_models/loom_models.dart' as models;
import 'package:loom_next/features/home/presentation/global_search_screen.dart';
import 'package:loom_next/features/messaging/application/messaging_session_controller.dart';
import 'package:loom_next/features/nodes/application/node_directory_controller.dart';
import 'package:loom_next/features/onboarding/application/onboarding_controller.dart';

class _SearchMessaging extends LoomMessagingSessionController {
  _SearchMessaging({required super.onboarding, required this.hit});
  final ({models.LoomMessageRecord record, String body}) hit;

  @override
  bool get searchEnabled => true;

  @override
  List<({models.LoomMessageRecord record, String body})> searchLocalMessages(
    String query, {
    int limit = 80,
  }) {
    if (query.trim().isEmpty) return const [];
    return [hit];
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  models.LoomMessageRecord record(String conversationId) =>
      models.LoomMessageRecord(
        id: 'm-1',
        clientId: 'c-1',
        conversationId: conversationId,
        senderAddress: '@alice:home.example',
        type: models.LoomMessageType.text,
        ciphertext: 'cipher',
        protocolVersion: 'direct-v1',
        createdOrder: 1,
        createdAt: DateTime(2026, 12, 15, 14, 3),
        deliveryState: models.LoomDeliveryState.sent,
      );

  Widget host(
    LoomMessagingSessionController messaging, {
    Locale locale = const Locale('en'),
  }) {
    return MaterialApp(
      locale: locale,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('fa')],
      onGenerateRoute: (settings) {
        if (settings.name == '/search') {
          return MaterialPageRoute<String>(
            builder: (_) => GlobalSearchScreen(messaging: messaging),
          );
        }
        return MaterialPageRoute<String>(builder: (_) => const _Landing());
      },
      home: const _Landing(),
    );
  }

  testWidgets('a tapped hit returns its conversation ID to the shell', (
    tester,
  ) async {
    _Landing.lastResult = null;
    final nodes = LoomNodeDirectoryController();
    final onboarding = LoomOnboardingController(nodes: nodes);
    final messaging = _SearchMessaging(
      onboarding: onboarding,
      hit: (record: record('conv-42'), body: 'lunch at noon'),
    );
    addTearDown(() {
      messaging.dispose();
      onboarding.dispose();
      nodes.dispose();
    });
    await tester.pumpWidget(host(messaging));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-search')));
    await tester.pumpAndSettle();

    expect(find.text('Search messages'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'lunch');
    await tester.pumpAndSettle();
    expect(find.text('lunch at noon'), findsOneWidget);

    await tester.tap(find.text('lunch at noon'));
    await tester.pumpAndSettle();
    expect(_Landing.lastResult, 'conv-42');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('search screen copy is localized for Persian', (tester) async {
    final nodes = LoomNodeDirectoryController();
    final onboarding = LoomOnboardingController(nodes: nodes);
    final messaging = _SearchMessaging(
      onboarding: onboarding,
      hit: (record: record('conv-1'), body: 'hi'),
    );
    addTearDown(() {
      messaging.dispose();
      onboarding.dispose();
      nodes.dispose();
    });
    await tester.pumpWidget(host(messaging, locale: const Locale('fa')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-search')));
    await tester.pumpAndSettle();

    expect(find.text('جستجوی پیام‌ها'), findsOneWidget);
    expect(find.text('جستجو در پیام‌های این دستگاه'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}

class _Landing extends StatelessWidget {
  const _Landing();
  static String? lastResult;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: TextButton(
        key: const ValueKey('open-search'),
        onPressed: () async {
          lastResult = await Navigator.pushNamed<String>(context, '/search');
        },
        child: const Text('open'),
      ),
    ),
  );
}
