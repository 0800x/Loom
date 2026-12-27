import 'dart:io';
import 'package:flutter/services.dart';

/// Process-local byte totals only. Never persist addresses or file names.
class LoomTraffic {
  static final since = DateTime.now();
  static final totals = <(String, String), ({int sent, int received})>{};
  static Future<void> record(
    Object? kind,
    bool music,
    int bytes, {
    required bool sent,
  }) async {
    if (bytes <= 0) return;
    final category = switch (kind) {
      'image' => 'photo',
      'video' || 'video_note' => 'video',
      'audio' => music ? 'music' : 'voice',
      _ => 'file',
    };
    var network = 'other';
    if (Platform.isAndroid) {
      try {
        network =
            await const MethodChannel(
              'loom/releases',
            ).invokeMethod<String>('networkClass') ??
            network;
      } catch (_) {}
    }
    final id = (network, category);
    final old = totals[id] ?? (sent: 0, received: 0);
    totals[id] = (
      sent: old.sent + (sent ? bytes : 0),
      received: old.received + (sent ? 0 : bytes),
    );
  }
}
