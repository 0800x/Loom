import 'dart:convert';
import 'dart:io';
import 'dart:ffi' show Abi;
import 'package:cryptography/cryptography.dart';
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

Uri? loomClientAsset(List<dynamic> releases, String version, Abi abi) {
  final suffix = switch (abi) {
    Abi.windowsX64 => 'windows-x64-installer.exe',
    Abi.macosArm64 => 'macos-arm64-adhoc.dmg',
    Abi.macosX64 => 'macos-x64-adhoc.dmg',
    Abi.linuxX64 => 'linux-x64.tar.gz',
    _ => null,
  };
  if (suffix == null ||
      !RegExp(r'^\d{1,6}\.\d{1,6}\.\d{1,6}$').hasMatch(version)) {
    return null;
  }
  final name = 'Loom-$version-$suffix';
  final pattern = RegExp(
    r'^(?:preview-|v)?' + RegExp.escape(version) + r'(?:-[a-f0-9]{12})?$',
  );
  for (final entry in releases.whereType<Map>()) {
    final tag = entry['tag_name'];
    final assets = entry['assets'];
    if (entry['draft'] == true ||
        tag is! String ||
        !pattern.hasMatch(tag) ||
        assets is! List) {
      continue;
    }
    if (assets.whereType<Map>().any(
      (asset) => asset['name'] == name && asset['state'] == 'uploaded',
    )) {
      return Uri.https(
        'github.com',
        '/0800x/Loom/releases/download/$tag/$name',
      );
    }
  }
  return null;
}

/// A newer Android-only hotfix must not mask a compatible desktop update.
/// Keep legacy tag parsing separate from the public update channel.
({String version, Uri url, Map asset})? newerDesktopRelease(
  Iterable<Object?> releases,
  String installed,
  Abi abi,
) {
  ({String version, Uri url, Map asset})? best;
  for (final entry in releases.whereType<Map>()) {
    if (entry['draft'] != false || entry['prerelease'] != false) continue;
    final version = newerLoomRelease([entry], best?.version ?? installed);
    if (version == null || entry['tag_name'] != 'v$version') continue;
    final url = loomClientAsset([entry], version, abi);
    if (url == null) continue;
    final asset = (entry['assets'] as List).whereType<Map>().singleWhere(
      (item) =>
          item['name'] == url.pathSegments.last && item['state'] == 'uploaded',
    );
    best = (version: version, url: url, asset: asset);
  }
  return best;
}

abstract final class LoomDesktopUpdates {
  static ({Uri url, int size, String digest})? _asset;
  static bool _downloading = false;

  static Future<bool> download(
    String version, {
    void Function(double)? progress,
  }) async {
    final asset = _asset;
    if (_downloading ||
        asset == null ||
        !asset.url.pathSegments.last.startsWith('Loom-$version-')) {
      return false;
    }
    _downloading = true;
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..userAgent = 'Loom-Update';
    Directory? temp;
    try {
      final dir = await getDownloadsDirectory();
      if (dir == null) return false;
      await dir.create(recursive: true);
      final name = asset.url.pathSegments.last;
      temp = await dir.createTemp('.loom-');
      final partial = File('${temp.path}/download.part');
      final response = await (await client.getUrl(
        asset.url,
      )).close().timeout(const Duration(seconds: 30));
      if (response.statusCode != 200 ||
          response.redirects.any((r) => r.location.scheme != 'https')) {
        return false;
      }
      final sha = Sha256().newHashSink();
      final stream = await partial.open(mode: FileMode.write);
      var received = 0, last = 0;
      try {
        await for (final bytes in response.timeout(
          const Duration(seconds: 30),
        )) {
          received += bytes.length;
          if (received > asset.size) return false;
          sha.add(bytes);
          await stream.writeFrom(bytes);
          if (received - last >= 524288) {
            progress?.call(received / asset.size);
            last = received;
          }
        }
      } finally {
        sha.close();
        await stream.close();
      }
      final digest = (await sha.hash()).bytes
          .map((b) => b.toRadixString(16).padLeft(2, '0'))
          .join();
      if (received != asset.size || digest != asset.digest) return false;
      var output = File('${dir.path}/$name');
      if (await output.exists()) {
        output = File(
          '${dir.path}/${DateTime.now().millisecondsSinceEpoch}-$name',
        );
      }
      await partial.rename(output.path);
      progress?.call(1);
      return true;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
      _downloading = false;
      try {
        await temp?.delete(recursive: true);
      } catch (_) {}
    }
  }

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
      final releases = jsonDecode(body) as List;
      final update = newerDesktopRelease(
        releases,
        loomReleaseVersion,
        Abi.current(),
      );
      if (update == null) return null;
      final size = update.asset['size'];
      final digest = update.asset['digest'];
      if (size is! int ||
          size < 1 ||
          size > 1024 * 1024 * 1024 ||
          digest is! String ||
          !RegExp(r'^sha256:[0-9a-f]{64}$').hasMatch(digest)) {
        throw const HttpException('Missing asset integrity metadata');
      }
      _asset = (url: update.url, size: size, digest: digest.substring(7));
      return update.version;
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
