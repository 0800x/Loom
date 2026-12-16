import 'package:loom_design/loom_design.dart';
import 'package:loom_models/loom_models.dart';
import 'package:loom_next/features/nodes/application/node_directory_controller.dart';
import 'package:loom_next/features/onboarding/application/onboarding_controller.dart';
import 'package:loom_next/features/onboarding/application/recovery_backup_reminder.dart';
import 'package:loom_next/features/onboarding/presentation/ready_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

class _Nodes extends LoomNodeDirectoryController {}

class _Onboarding extends LoomOnboardingController {
  _Onboarding({required super.nodes, this.withReceipt = true}) {
    if (!withReceipt) return;
    committedIdentity = LoomIdentityPublic(
      identityId: 'chn:test',
      publicKey: 'public-key',
      fingerprint: 'FINGERPRINT',
      createdAt: DateTime.utc(2026, 1, 1),
    );
    receipt = const LoomRegistrationReceipt(
      accountId: 'account',
      deviceId: 'device',
      address: '@alice:home.example',
      homeNode: 'home.example',
    );
    username = 'alice';
  }

  final bool withReceipt;
}

/// In-memory reminder store: the production store touches the file system,
/// which never resolves inside the test's fake-async zone.
class _ReminderStore extends LoomRecoveryBackupReminderStore {
  _ReminderStore([this.status]);
  final LoomRecoveryBackupStatus? status;
  @override
  Future<LoomRecoveryBackupStatus?> load(String identityId) async => status;
}

class _PushObserver extends NavigatorObserver {
  int messengerPushes = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route.settings.name == '/messenger') messengerPushes++;
  }
}

Future<void> _pumpReady(
  WidgetTester tester,
  _Nodes nodes,
  _Onboarding onboarding, {
  _PushObserver? observer,
  LoomRecoveryBackupReminderStore? reminderStore,
  Locale locale = const Locale('en'),
  double textScale = 1,
  bool disableAnimations = false,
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
            navigatorObservers: [if (observer != null) observer],
            routes: {
              '/': (_) => const Scaffold(body: Text('START')),
              '/ready': (_) =>
                  ReadyScreen(reminderStore: reminderStore ?? _ReminderStore()),
              '/messenger': (_) => const Scaffold(body: Text('MESSANGER')),
            },
            initialRoute: '/ready',
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                disableAnimations: disableAnimations,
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

  testWidgets('summary shows server and an honest backup status', (
    tester,
  ) async {
    await _pumpReady(tester, nodes, onboarding);
    expect(find.text('@alice:home.example'), findsOneWidget);
    expect(find.text('home.example'), findsOneWidget);
    expect(find.text('Backup not confirmed'), findsOneWidget);
    expect(find.text('Recovery backup saved'), findsNothing);
    expect(find.text('One more step'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('summary reads in Persian inside an RTL layout', (tester) async {
    await _pumpReady(tester, nodes, onboarding, locale: const Locale('fa'));
    expect(
      Directionality.of(tester.element(find.byType(ReadyScreen))),
      TextDirection.rtl,
    );
    expect(find.text('پشتیبان تأیید نشده'), findsOneWidget);
    expect(find.text('شروع گفتگو'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large text keeps the summary and CTA usable', (tester) async {
    await _pumpReady(tester, nodes, onboarding, textScale: 1.8);
    expect(find.text('Backup not confirmed'), findsOneWidget);
    await tester.ensureVisible(find.text('Start chatting'));
    await tester.pumpAndSettle();
    expect(find.text('Start chatting'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a saved backup reports the saved status', (tester) async {
    await _pumpReady(
      tester,
      nodes,
      onboarding,
      reminderStore: _ReminderStore(LoomRecoveryBackupStatus.saved),
    );
    expect(find.text('Recovery backup saved'), findsOneWidget);
    expect(find.text('Backup not confirmed'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('start chatting navigates into chats exactly once', (
    tester,
  ) async {
    final observer = _PushObserver();
    await _pumpReady(tester, nodes, onboarding, observer: observer);
    await tester.ensureVisible(find.text('Start chatting'));
    await tester.tap(find.text('Start chatting'));
    await tester.pumpAndSettle();
    expect(observer.messengerPushes, 1);
    expect(find.text('MESSANGER'), findsOneWidget);
    expect(find.byType(ReadyScreen), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion still navigates exactly once', (tester) async {
    final observer = _PushObserver();
    await _pumpReady(
      tester,
      nodes,
      onboarding,
      observer: observer,
      disableAnimations: true,
    );
    await tester.ensureVisible(find.text('Start chatting'));
    await tester.tap(find.text('Start chatting'));
    await tester.pumpAndSettle();
    expect(observer.messengerPushes, 1);
    expect(find.text('MESSANGER'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('missing receipt falls back to the start route', (tester) async {
    onboarding.dispose();
    onboarding = _Onboarding(nodes: nodes, withReceipt: false);
    final observer = _PushObserver();
    await _pumpReady(tester, nodes, onboarding, observer: observer);
    expect(find.text('One more step'), findsOneWidget);
    expect(find.text('Return to start'), findsOneWidget);
    await tester.ensureVisible(find.text('Return to start'));
    await tester.tap(find.text('Return to start'));
    await tester.pumpAndSettle();
    expect(find.text('START'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
