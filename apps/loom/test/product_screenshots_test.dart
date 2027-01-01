import 'dart:io';
import 'package:geolocator/geolocator.dart' as geo;
import 'package:loom_storage/loom_storage.dart' show LoomContactStore;
import 'package:loom_next/features/people/presentation/people_screen.dart';
import 'package:loom_next/features/people/application/people_controller.dart';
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
import 'package:loom_models/loom_models.dart' hide LoomDeliveryState;
import 'package:loom_next/features/calls/presentation/active_call_screen.dart';
import 'active_call_ux_test.dart' show PreviewCallEngine;
import 'support/ux_evidence.dart';
import 'widget_smoke_test.dart' show host;

// Real production widgets with explicit fictional fixtures. No account/network.
void main() {
  setUpAll(loadUxFonts);
  testWidgets('Voice transcript expands in the Persian message bubble', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 350);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    var expanded = false;
    const transcript =
        'سلام، امروز هوا خیلی خوبه. عصر که رسیدی به من خبر بده تا با هم بریم قدم بزنیم.';
    await tester.pumpWidget(
      host(
        RepaintBoundary(
          child: Scaffold(
            body: Center(
              child: StatefulBuilder(
                builder: (context, change) => LoomMessageBubble(
                  text: '',
                  time: '18:23',
                  mine: true,
                  delivery: LoomDeliveryState.read,
                  deliveryLabel: 'خوانده‌شده',
                  presentation: LoomMessagePresentation.voice,
                  content: LoomVoiceNoteBody(
                    onToggle: () => change(() => expanded = !expanded),
                    transcript: expanded ? transcript : null,
                    audio: LoomAudioTile(
                      file: File('voice-fixture.ogg'),
                      title: 'پیام صوتی',
                      duration: const Duration(seconds: 3),
                      foreground: context.loom.primary,
                      waveform: const [
                        .2,
                        .7,
                        .4,
                        .9,
                        .6,
                        .1,
                        .4,
                        .5,
                        .75,
                        .3,
                        .2,
                        .9,
                        .5,
                        .2,
                        .5,
                        .3,
                        .8,
                        .6,
                        .1,
                        .4,
                        .5,
                        .9,
                        .2,
                        .1,
                        .45,
                        .6,
                        .3,
                        .2,
                        .1,
                        .3,
                        .8,
                        .4,
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        locale: const Locale('fa'),
        theme: LoomTheme.dark(fontFamily: 'Vazirmatn'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(transcript), findsNothing);
    expect(
      tester.getTopLeft(find.text('18:23')).dy -
          tester.getBottomLeft(find.byType(LoomAudioTile)).dy,
      lessThanOrEqualTo(2),
    );
    await captureUxEvidence(tester, 'voice-closed-fa');
    await tester.tap(find.byIcon(LoomIcons.arrow_forward_rounded));
    await tester.pumpAndSettle();
    final selected = find.byType(SelectableText);
    expect(
      tester.widget<SelectableText>(selected).textDirection,
      TextDirection.rtl,
    );
    expect(
      tester.getBottomLeft(selected).dy,
      lessThanOrEqualTo(tester.getTopLeft(find.text('18:23')).dy),
    );
    await captureUxEvidence(tester, 'voice-expanded-fa');
    await tester.tap(find.byIcon(LoomIcons.arrow_upward_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(SelectableText), findsNothing);
    expect(tester.takeException(), isNull);
  });
  testWidgets('Contacts, local search and location modes', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final store = LoomContactStore.openInMemory();
    addTearDown(store.close);
    final now = DateTime.utc(2026, 1, 1);
    for (final name in [
      'Amelia Reid',
      'Aria Kim',
      'Ben Lee',
      'Ethan Cole',
      'Finn Wells',
      'Grace Park',
      'Iris Lane',
      'Maya Brooks',
      'Noah Hart',
    ]) {
      final user = name.split(' ').first.toLowerCase();
      store.upsert(
        LoomContact(
          identityId: 'chn:$user',
          username: user,
          displayName: name,
          canonicalAddress: '@$user:home.example',
          homeNode: 'home.example',
          securityState: LoomContactSecurityState.resolved,
          createdAt: now,
          updatedAt: now,
          lastResolvedAt: now,
        ),
      );
    }
    final people = LoomPeopleController(
      homeNodeProvider: () => 'home.example',
      endpointProvider: () => Uri.parse('https://home.example'),
      accessTokenProvider: () async => 'fixture',
      deviceProofProvider: () async => throw StateError('Offline fixture'),
      contactStore: store,
    );
    addTearDown(people.dispose);
    Widget screen(Widget child) => host(
      RepaintBoundary(child: child),
      theme: LoomTheme.light(fontFamily: 'Vazirmatn'),
      locale: const Locale('en'),
    );
    await tester.pumpWidget(
      screen(LoomPeopleScreen(controller: people, embedded: true)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Aria Kim'), findsOneWidget);
    await captureUxEvidence(tester, 'mobile-contacts-en');
    final rail = find.byKey(const ValueKey('people-initials'));
    expect(rail, findsOneWidget);
    expect(
      find.byKey(const ValueKey('people-add')).hitTestable(),
      findsOneWidget,
    );
    await tester.tapAt(tester.getBottomRight(rail) - const Offset(12, 5));
    await tester.pumpAndSettle();
    expect(find.text('Noah Hart'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField).first, 'Aria');
    await tester.pumpAndSettle();
    expect(find.text('Amelia Reid'), findsNothing);
    expect(find.text('Aria Kim'), findsOneWidget);
    await tester.pumpWidget(
      screen(
        locationShareFixture(
          () async => geo.Position(
            latitude: 35.65,
            longitude: 51.35,
            timestamp: now,
            accuracy: 4,
            altitude: 0,
            altitudeAccuracy: 1,
            heading: 0,
            headingAccuracy: 1,
            speed: 0,
            speedAccuracy: 1,
          ),
          const CustomPaint(painter: _SampleStreets()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await captureUxEvidence(tester, 'mobile-pin-en');
    await tester.tap(find.byKey(const ValueKey('location-live-switch')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30 min'));
    await tester.pumpAndSettle();
    expect(find.text('Share for 30 min'), findsOneWidget);
    await captureUxEvidence(tester, 'mobile-live-location-en');
    await tester.pumpWidget(const SizedBox.shrink());
  });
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
    expect(tester.getSize(bar).width, greaterThan(165));
    expect(find.text('Loom'), findsOneWidget);
    await captureUxEvidence(tester, 'mobile-music-header-en');
    await tester.tap(find.textContaining('Evening Walk').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('full-player-transport')), findsOneWidget);
    final controls = tester.element(
      find.byKey(const ValueKey('full-player-transport')),
    );
    expect(Theme.of(controls).textTheme.bodyMedium?.fontFamily, 'Vazirmatn');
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

// Offline illustration for the tile layer only. No user positions or requests.
class _SampleStreets extends CustomPainter {
  const _SampleStreets();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawColor(const Color(0xffe8ebee), BlendMode.src);
    final park = Paint()..color = const Color(0xffb5e3c9);
    final road = Paint()
      ..color = Colors.white
      ..strokeWidth = 5;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(.31);
    canvas.drawRect(const Rect.fromLTWH(-130, -148, 130, 148), park);
    canvas.drawRect(const Rect.fromLTWH(65, 74, 130, 74), park);
    for (int i = -10; i <= 10; i++) {
      canvas.drawLine(Offset(65.0 * i, -600), Offset(65.0 * i, 600), road);
      canvas.drawLine(Offset(-600, 37.0 * i), Offset(600, 37.0 * i), road);
    }
    canvas.restore();
    final river = Path()
      ..moveTo(-20, 430)
      ..cubicTo(110, 220, 275, 470, 410, 160);
    canvas.drawPath(
      river,
      Paint()
        ..color = const Color(0xff9ad6eb)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 24,
    );
    canvas.drawLine(
      const Offset(-10, 170),
      const Offset(400, 426),
      road..strokeWidth = 19,
    );
    canvas.drawLine(
      const Offset(-10, 170),
      const Offset(400, 426),
      road
        ..color = const Color(0xffffd383)
        ..strokeWidth = 12,
    );
  }

  @override
  bool shouldRepaint(_SampleStreets oldDelegate) => false;
}
