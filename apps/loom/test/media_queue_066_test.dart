import 'dart:async';
import 'dart:convert';
import 'package:image/image.dart' as img;
import 'package:loom_next/features/messaging/application/media_preparation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_next/features/media/application/media_batch_controller.dart';

void main() {
  testWidgets('Media covers retain colour and reject malformed input', (
    tester,
  ) async {
    await tester.runAsync(() async {
      final source = img.Image(width: 100, height: 50);
      img.fill(source, color: img.ColorRgb8(255, 0, 0));
      final encoded = await LoomMediaPreparation.cover(img.encodePng(source));
      expect(encoded, hasLength(2732));
      final preview = img.decodePng(
        LoomMediaPreparation.unpackCover(encoded)!,
      )!;
      expect([preview.width, preview.height], [32, 32]);
      expect(preview.getPixel(7, 7).r, 255);
      expect(
        LoomMediaPreparation.unpackCover(base64Encode(List.filled(2049, 0))),
        isNull,
      );
      expect(LoomMediaPreparation.unpackCover('!' * 2732), isNull);
      expect(LoomMediaPreparation.unpackCover(null), isNull);
    });
  });
  test(
    'pending items are visible synchronously and retries skip published media',
    () async {
      final batch = MediaBatchController<String>();
      addTearDown(batch.dispose);
      final gate = Completer<bool>();
      batch.toggle('a', 'first');
      batch.toggle('b', 'second');
      final result = batch.send(
        (item, caption) async => item == 'first' ? await gate.future : false,
        authorized: () => true,
      );
      expect(batch.sending, isTrue);
      expect(batch.pending.keys, ['a', 'b']);
      gate.complete(true);
      await result;
      expect(batch.pending.keys, ['b']);
      expect(batch.error, isNotNull);
      await batch.send((item, caption) async {
        expect(item, 'second');
        expect(caption, isFalse);
        return true;
      }, authorized: () => true);
      expect(batch.pending, isEmpty);
      batch.toggle('c', 'new');
      await batch.send(
        (item, caption) async => caption,
        authorized: () => true,
      );
      expect(batch.pending, isEmpty);
    },
  );
}
