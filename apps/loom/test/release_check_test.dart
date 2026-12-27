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
}
