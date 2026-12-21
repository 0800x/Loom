import 'dart:io';
import 'package:loom_next/features/media/presentation/compact_playback_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:loom_next/features/profile/presentation/profile_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/loom_design.dart';
import 'package:loom_next/features/home/presentation/messenger_shell.dart';
import 'package:loom_next/features/onboarding/presentation/welcome_screen.dart';
import 'package:loom_next/features/media/application/playback_controller.dart';
import 'package:loom_next/features/media/presentation/playback_host.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'package:loom_calls/loom_calls.dart';
import 'package:loom_models/loom_models.dart';
import 'package:loom_next/features/calls/presentation/active_call_screen.dart';
import 'active_call_ux_test.dart' show PreviewCallEngine;
import 'support/ux_evidence.dart';
import 'widget_smoke_test.dart' show host;

// Real production widgets with explicit fictional fixtures. No account/network.
void main() {
  setUpAll(loadUxFonts);
  testWidgets('Compact header, now playing and emoji tray', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final playback = LoomPlaybackController.instance;
    playback.sourcePath = '/fixture/synthetic-audio.wav';
    playback.title = 'Evening Walk';
    playback.subtitle = 'Iris Lane';
    playback.music = true;
    playback.duration = const Duration(minutes: 3);
    playback.position = const Duration(seconds: 43);
    loomMusicAtTop.value = true;
    loomMusicCompact.value = true;
    addTearDown(() {
      playback.sourcePath = null;
      playback.music = false;
      playback.setExpanded(false);
      loomMusicAtTop.value = false;
      loomMusicCompact.value = false;
    });
    await tester.pumpWidget(
      host(
        const RepaintBoundary(
          child: LoomGlassScope(
            quality: LoomGlassQuality.reduced,
            child: MessengerShell(preview: true),
          ),
        ),
        theme: LoomTheme.light(fontFamily: 'Vazirmatn'),
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    final bar = find.byKey(const ValueKey('compact-player-bar'));
    expect(bar, findsOneWidget);
    expect(tester.getSize(bar).height, lessThan(42));
    expect(tester.getSize(bar).width, greaterThan(220));
    await captureUxEvidence(tester, 'mobile-music-header-en');
    await tester.tap(find.textContaining('Evening Walk').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('full-player-transport')), findsOneWidget);
    await captureUxEvidence(tester, 'mobile-player-en');
    await tester.tap(find.byTooltip('Close').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maya Brooks').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Emoji and GIFs'));
    await tester.pumpAndSettle();
    await captureUxEvidence(tester, 'mobile-emoji-en');
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Audio call screen', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final engine = PreviewCallEngine(
      const LoomCallSnapshot(
        kind: LoomCallKind.audio,
        lifecycle: LoomCallLifecycle.connected,
      ),
    );
    addTearDown(engine.dispose);
    await tester.pumpWidget(
      host(
        RepaintBoundary(
          child: LoomActiveCallScreen(engine: engine, peerLabel: 'Maya Brooks'),
        ),
        locale: const Locale('en'),
        theme: LoomTheme.dark(fontFamily: 'Vazirmatn'),
      ),
    );
    await tester.pump(const Duration(milliseconds: 500));
    await captureUxEvidence(tester, 'mobile-call-en');
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Profile capture', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      host(
        const RepaintBoundary(child: ProfileScreen(preview: true)),
        theme: LoomTheme.dark(fontFamily: 'Vazirmatn'),
        locale: const Locale('en'),
      ),
    );
    await tester.pumpAndSettle();
    await captureUxEvidence(tester, 'mobile-dark-profile-en');
    await tester.pumpWidget(const SizedBox.shrink());
  });
  for (final mode in LoomThemeMode.values) {
    for (final size in const [Size(390, 844), Size(1440, 960)]) {
      final platform = size.width < 600 ? 'mobile' : 'desktop';
      testWidgets('English product capture $platform ${mode.name}', (
        tester,
      ) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final theme = switch (mode) {
          LoomThemeMode.light => LoomTheme.light(fontFamily: 'Vazirmatn'),
          LoomThemeMode.dark => LoomTheme.dark(fontFamily: 'Vazirmatn'),
          LoomThemeMode.oled => LoomTheme.oled(fontFamily: 'Vazirmatn'),
        };
        await tester.pumpWidget(
          host(
            const RepaintBoundary(
              child: LoomGlassScope(
                quality: LoomGlassQuality.disabled,
                child: MessengerShell(preview: true),
              ),
            ),
            locale: const Locale('en'),
            theme: theme,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await captureUxEvidence(tester, '$platform-${mode.name}-chats-en');
        await tester.tap(find.text('Maya Brooks').first);
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await captureUxEvidence(
          tester,
          '$platform-${mode.name}-conversation-en',
        );
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
  for (final mode in LoomThemeMode.values) {
    testWidgets('English settings and onboarding capture ${mode.name}', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final theme = switch (mode) {
        LoomThemeMode.light => LoomTheme.light(fontFamily: 'Vazirmatn'),
        LoomThemeMode.dark => LoomTheme.dark(fontFamily: 'Vazirmatn'),
        LoomThemeMode.oled => LoomTheme.oled(fontFamily: 'Vazirmatn'),
      };
      await tester.pumpWidget(
        host(
          const RepaintBoundary(child: MessengerShell(preview: true)),
          theme: theme,
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Settings').last);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await captureUxEvidence(tester, 'mobile-${mode.name}-settings-en');
      await tester.pumpWidget(
        host(
          RepaintBoundary(
            child: WelcomeScreen(
              onThemeChanged: (_) {},
              onLocaleChanged: (_) {},
            ),
          ),
          theme: theme,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final welcome = tester.element(find.byType(WelcomeScreen));
      final images = tester.widgetList<Image>(find.byType(Image)).toList();
      await tester.runAsync(() async {
        for (final image in images) {
          if (welcome.mounted) await precacheImage(image.image, welcome);
        }
      });
      await tester.pumpAndSettle();
      await captureUxEvidence(tester, 'mobile-${mode.name}-onboarding-en');
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
  // Populate a simulated Screenshots album only with this run's own renders.
  testWidgets('Attachment gallery with Loom screenshots', (tester) async {
    final folder = Platform.environment['LOOM_UX_EVIDENCE'];
    if (folder == null) return;
    final photos = await tester.runAsync(() async {
      final files = await Directory(folder)
          .list()
          .where(
            (item) =>
                item.path.endsWith('.png') &&
                item.uri.pathSegments.last.startsWith('mobile-') &&
                !item.path.endsWith('gallery-en.png'),
          )
          .toList();
      files.sort((a, b) => a.path.compareTo(b.path));
      return Future.wait(files.map((item) => File(item.path).readAsBytes()));
    });
    if (photos == null || photos.isEmpty) return;
    const channel = MethodChannel('com.fluttercandies/photo_manager');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'requestPermissionExtend':
          return PermissionState.authorized.index;
        case 'getAssetPathList':
          return {
            'data': [
              {
                'id': 'all',
                'name': 'Screenshots',
                'isAll': true,
                'assetCount': photos.length,
              },
            ],
          };
        case 'getAssetListPaged':
          return {
            'data': [
              for (var i = 0; i < photos.length; i++)
                {
                  'id': '$i',
                  'type': 1,
                  'width': 390,
                  'height': 844,
                  'createDt': 200 - i,
                  'modifiedDt': 200 - i,
                },
            ],
          };
        case 'getThumb':
          return photos[int.parse((call.arguments as Map)['id'] as String)];
        default:
          return true;
      }
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      // Capture the Navigator overlay as well as the conversation route.
      RepaintBoundary(
        child: host(
          const LoomGlassScope(
            quality: LoomGlassQuality.disabled,
            child: MessengerShell(preview: true),
          ),
          theme: LoomTheme.light(fontFamily: 'Vazirmatn'),
          locale: const Locale('en'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Maya Brooks').first);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Attach'));
    await tester.pumpAndSettle();
    final images = tester.widgetList<Image>(find.byType(Image)).toList();
    final gallery = tester.element(find.byTooltip('Multi-select'));
    await tester.runAsync(() async {
      for (final image in images) {
        if (gallery.mounted) await precacheImage(image.image, gallery);
      }
    });
    await tester.pumpAndSettle();
    await captureUxEvidence(tester, 'mobile-gallery-en');
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Desktop production music surface with mocked playback state', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1440, 960);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final playback = LoomPlaybackController.instance;
    // Visual fixture only: no decoder, audible playback or native integration.
    playback.sourcePath = '/fixture/synthetic-audio.wav';
    playback.title = 'Evening Walk';
    playback.subtitle = 'Iris Lane • Fictional audio';
    playback.music = true;
    playback.playing = true;
    playback.duration = const Duration(minutes: 3, seconds: 24);
    playback.position = const Duration(seconds: 48);
    addTearDown(() {
      playback.sourcePath = null;
      playback.playing = false;
      playback.music = false;
      playback.setExpanded(false);
    });
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        navigatorKey: navigator,
        theme: LoomTheme.light(fontFamily: 'Vazirmatn'),
        locale: const Locale('en'),
        supportedLocales: const [Locale('en'), Locale('fa')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        builder: (context, child) => RepaintBoundary(
          child: LoomPlaybackHost(navigatorKey: navigator, child: child!),
        ),
        home: const MessengerShell(preview: true),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    await captureUxEvidence(tester, 'desktop-light-music-mini-en');
    await tester.tap(find.text('Evening Walk').first);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Music player'), findsOneWidget);
    expect(
      tester
          .getSize(find.byKey(const ValueKey('full-player-transport')))
          .height,
      greaterThan(40),
    );
    expect(tester.takeException(), isNull);
    await captureUxEvidence(tester, 'desktop-light-music-player-en');
    await tester.pumpWidget(const SizedBox.shrink());
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
