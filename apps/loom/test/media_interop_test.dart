import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:loom_next/features/messaging/application/encrypted_media.dart';
import 'package:loom_next/features/messaging/application/message_content.dart';

void main() {
  test(
    'independent encrypted fixture accepts both deployed key encodings',
    () async {
      final fixture =
          jsonDecode(
                File(
                  '../../services/loom_server/web/test/fixtures/media-interop.json',
                ).readAsStringSync(),
              )
              as Map<String, dynamic>;
      final encrypted = base64Url.decode(fixture['encrypted'] as String);
      final clear = base64Url.decode(fixture['clear'] as String);
      for (final name in ['paddedKey', 'unpaddedKey']) {
        expect(
          await LoomEncryptedMedia.decrypt(
            encrypted,
            fixture[name] as String,
            clear.length,
          ),
          clear,
        );
      }
      final sealed = await LoomEncryptedMedia.encrypt(clear);
      expect(sealed.key, matches(RegExp(r'^[A-Za-z0-9_-]{43}=$')));
      final tampered = Uint8List.fromList(encrypted)
        ..[encrypted.length - 1] ^= 1;
      await expectLater(
        LoomEncryptedMedia.decrypt(
          tampered,
          fixture['paddedKey'] as String,
          clear.length,
        ),
        throwsA(anything),
      );
    },
  );

  test('old Web voice and video descriptors remain readable', () {
    final media = <String, Object?>{
      'kind': 'audio',
      'url': 'https://node.example:8443/api/v1/attachments/att_${'a' * 64}',
      'key': 'A' * 43,
      'bytes': 16,
      'waveform': List<double>.filled(100, 0.5),
    };
    LoomMessageContent decode(Map<String, Object?> attachment) =>
        LoomMessageContent.decode(
          LoomMessageContent(text: '', attachment: attachment).encode(),
        );
    expect(decode(media).attachment!['waveform'], hasLength(100));
    expect(
      () => decode({...media, 'waveform': List<double>.filled(101, 0.5)}),
      throwsFormatException,
    );
    for (final kind in ['video', 'video_note']) {
      expect(
        decode({
          ...media,
          'kind': kind,
          'mime': 'video/webm',
        }).attachment!['mime'],
        'video/webm',
      );
      expect(
        decode({
          ...media,
          'kind': kind,
          'videoMime': 'video/webm',
        }).attachment!['videoMime'],
        'video/webm',
      );
    }
    expect(
      () => decode({...media, 'kind': 'video', 'mime': 'text/html'}),
      throwsFormatException,
    );
    expect(
      LoomMessageContent.decode(
        LoomMessageContent(text: '', location: {'lat': 35, 'lon': 50}).encode(),
      ).location,
      isNotNull,
    );
  });
}
