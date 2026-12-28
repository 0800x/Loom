import 'package:flutter_test/flutter_test.dart';
import 'package:logging/logging.dart';
import 'package:loom_next/features/groups/application/group_call_media.dart';

void main() {
  test(
    'first and repeated media joins can silence LiveKit with default logging',
    () {
      final before = hierarchicalLoggingEnabled;
      addTearDown(() {
        hierarchicalLoggingEnabled = before;
      });
      hierarchicalLoggingEnabled = false;
      final root = Logger.root.level;
      configureGroupMediaLogging();
      configureGroupMediaLogging();
      expect(Logger('livekit').level, Level.OFF);
      expect(Logger.root.level, root);
    },
  );
}
