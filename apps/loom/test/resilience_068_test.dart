import 'dart:io';
import 'package:flutter/widgets.dart' show Rect;
import 'package:loom_next/features/media/presentation/image_editor.dart';
import 'package:loom_next/features/messaging/application/media_preparation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_models/loom_models.dart';
import 'package:loom_next/app/safe_diagnostics.dart';
import 'package:loom_next/features/messaging/application/message_content.dart';
import 'package:loom_next/features/messaging/application/messaging_session_controller.dart';

void main() {
  test(
    'send diagnostics preserve the primary failure without a payload',
    () async {
      LoomDiagnostics.send(LoomSendStage.http, status: 503);
      LoomDiagnostics.send(LoomSendStage.custody);
      final report = await LoomDiagnostics.report();
      expect(report, contains('503'));
      expect(report, contains('custody'));
      expect(report, contains('http'));
      LoomDiagnostics.send(LoomSendStage.other, status: 999999);
      expect(await LoomDiagnostics.report(), isNot(contains('999999')));
    },
  );
  test('crop maps through pan and zoom in source coordinates', () {
    expect(
      loomCropRect(
        const Rect.fromLTWH(.25, .125, .5, .5),
        const Rect.fromLTWH(.25, 0, .5, 1),
      ),
      const Rect.fromLTWH(.375, .125, .25, .5),
    );
  });
  test(
    'document mode keeps original bytes and does not own the source',
    () async {
      final dir = await Directory.systemTemp.createTemp('loom-document');
      addTearDown(() => dir.delete(recursive: true));
      final bytes = [0, 255, 37, 44, 32];
      final file = await File('${dir.path}/edited.png').writeAsBytes(bytes);
      final prepared = await LoomMediaPreparation.prepare(file, 'file');
      expect(prepared.file.path, file.path);
      await prepared.dispose();
      expect(await file.readAsBytes(), bytes);
    },
  );
  test(
    'a corrupt document does not poison adjacent messages or receipts',
    () async {
      final record = LoomMessageRecord(
        id: 'local',
        clientId: 'private-id',
        conversationId: 'private-chat',
        senderAddress: 'test@private',
        type: LoomMessageType.text,
        ciphertext: 'opaque',
        protocolVersion: 'test',
        createdOrder: 1,
        createdAt: DateTime.utc(2026),
        deliveryState: LoomDeliveryState.sent,
      );
      for (final raw in [
        '{',
        '{"v":1,"text":"private-text","attachment":{"kind":"image"}}',
        '{"v":1,"text":"private-text","location":{"lat":110}}',
      ]) {
        final bad = LoomVisibleMessage(
          record: record,
          text: '${LoomMessageContent.prefix}$raw',
          readable: true,
        );
        expect(bad.readable, isFalse);
        expect(bad.content.attachment, isNull);
        expect(bad.content.location, isNull);
        expect(bad.text, isNot(contains('private-text')));
      }
      final valid = LoomVisibleMessage(
        record: record,
        text: 'private-text',
        readable: true,
      );
      expect(valid.text, 'private-text');
      final report = await LoomDiagnostics.report();
      expect(report, isNot(contains('private')));
      expect(report, contains('document'));
    },
  );
}
