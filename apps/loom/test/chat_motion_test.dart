import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/loom_design.dart';
import 'package:loom_models/loom_models.dart' as models;
import 'package:loom_next/features/home/presentation/messenger_shell.dart';
import 'package:loom_next/features/messaging/application/message_content.dart';
import 'package:loom_next/features/messaging/application/messaging_session_controller.dart';
import 'package:loom_next/features/nodes/application/node_directory_controller.dart';
import 'package:loom_next/features/onboarding/application/onboarding_controller.dart';

import 'widget_smoke_test.dart' show host, usePhoneViewport;

class _Messaging extends LoomMessagingSessionController {
  _Messaging({required super.onboarding}) {
    status = LoomMessagingSessionStatus.ready;
    conversations = [
      const models.LoomConversation(
        id: 'saved',
        kind: models.LoomConversationKind.self,
        updatedOrder: 2,
        unreadCount: 0,
        isMuted: false,
        isPinned: false,
      ),
      const models.LoomConversation(
        id: 'ali',
        kind: models.LoomConversationKind.direct,
        title: 'Ali',
        peerAddress: '@ali:devnu.ir',
        updatedOrder: 1,
        unreadCount: 0,
        isMuted: false,
        isPinned: false,
      ),
    ];
    visibleMessages = {
      'saved': [
        LoomVisibleMessage(
          record: models.LoomMessageRecord(
            id: 'm1',
            clientId: 'm1',
            conversationId: 'saved',
            senderAddress: '@test:home.example',
            type: models.LoomMessageType.text,
            ciphertext: 'opaque',
            protocolVersion: 'test',
            createdOrder: 1,
            createdAt: DateTime.utc(2026, 12, 15, 12),
            deliveryState: models.LoomDeliveryState.sent,
          ),
          text: const LoomMessageContent(text: 'hello there').encode(),
          readable: true,
        ),
      ],
    };
  }
  bool uploading = false;
  void setUploading(bool value) {
    uploading = value;
    notifyListeners();
  }

  @override
  Iterable<({String conversationId, File file, String kind, String caption})>
  transfersFor(String id) sync* {
    if (uploading && id == 'saved') {
      yield (
        conversationId: id,
        file: File('local.txt'),
        kind: 'file',
        caption: 'Local draft',
      );
    }
  }

  @override
  Future<void> open() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'upload indicator lives beside existing history and disappears on completion',
    (tester) async {
      usePhoneViewport(tester);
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
      await tester.pumpWidget(
        LoomMessagingSessionScope(
          controller: messaging,
          child: host(
            const MessengerShell(),
            locale: const Locale('en'),
            theme: LoomTheme.light(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Saved Messages').first);
      await tester.pumpAndSettle();
      messaging.setUploading(true);
      await tester.pump();
      expect(find.text('Local draft'), findsOneWidget);
      expect(find.text('hello there', findRichText: true), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('pending-uploads')),
          matching: find.byType(LinearProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('pending-uploads')),
          matching: find.byType(CircularProgressIndicator),
        ),
        findsNothing,
      );
      messaging.setUploading(false);
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('pending-uploads')), findsNothing);
      expect(find.text('hello there', findRichText: true), findsOneWidget);
    },
  );

  testWidgets('opening a conversation staggers the first messages', (
    tester,
  ) async {
    usePhoneViewport(tester);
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
    await tester.pumpWidget(
      LoomMessagingSessionScope(
        controller: messaging,
        child: host(
          const MessengerShell(),
          locale: const Locale('en'),
          theme: LoomTheme.light(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Saved Messages').first);
    // One frame after the tap the choreography window is open and the
    // message rides a staggered reveal instead of appearing flat.
    await tester.pump();
    expect(find.byType(LoomStaggerReveal), findsWidgets);
    // Once the window closes the list settles back to plain items.
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.byType(LoomStaggerReveal), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('delivery receipt changes animate', (tester) async {
    Widget build({required LoomDeliveryState delivery}) => host(
      LoomMessageBubble(
        text: 'hello',
        time: '12:00',
        mine: true,
        delivery: delivery,
      ),
      theme: LoomTheme.light(),
    );
    await tester.pumpWidget(build(delivery: LoomDeliveryState.sent));
    await tester.pumpAndSettle();
    final switcher = find.descendant(
      of: find.byType(LoomMessageBubble),
      matching: find.byType(AnimatedSwitcher),
    );
    expect(switcher, findsOneWidget);
    await tester.pumpWidget(build(delivery: LoomDeliveryState.read));
    await tester.pumpAndSettle();
    expect(find.byIcon(LoomIcons.done_all_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('highlighted bubbles pop once and settle', (tester) async {
    Widget build({required bool highlighted}) => host(
      LoomMessageBubble(
        text: 'jumped',
        time: '12:00',
        mine: false,
        highlighted: highlighted,
      ),
      theme: LoomTheme.light(),
    );
    await tester.pumpWidget(build(highlighted: false));
    await tester.pumpAndSettle();
    await tester.pumpWidget(build(highlighted: true));
    await tester.pump();
    // Several Transforms live under the pressable (scale internals), so
    // target the one actually scaled above unity by the highlight pulse.
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Transform && widget.transform.getMaxScaleOnAxis() > 1.01,
      ),
      findsOneWidget,
    );
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is Transform && widget.transform.getMaxScaleOnAxis() > 1.01,
      ),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}
