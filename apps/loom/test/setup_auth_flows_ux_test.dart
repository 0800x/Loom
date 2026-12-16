import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/loom_design.dart';
import 'package:loom_models/loom_models.dart';
import 'package:loom_next/features/nodes/application/node_directory_controller.dart';
import 'package:loom_next/features/onboarding/application/device_link_service.dart';
import 'package:loom_next/features/onboarding/application/onboarding_controller.dart';
import 'package:loom_next/features/onboarding/presentation/link_device_screen.dart';
import 'package:loom_next/features/onboarding/presentation/restore_identity_screen.dart';
import 'package:loom_next/features/onboarding/presentation/sign_in_screen.dart';

class _Nodes extends LoomNodeDirectoryController {}

class _Onboarding extends LoomOnboardingController {
  _Onboarding({
    required super.nodes,
    this.signInError,
    this.signInGate,
    this.restoreError,
    this.restoreGate,
  });

  final String? signInError;
  final Completer<void>? signInGate;
  final String? restoreError;
  final Completer<void>? restoreGate;
  int signInCount = 0;
  int restoreCount = 0;

  @override
  Future<bool> signIn({
    required String nodeDomain,
    required String username,
    required String password,
  }) async {
    signInCount++;
    if (signInGate != null) await signInGate!.future;
    if (signInError != null) {
      errorMessage = signInError;
      notifyListeners();
      return false;
    }
    return true;
  }

  @override
  Future<bool> restoreIdentityWords(String sentence) async {
    restoreCount++;
    if (restoreGate != null) await restoreGate!.future;
    if (restoreError != null) {
      errorMessage = restoreError;
      notifyListeners();
      return false;
    }
    return true;
  }
}

class _LinkService extends LoomDeviceLinkService {
  _LinkService({this.gate, this.error});

  final Completer<void>? gate;
  final Object? error;
  int calls = 0;

  @override
  Future<LoomCreatedDeviceLink> createInvitation(
    LoomOnboardingController onboarding,
  ) async {
    calls++;
    if (gate != null) await gate!.future;
    if (error != null) throw error!;
    return LoomCreatedDeviceLink(
      qrPayload: 'loom-device-link:test-pairing-code',
      expiresAt: DateTime.utc(2026, 12, 15, 12, 30),
      linkId: 'link-test',
    );
  }
}

class _PushObserver extends NavigatorObserver {
  int pushes(String name) => _counts[name] ?? 0;
  final Map<String, int> _counts = {};

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    final name = route.settings.name;
    if (name != null) _counts[name] = (_counts[name] ?? 0) + 1;
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    // pushReplacement reports a replacement, not a push.
    final name = newRoute?.settings.name;
    if (name != null) _counts[name] = (_counts[name] ?? 0) + 1;
  }
}

final _pendingSession = LoomPendingDeviceLinkSession(
  endpoint: Uri.parse('https://node.example'),
  username: 'alice',
  login: const LoomLoginResult(
    receipt: LoomRegistrationReceipt(
      accountId: 'account',
      deviceId: 'device',
      address: '@alice:node.example',
      homeNode: 'node.example',
    ),
    identityId: 'chn:test',
    accessToken: 'access',
    refreshToken: 'refresh',
    accessTokenExpiresInSeconds: 300,
  ),
);

Future<void> _pumpFlow(
  WidgetTester tester, {
  required _Nodes nodes,
  required _Onboarding onboarding,
  required String initialRoute,
  required Map<String, WidgetBuilder> routes,
  Locale locale = const Locale('en'),
  double textScale = 1,
  double viewInsets = 0,
  bool disableAnimations = false,
  bool settle = true,
  _PushObserver? observer,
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
            routes: routes,
            initialRoute: initialRoute,
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(
                textScaler: TextScaler.linear(textScale),
                viewInsets: EdgeInsets.only(bottom: viewInsets),
                disableAnimations: disableAnimations,
              ),
              child: child!,
            ),
          ),
        ),
      ),
    ),
  );
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    // A gated busy indicator animates forever; give the first frames a
    // chance to render instead of waiting for a settle that never comes.
    await tester.pump();
    await tester.pump();
  }
}

Map<String, WidgetBuilder> _authRoutes() => {
  '/': (_) => const Scaffold(body: Text('START')),
  '/messenger': (_) => const Scaffold(body: Text('MESSANGER')),
  '/sign-in': (_) =>
      const LoomSignInScreen(localIdentityProbe: _alwaysLocalIdentity),
  '/restore': (_) => const RestoreIdentityScreen(),
};

