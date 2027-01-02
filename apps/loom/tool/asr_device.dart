// Isolated debug target for a disposable emulator. Only fixture results are checked.
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:loom_next/features/messaging/application/encrypted_media.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MaterialApp(home: Scaffold(body: Text('Offline speech test'))));
  const engine = MethodChannel('loom/tinyasr');
  try {
    final root = (await getApplicationSupportDirectory()).path;
    const documents = MethodChannel('loom/documents');
    if (await documents.invokeMethod<bool>('available') != true) {
      throw StateError('Expected Android share intent');
    }
    final path = await documents.invokeMethod<String>('import', 1024 * 1024);
    if (path == null) throw StateError('Share import failed');
    final file = File(path);
    try {
      final original = await File('$root/fa.m4a').readAsBytes();
      final bytes = await file.readAsBytes();
      if (!listEquals(bytes, original) ||
          await documents.invokeMethod<bool>('available') != false) {
        throw StateError('Imported attachment mismatch or duplicate');
      }
      final sealed = await LoomEncryptedMedia.encrypt(bytes);
      final clear = await LoomEncryptedMedia.decrypt(
        sealed.bytes,
        sealed.key,
        original.length,
      );
      if (!listEquals(clear, original)) throw StateError('Attachment mismatch');
      debugPrint(
        'ASR_DEVICE Android share import and attachment round trip OK',
      );
    } finally {
      await file.delete();
    }
    Future<String?> recognize(int id, String lang, String name) async {
      final bytes = await File('$root/$name').readAsBytes();
      final watch = Stopwatch()..start();
      final result = await engine
          .invokeMethod<String>('open', {
            'lang': lang,
            'clipId': id,
            'clip': bytes,
          })
          .timeout(const Duration(seconds: 75));
      debugPrint(
        'ASR_DEVICE $name completed in ${watch.elapsedMilliseconds} ms',
      );
      return result;
    }

    for (final lang in ['fa', 'en']) {
      final text = await recognize(1, lang, '$lang.m4a');
      final expected = lang == 'fa'
          ? RegExp('سلام')
          : RegExp('one|two|three|123', caseSensitive: false);
      if (text == null || !expected.hasMatch(text)) {
        throw StateError('Unexpected $lang transcript');
      }
      debugPrint('ASR_DEVICE recognized $lang');
    }
    final recorder = AudioRecorder();
    try {
      if (!await recorder.hasPermission()) {
        throw StateError('Microphone denied');
      }
      final path = '$root/mic.m4a';
      await recorder.start(
        const RecordConfig(
          encoder: AudioEncoder.aacLc,
          sampleRate: 44100,
          bitRate: 64000,
          numChannels: 1,
        ),
        path: path,
      );
      await Future<void>.delayed(const Duration(seconds: 3));
      if (await recorder.stop() != path || await File(path).length() < 128) {
        throw StateError('Missing audio');
      }
      await recognize(2, 'fa', 'mic.m4a');
      debugPrint('ASR_DEVICE microphone AAC decoded');
    } finally {
      await recorder.dispose();
    }
    final pending = engine.invokeMethod<String>('open', {
      'clipId': 3,
      'lang': 'fa',
      'clip': await File('$root/fa.m4a').readAsBytes(),
    });
    final cancelled = engine.invokeMethod<void>('cancelClip', 3);
    try {
      await pending;
      throw StateError('Cancellation ignored');
    } on PlatformException catch (e) {
      if (e.details != 'cancelled') rethrow;
    }
    await cancelled;
    debugPrint('ASR_DEVICE PASS');
  } on PlatformException catch (e) {
    debugPrint('ASR_DEVICE FAIL ${e.code} ${e.details}');
  } catch (e) {
    debugPrint('ASR_DEVICE FAIL $e');
  } finally {
    await engine.invokeMethod<void>('cancel');
  }
}
