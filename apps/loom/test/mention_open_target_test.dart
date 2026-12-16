import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/loom_design.dart';
import 'package:loom_models/loom_models.dart' as models;
import 'package:loom_next/features/home/presentation/messenger_shell.dart';
import 'package:loom_next/features/messaging/application/mentions.dart';
import 'package:loom_next/features/messaging/application/message_content.dart';
import 'package:loom_next/features/messaging/application/messaging_session_controller.dart';
import 'package:loom_next/features/nodes/application/node_directory_controller.dart';
import 'package:loom_next/features/onboarding/application/onboarding_controller.dart';
import 'package:loom_next/features/profile/presentation/peer_profile_screen.dart';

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
          text: const LoomMessageContent(text: 'ping @ali:devnu.ir').encode(),
          readable: true,
        ),
      ],
    };
  }
  @override
  Future<void> open() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('loomResolveMentionAddress', () {
    test('full tokens normalize to a canonical address', () {
      expect(
        loomResolveMentionAddress(
          '@ALI:Devnu.IR',
          knownAddresses: const [],
          homeNode: 'home.example',
        ),
        '@ali:devnu.ir',
      );
    });

    test('bare names prefer a known address over the Home Node guess', () {
      expect(
        loomResolveMentionAddress(
          '@ali',
          knownAddresses: const [null, '@ali:devnu.ir'],
          homeNode: 'home.example',
        ),
        '@ali:devnu.ir',
      );
      expect(
        loomResolveMentionAddress(
          '@zed',
          knownAddresses: const ['@ali:devnu.ir'],
          homeNode: 'home.example',
        ),
        '@zed:home.example',
      );
    });

    test('tokens that cannot be Loom addresses resolve to null', () {
      expect(
        loomResolveMentionAddress(
          '@x',
          knownAddresses: const [],
          homeNode: 'home.example',
        ),
        isNull,
      );
      expect(
        loomResolveMentionAddress(
          '   ',
          knownAddresses: const [],
          homeNode: 'home.example',
        ),
        isNull,
      );
    });
  });

  testWidgets('tapping a mention in a message opens that chat', (tester) async {
    LoomMentionProbe.clear();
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

    final fixtureIds = messaging.conversations.map((c) => c.id).toList();
    expect(fixtureIds, ['saved', 'ali']);
    final label = find.text('ping @ali:devnu.ir');
    expect(label, findsOneWidget);
    // The linked-text widget must be the one rendering the message: it owns
    // the mention span recognizers.
    final linked = find.byWidgetPredicate(
      (widget) => widget.runtimeType.toString() == '_LinkedMessageText',
    );
    final ancestors = tester
        .element(label)
        .toStringDeep()
        .split('\n')
        .take(24)
        .join(' | ');
    expect(
      linked,
      findsWidgets,
      reason: 'message is not linked-text; ancestors=$ancestors',
    );
    final hitTypes = tester
        .hitTestOnBinding(tester.getRect(label).center)
        .path
        .map((entry) => entry.target.runtimeType)
        .join('>');
    // Tap the laid-out boxes of the mention glyphs themselves, not the
    // text widget center (the text may be aligned away from its middle).
    final para = tester.renderObject<RenderParagraph>(label);
    final mentionBoxes = para.getBoxesForSelection(
      const TextSelection(baseOffset: 5, extentOffset: 19),
    );
    final box = mentionBoxes.first;
    final mentionCenter = para.localToGlobal(
      Offset((box.left + box.right) / 2, (box.top + box.bottom) / 2),
    );
    final local = para.globalToLocal(mentionCenter);
    final posAt = para.getPositionForOffset(local);
    LoomMentionProbe.log(
      'box=${box.left.toStringAsFixed(1)},${box.top.toStringAsFixed(1)},'
      '${box.right.toStringAsFixed(1)},${box.bottom.toStringAsFixed(1)} '
      'local=${local.dx.toStringAsFixed(1)},${local.dy.toStringAsFixed(1)} '
      'pos=${posAt.offset}',
    );
    final mentionHits = tester
        .hitTestOnBinding(mentionCenter)
        .path
        .map((entry) => entry.target.runtimeType)
        .join('>');
    await tester.tapAt(mentionCenter);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));

    final error = tester.takeException();
    final snackbars = find.byType(SnackBar).evaluate().length;
    final profileUp = find.byType(LoomPeerProfileScreen).evaluate().length;
    final ids = messaging.conversations.map((c) => c.id).join(',');
    final peers = messaging.conversations.map((c) => c.peerAddress).join(',');
    expect(peers, 'null,@ali:devnu.ir');
    final labelType = tester.widget(label).runtimeType;
    final linkedAnc = find
        .ancestor(
          of: label,
          matching: find.byWidgetPredicate(
            (widget) => widget.runtimeType.toString() == '_LinkedMessageText',
          ),
        )
        .evaluate()
        .length;
    expect(
      find.byType(LoomConversationSurface),
      findsOneWidget,
      reason:
          'label=$labelType anc=$linkedAnc hits=$hitTypes mHits=$mentionHits '
          'probe=[${LoomMentionProbe.events.join(' | ')}] '
          'profile=$profileUp snack=$snackbars ids=[$ids]',
    );
    expect(find.byType(LoomPeerProfileScreen), findsNothing);
    expect(error, isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
