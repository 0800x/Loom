import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'release_metadata.dart';

enum LoomFault {
  framework,
  asynchronous,
  document,
  history,
  attachment,
  sync,
  localRefresh,
  mediaStartup,
}

/// Deliberately never receives messages, exceptions, stack frames, or IDs.
abstract final class LoomDiagnostics {
  static const _channel = MethodChannel('loom/health');
  static final _counts = <LoomFault, int>{};
  static void count(LoomFault fault) {
    final n = (_counts[fault] ?? 0) + 1;
    _counts[fault] = n;
    if (Platform.isAndroid && (n == 1 || n % 20 == 0)) {
      unawaited(_record(fault));
    }
  }

  static Future<void> _record(LoomFault fault) async {
    try {
      await _channel.invokeMethod<void>('fault', fault.index);
    } catch (_) {}
  }

  static void install() {
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      count(LoomFault.framework);
      if (!kReleaseMode) previous?.call(details);
    };
    final old = PlatformDispatcher.instance.onError;
    PlatformDispatcher.instance.onError = (error, stack) {
      count(LoomFault.asynchronous);
      return old?.call(error, stack) ?? false;
    };
  }

  static Future<String> report() async {
    final data = <String, Object>{
      'release': loomReleaseVersion,
      'platform': Platform.operatingSystem,
      'session': {
        for (final item in _counts.entries) item.key.name: item.value,
      },
    };
    if (Platform.isAndroid) {
      try {
        final native =
            await _channel.invokeMapMethod<String, int>('report') ?? {};
        for (final key in ['sdk', 'exitReason', 'lowRam', 'abi', 'lastFault']) {
          final value = native[key];
          if (value != null) data[key] = value;
        }
      } catch (_) {}
    }
    return const JsonEncoder.withIndent('  ').convert(data);
  }
}
