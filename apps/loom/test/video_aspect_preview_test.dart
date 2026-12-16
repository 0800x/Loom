import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/loom_design.dart';
import 'package:loom_models/loom_models.dart' as models;
import 'package:loom_next/features/home/presentation/messenger_shell.dart';
import 'package:loom_next/features/messaging/application/media_preparation.dart';
import 'package:loom_next/features/messaging/application/message_content.dart';
import 'package:loom_next/features/messaging/application/messaging_session_controller.dart';
import 'package:loom_next/features/nodes/application/node_directory_controller.dart';
import 'package:loom_next/features/onboarding/application/onboarding_controller.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'widget_smoke_test.dart' show host, usePhoneViewport;

class _TempPaths extends PathProviderPlatform {
  _TempPaths(this.path);
  final String path;
  @override
  Future<String> getTemporaryPath() async => path;
}

class _Messaging extends LoomMessagingSessionController {
  _Messaging({required super.onboarding}) {
    status = LoomMessagingSessionStatus.ready;
    conversations = const [
      models.LoomConversation(
        id: 'saved',
        kind: models.LoomConversationKind.self,
        updatedOrder: 1,
        unreadCount: 0,
        isMuted: false,
        isPinned: false,
      ),
    ];
  }
  @override
  Future<void> open() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('videoPreviewAspect', () {
    test('round thumbnails stay square even with a live decoder', () {
      expect(
        LoomMediaPreparation.videoPreviewAspect(
          round: true,
          playerAspect: 16 / 9,
        ),
        1,
      );
    });

    test('the decoder aspect wins over metadata fallback', () {
      expect(
        LoomMediaPreparation.videoPreviewAspect(
          round: false,
          playerAspect: 9 / 16,
          fallback: 16 / 9,
        ),
        9 / 16,
      );
    });

    test('invalid decoder values fall back, then to the honest default', () {
      expect(
        LoomMediaPreparation.videoPreviewAspect(
          round: false,
          playerAspect: 0,
          fallback: 1080 / 1920,
        ),
        1080 / 1920,
      );
      expect(
        LoomMediaPreparation.videoPreviewAspect(
          round: false,
          playerAspect: double.nan,
          fallback: double.infinity,
        ),
        1.3,
      );
    });
  });

  testWidgets('portrait video placeholder keeps the real aspect ratio', (
    tester,
  ) async {
    final temp = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('loom_video_aspect_'),
    ))!;
    final oldPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _TempPaths(temp.path);
    addTearDown(() async {
      PathProviderPlatform.instance = oldPaths;
      await temp.delete(recursive: true);
    });
    usePhoneViewport(tester);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final nodes = LoomNodeDirectoryController();
    final onboarding = LoomOnboardingController(nodes: nodes)
      ..receipt = const models.LoomRegistrationReceipt(
        accountId: 'test',
        deviceId: 'test',
        address: '@test:home.example',
        homeNode: 'home.example',
      );
    final messaging = _Messaging(onboarding: onboarding);
    addTearDown(nodes.dispose);
    addTearDown(onboarding.dispose);
    addTearDown(messaging.dispose);
    // Portrait clip with metadata only: nothing is cached locally, so the
    // bubble renders the pending placeholder that must carry the video's
    // own shape instead of the generic 1.3 default.
    final media = <String, Object?>{
      'kind': 'video',
      'url': 'https://home.example/api/v1/attachments/att_${'b' * 64}',
      // decode() requires the envelope's key field; the placeholder never
      // decrypts, so any string satisfies the contract.
      'key': 'test-key',
      'bytes': 2048,
      'width': 1080,
      'height': 1920,
    };
    messaging.visibleMessages = {
      'saved': [
        LoomVisibleMessage(
          record: models.LoomMessageRecord(
            id: 'video',
            clientId: 'video',
            conversationId: 'saved',
            senderAddress: '@test:home.example',
            type: models.LoomMessageType.video,
            ciphertext: 'opaque',
            protocolVersion: 'test',
            createdOrder: 1,
            createdAt: DateTime.utc(2026, 12, 15, 12),
            deliveryState: models.LoomDeliveryState.sent,
          ),
          text: LoomMessageContent(
            text: 'Portrait clip',
            attachment: media,
          ).encode(),
          readable: true,
        ),
      ],
    };
    await tester.pumpWidget(
      host(
        LoomMessagingSessionScope(
          controller: messaging,
          child: const MessengerShell(),
        ),
        locale: const Locale('en'),
        theme: LoomTheme.light(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved Messages').first);
    // The row's cache lookup keeps a busy indicator alive (real file IO
    // only lands between runAsync windows), so poll instead of settling.
    for (var attempt = 0; attempt < 30; attempt++) {
      await tester.pump(const Duration(milliseconds: 100));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 30)),
      );
      if (find.byTooltip('Download').evaluate().isNotEmpty) break;
    }
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.byTooltip('Download'), findsOneWidget);
    final ratios = tester
        .widgetList<AspectRatio>(
          find.descendant(
            of: find.byType(LoomMessageBubble),
            matching: find.byType(AspectRatio),
          ),
        )
        .map((widget) => widget.aspectRatio)
        .toList();
    expect(ratios, contains(1080 / 1920));
    expect(ratios, isNot(contains(1.3)));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
