import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/loom_design.dart';
import 'package:loom_models/loom_models.dart' as models;
import 'package:loom_next/features/home/presentation/messenger_shell.dart';
import 'package:loom_next/features/messaging/application/mentions.dart';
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

  group('loomDetectMentions', () {
    test('finds full and partial mention tokens', () {
      final mentions = loomDetectMentions(
        'hi @alice:home.example and @bob done',
      );
      expect(mentions, hasLength(2));
      expect(mentions.first.token, 'alice:home.example');
      expect(mentions.first.start, 3);
      expect(mentions.last.token, 'bob');
    });

    test('an @ inside a word is an address, not a mention', () {
      expect(loomDetectMentions('mail bob@example.com now'), isEmpty);
      expect(loomDetectMentions('(@alice)'), hasLength(1));
    });
  });

  group('loomActiveMention', () {
    test('reports the token left of a collapsed caret', () {
      final active = loomActiveMention('hey @ali', 8);
      expect(active, isNotNull);
      expect(active!.start, 4);
      expect(active.token, 'ali');
    });

    test('stops at a space and at a word boundary', () {
      expect(loomActiveMention('hey @alice done', 14), isNull);
      expect(loomActiveMention('hey @alice', 10), isNotNull);
      expect(loomActiveMention('x@al', 4), isNull);
    });
  });

  testWidgets('composer shows matching suggestions and inserts the address', (
    tester,
  ) async {
    final temp = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('loom_mentions_'),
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
    await tester.pumpAndSettle();

    // The message-search field only exists while searching, so the last
    // TextField in the tree is the composer.
    final composer = find.byType(TextField).last;
    await tester.enterText(composer, 'hello @te');
    await tester.pumpAndSettle();
    final suggestion = find.byKey(const ValueKey('mention-@test:home.example'));
    expect(suggestion, findsOneWidget);
    await tester.tap(suggestion);
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(composer);
    expect(field.controller!.text, 'hello @test:home.example ');
    expect(
      field.controller!.selection.baseOffset,
      'hello @'.length + '@test:home.example '.length,
    );
    // The strip disappears once the fragment is completed.
    expect(suggestion, findsNothing);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