Future<bool> _alwaysLocalIdentity() async => true;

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

  group('sign in', () {
    testWidgets('maps credential errors to a friendly sentence', (
      tester,
    ) async {
      final failing = _Onboarding(
        nodes: nodes,
        signInError: 'invalid_credentials',
      );
      addTearDown(failing.dispose);
      await _pumpFlow(
        tester,
        nodes: nodes,
        onboarding: failing,
        initialRoute: '/sign-in',
        routes: _authRoutes(),
      );
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'chat.example.org');
      await tester.enterText(fields.at(1), 'alice');
      await tester.enterText(fields.at(2), 'wrong-password');
      await tester.tap(find.text('Sign in'));
      await tester.pumpAndSettle();
      expect(
        find.text('The username or password is incorrect.'),
        findsOneWidget,
      );
      expect(find.textContaining('invalid_credentials'), findsNothing);
      expect(failing.signInCount, 1);
      expect(find.text('Welcome back'), findsOneWidget);
    });

    testWidgets('loading blocks back and then navigates exactly once', (
      tester,
    ) async {
      final gate = Completer<void>();
      final busy = _Onboarding(nodes: nodes, signInGate: gate);
      addTearDown(busy.dispose);
      final observer = _PushObserver();
      await _pumpFlow(
        tester,
        nodes: nodes,
        onboarding: busy,
        initialRoute: '/sign-in',
        routes: _authRoutes(),
        observer: observer,
      );
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'chat.example.org');
      await tester.enterText(fields.at(1), 'alice');
      await tester.enterText(fields.at(2), 'secret-pass');
      await tester.tap(find.text('Sign in'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      // ignore: invalid_use_of_protected_member
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Welcome back'), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(observer.pushes('/messenger'), 1);
      expect(find.text('MESSANGER'), findsOneWidget);
      expect(busy.signInCount, 1);
    });

    testWidgets('Persian RTL, large text and keyboard keep the CTA usable', (
      tester,
    ) async {
      await _pumpFlow(
        tester,
        nodes: nodes,
        onboarding: onboarding,
        initialRoute: '/sign-in',
        routes: _authRoutes(),
        locale: const Locale('fa'),
        textScale: 1.8,
        viewInsets: 300,
      );
      expect(
        Directionality.of(tester.element(find.byType(LoomSignInScreen))),
        TextDirection.rtl,
      );
      expect(find.text('ورود'), findsOneWidget);
      final cta = tester.getRect(find.text('ورود'));
      final screen = tester.getSize(find.byType(MaterialApp));
      expect(cta.bottom, lessThanOrEqualTo(screen.height - 300 + 1));
      expect(tester.takeException(), isNull);
    });
  });

  group('restore', () {
    testWidgets('incomplete words stay local and never submit', (tester) async {
      await _pumpFlow(
        tester,
        nodes: nodes,
        onboarding: onboarding,
        initialRoute: '/restore',
        routes: _authRoutes(),
      );
      await tester.enterText(find.byType(TextField), 'one two three');
      await tester.ensureVisible(find.text('Restore account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restore account'));
      await tester.pumpAndSettle();
      expect(
        find.text('Enter all 24 words, in their original order.'),
        findsOneWidget,
      );
      expect(onboarding.restoreCount, 0);
      expect(find.text('Bring your account back'), findsOneWidget);
    });

    testWidgets('server errors are mapped and typed words are preserved', (
      tester,
    ) async {
      final failing = _Onboarding(
        nodes: nodes,
        restoreError: 'invalid_recovery_words',
      );
      addTearDown(failing.dispose);
      await _pumpFlow(
        tester,
        nodes: nodes,
        onboarding: failing,
        initialRoute: '/restore',
        routes: _authRoutes(),
      );
      final words = List.generate(24, (i) => 'word${i + 1}').join(' ');
      await tester.enterText(find.byType(TextField), words);
      await tester.ensureVisible(find.text('Restore account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restore account'));
      await tester.pumpAndSettle();
      expect(
        find.text('Something went wrong. Please try again.'),
        findsOneWidget,
      );
      expect(find.textContaining('invalid_recovery_words'), findsNothing);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, words);
      expect(failing.restoreCount, 1);
    });

    testWidgets('loading blocks back, then restores into sign in once', (
      tester,
    ) async {
      final gate = Completer<void>();
      final busy = _Onboarding(nodes: nodes, restoreGate: gate);
      addTearDown(busy.dispose);
      final observer = _PushObserver();
      await _pumpFlow(
        tester,
        nodes: nodes,
        onboarding: busy,
        initialRoute: '/restore',
        routes: _authRoutes(),
        observer: observer,
      );
      final words = List.generate(24, (i) => 'word${i + 1}').join(' ');
      await tester.enterText(find.byType(TextField), words);
      await tester.ensureVisible(find.text('Restore account'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restore account'));
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      // ignore: invalid_use_of_protected_member
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Bring your account back'), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(observer.pushes('/sign-in'), 1);
      expect(find.text('Welcome back'), findsOneWidget);
      expect(find.byType(RestoreIdentityScreen), findsNothing);
    });

    testWidgets('back returns to start while idle', (tester) async {
      await _pumpFlow(
        tester,
        nodes: nodes,
        onboarding: onboarding,
        initialRoute: '/restore',
        routes: _authRoutes(),
      );
      await tester.tap(find.byIcon(LoomIcons.arrow_back_rounded));
      await tester.pumpAndSettle();
      expect(find.text('START'), findsOneWidget);
    });

    testWidgets('Persian RTL, large text and keyboard keep the CTA usable', (
      tester,
    ) async {
      await _pumpFlow(
        tester,
        nodes: nodes,
        onboarding: onboarding,
        initialRoute: '/restore',
        routes: _authRoutes(),
        locale: const Locale('fa'),
        textScale: 1.8,
        viewInsets: 300,
      );
      expect(
        Directionality.of(tester.element(find.byType(RestoreIdentityScreen))),
        TextDirection.rtl,
      );
      expect(find.text('بازیابی حساب'), findsOneWidget);
      final cta = tester.getRect(find.text('بازیابی حساب'));
      final screen = tester.getSize(find.byType(MaterialApp));
      expect(cta.bottom, lessThanOrEqualTo(screen.height - 300 + 1));
      expect(tester.takeException(), isNull);
    });
  });

  group('link device', () {
    testWidgets('invitation errors are mapped, never raw', (tester) async {
      final service = _LinkService(error: Exception('unexpected-failure'));
      await _pumpFlow(
        tester,
        nodes: nodes,
        onboarding: onboarding,
        initialRoute: '/link-device',
        routes: {
          '/': (_) => const Scaffold(body: Text('START')),
          '/link-device': (_) => LinkDeviceScreen(service: service),
        },
      );
      expect(
        find.text('Something went wrong. Please try again.'),
        findsOneWidget,
      );
      expect(find.textContaining('unexpected-failure'), findsNothing);
      await tester.ensureVisible(find.text('Generate QR'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Generate QR'));
      await tester.pumpAndSettle();
      expect(service.calls, 2);
      expect(find.text('Link a new device'), findsOneWidget);
    });

    testWidgets('loading blocks back until the QR is ready, then back works', (
      tester,
    ) async {
      final gate = Completer<void>();
      final service = _LinkService(gate: gate);
      await _pumpFlow(
        tester,
        nodes: nodes,
        onboarding: onboarding,
        initialRoute: '/link-device',
        routes: {
          '/': (_) => const Scaffold(body: Text('START')),
          '/link-device': (_) => LinkDeviceScreen(service: service),
        },
        settle: false,
      );
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      // ignore: invalid_use_of_protected_member
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('Link a new device'), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.textContaining('Expires at'), findsOneWidget);
      // ignore: invalid_use_of_protected_member
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('START'), findsOneWidget);
    });

    testWidgets('pairing code typed before a failed verify is preserved', (
      tester,
    ) async {
      // Desktop layout: no camera scanner, so the paste field and CTA fit
      // the short test viewport. Cleared before the body returns because
      // binding invariants run before tearDown callbacks.
      debugDefaultTargetPlatformOverride = TargetPlatform.linux;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final service = _LinkService();
      await _pumpFlow(
        tester,
        nodes: nodes,
        onboarding: onboarding,
        initialRoute: '/',
        routes: {
          '/': (_) => const Scaffold(body: Text('START')),
          '/link-device': (_) => LinkDeviceScreen(service: service),
        },
      );
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .pushNamed('/link-device', arguments: _pendingSession);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'not-a-pairing-code');
      await tester.tap(find.text('Verify and link'));
      await tester.pumpAndSettle();
      expect(find.byType(TextField), findsOneWidget);
      final field = tester.widget<TextField>(find.byType(TextField));
      expect(field.controller!.text, 'not-a-pairing-code');
      expect(find.byIcon(LoomIcons.error_outline_rounded), findsWidgets);
      expect(service.calls, 0);
      debugDefaultTargetPlatformOverride = null;
    });

    testWidgets('Persian RTL, large text and keyboard keep the CTA usable', (
      tester,
    ) async {
      final service = _LinkService(error: Exception('busy-form'));
      await _pumpFlow(
        tester,
        nodes: nodes,
        onboarding: onboarding,
        initialRoute: '/link-device',
        routes: {
          '/': (_) => const Scaffold(body: Text('START')),
          '/link-device': (_) => LinkDeviceScreen(service: service),
        },
        locale: const Locale('fa'),
        textScale: 1.8,
        viewInsets: 300,
      );
      expect(
        Directionality.of(tester.element(find.byType(LinkDeviceScreen))),
        TextDirection.rtl,
      );
      expect(find.text('ساخت QR'), findsOneWidget);
      final cta = tester.getRect(find.text('ساخت QR'));
      final screen = tester.getSize(find.byType(MaterialApp));
      expect(cta.bottom, lessThanOrEqualTo(screen.height - 300 + 1));
      expect(tester.takeException(), isNull);
    });
  });
}
