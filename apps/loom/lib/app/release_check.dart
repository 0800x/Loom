import 'dart:convert';
import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'release_metadata.dart';

/// Only accepts Loom version tags. Remote descriptions and download URLs
/// are never used as instructions or navigation targets.
String? newerLoomRelease(Iterable<Object?> releases, String installed) {
  final pattern = RegExp(
    r'^(?:preview-|v)?([0-9]{1,6}\.[0-9]{1,6}\.[0-9]{1,6})(?:-[a-f0-9]{12})?$',
  );
  int rank(String value) =>
      value.split('.').map(int.parse).fold<int>(0, (n, x) => n * 1000000 + x);
  var best = rank(installed.split('+').first);
  String? found;
  for (final entry in releases) {
    if (entry is! Map || entry['draft'] == true) continue;
    final tag = entry['tag_name'];
    if (tag is! String) continue;
    final match = pattern.firstMatch(tag);
    if (match == null) continue;
    final version = match.group(1)!;
    final next = rank(version);
    if (next > best) {
      best = next;
      found = version;
    }
  }
  return found;
}

abstract final class LoomDesktopUpdates {
  static Future<File> _file(String name) async {
    final dir = await getApplicationSupportDirectory();
    return File('${dir.path}/loom-update-$name');
  }

  static Future<bool> enabled() async =>
      (await _file('github-opt-in')).exists();
  static Future<void> setEnabled(bool value) async {
    final file = await _file('github-opt-in');
    if (value) {
      await file.writeAsString('enabled', flush: true);
    } else if (await file.exists()) {
      await file.delete();
    }
  }

  static Future<String?> check() async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8)
      ..userAgent = 'Loom-Update';
    try {
      final request = await client.getUrl(
        Uri.https('api.github.com', '/repos/0800x/Loom/releases', {
          'per_page': '30',
        }),
      );
      request.followRedirects = false;
      final response = await request.close().timeout(
        const Duration(seconds: 12),
      );
      if (response.statusCode != 200) {
        throw const HttpException('Releases unavailable');
      }
      final body = await utf8.decoder
          .bind(response)
          .join()
          .timeout(const Duration(seconds: 15));
      return newerLoomRelease(jsonDecode(body) as List, loomReleaseVersion);
    } finally {
      client.close(force: true);
    }
  }

  static Future<String?> automatic() async {
    if (Platform.isAndroid || !await enabled()) return null;
    final last = await _file('last');
    if (await last.exists() &&
        DateTime.now().difference(await last.lastModified()).inHours < 12) {
      return null;
    }
    final version = await check();
    if (!await enabled()) return null;
    final announced = await _file('announced');
    await last.writeAsString(loomReleaseVersion);
    if (version == null ||
        (await announced.exists() &&
            await announced.readAsString() == version)) {
      return null;
    }
    await announced.writeAsString(version);
    return version;
  }
}
