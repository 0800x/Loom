import 'package:flutter_test/flutter_test.dart';
import 'package:loom_next/app/release_check.dart';

void main() {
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
