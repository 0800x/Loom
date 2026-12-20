import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_next/features/media/application/media_batch_controller.dart';

void main() {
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
