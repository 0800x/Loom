import 'dart:ffi';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_next/app/release_check.dart';

void main() {
  test('updates only open exact official client assets for this ABI', () {
    final release = {
      'tag_name': 'preview-1.2.3-0123456789ab',
      'assets': [
        {
          'state': 'uploaded',
          'name': 'Loom-1.2.3-windows-x64-installer.exe',
          'browser_download_url': 'https://example.org',
        },
      ],
    };
    expect(
      loomClientAsset([release], '1.2.3', Abi.windowsX64).toString(),
      'https://github.com/0800x/Loom/releases/download/preview-1.2.3-0123456789ab/Loom-1.2.3-windows-x64-installer.exe',
    );
    expect(loomClientAsset([release], '1.2.3', Abi.macosArm64), isNull);
    expect(
      loomClientAsset(
        [
          {...release, 'draft': true},
        ],
        '1.2.3',
        Abi.windowsX64,
      ),
      isNull,
    );
  });

  test('compares published Loom alpha tags numerically and ignores drafts', () {
    const releases = [
      {'tag_name': 'preview-0.6.10-ae1438290012', 'prerelease': true},
      {'tag_name': 'v1.0.0', 'draft': true},
      {'tag_name': 'preview-0.6.9-ae1438290012'},
      {'tag_name': 'node-2.0.0'},
      {'tag_name': 'v9.0.0/redirect'},
    ];
    expect(newerLoomRelease(releases, '0.6.7+43'), '0.6.10');
    expect(newerLoomRelease(releases, '0.6.10'), isNull);
    expect(newerLoomRelease(releases, '0.7.0'), isNull);
  });

  test('desktop updates skip Android-only hotfixes and preview packages', () {
    Map<String, Object> release(String version, String suffix) => {
      'tag_name': 'v$version',
      'draft': false,
      'prerelease': false,
      'assets': [
        {'name': 'Loom-$version-$suffix', 'state': 'uploaded'},
      ],
    };
    const windows = 'windows-x64-installer.exe';
    final releases = [
      release('0.8.6', 'arm64-v8a.apk'),
      release('0.8.5', windows),
      release('0.8.4', windows),
      release('0.8.3', 'macos-arm64-adhoc.dmg'),
      {...release('0.8.7', windows), 'prerelease': true},
      {...release('0.8.8', windows), 'draft': true},
      {...release('0.8.9', windows), 'tag_name': 'preview-0.8.9-0123456789ab'},
      {...release('0.8.10', windows), 'assets': null},
    ];
    expect(
      newerDesktopRelease(releases.reversed, '0.8.2', Abi.windowsX64)?.version,
      '0.8.5',
    );
    final update = newerDesktopRelease(releases, '0.8.4+75', Abi.windowsX64);
    expect(update?.version, '0.8.5');
    expect(update?.url.pathSegments.last, 'Loom-0.8.5-$windows');
    expect(update?.asset['name'], update?.url.pathSegments.last);
    expect(
      newerDesktopRelease(releases.reversed, '0.8.5', Abi.windowsX64),
      isNull,
    );
    expect(
      newerDesktopRelease(releases, '0.8.2', Abi.macosArm64)?.version,
      '0.8.3',
    );
    expect(newerDesktopRelease(releases, '0.8.2', Abi.linuxX64), isNull);
  });
}
