import 'package:flutter_test/flutter_test.dart';
import 'package:loom_models/loom_models.dart';
import 'package:loom_next/app/safe_diagnostics.dart';
import 'package:loom_next/features/messaging/application/message_content.dart';
import 'package:loom_next/features/messaging/application/messaging_session_controller.dart';

void main() {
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
