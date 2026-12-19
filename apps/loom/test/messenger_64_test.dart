import 'package:flutter_test/flutter_test.dart';
import 'package:loom_next/features/media/application/video_note_geometry.dart';
import 'package:loom_models/loom_models.dart' as models;
import 'package:loom_next/features/messaging/application/message_content.dart';
import 'package:loom_next/features/messaging/application/messaging_session_controller.dart';

void main() {
  test('Only a valid video track can recover from a codec failure', () {
    const track = {'width': 480, 'height': 640, 'durationMs': 1200};
    expect(loomUsableVideoTake(track), isTrue);
    expect(loomUsableVideoTake({...track, 'height': 0}), isFalse);
    expect(loomUsableVideoTake({...track, 'durationMs': 120}), isFalse);
    expect(loomUsableVideoTake(const {}), isFalse);
  });
  final now = DateTime.utc(2026, 12, 19);
  test('Typing rejects echoes, stale events, and offline peers', () {
    bool accept(String sender, {int seconds = 1, bool? online}) =>
        loomAcceptTyping(
          now: now,
          sentAt: now.subtract(Duration(seconds: seconds)),
          sender: sender,
          ownId: 'me',
          presence: online == null
              ? null
              : LoomPeerPresence(online: online, observedAt: now),
        );
    expect(accept('ME'), isFalse);
    expect(accept('them', online: false), isFalse);
    expect(accept('them', online: true), isTrue);
    expect(accept('them', seconds: 6), isFalse);
    expect(accept('them', seconds: -1), isFalse);
  });
  test('Location updates retain the payload and original bubble key', () {
    LoomVisibleMessage point(int n) => LoomVisibleMessage(
      record: models.LoomMessageRecord(
        id: 'p$n',
        clientId: 'p$n',
        conversationId: 'room',
        senderAddress: '@test:home.example',
        type: models.LoomMessageType.text,
        ciphertext: 'opaque',
        protocolVersion: 'test',
        createdOrder: n,
        createdAt: now,
        deliveryState: models.LoomDeliveryState.sent,
      ),
      text: LoomMessageContent(
        location: {
          'lat': 35.8,
          'lon': 50.9,
          'at': n,
          'session': 'trip',
          'until': 30000,
          'stopped': n == 2,
        },
      ).encode(),
      readable: true,
    );
    final first = point(1), last = point(2);
    expect(last.text, '📍');
    final merged = first.withContentOf(last);
    expect(merged.record.id, 'p1');
    expect(merged.content.location, last.content.location);
    expect(merged.content.location?['stopped'], true);
  });
}
