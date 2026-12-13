import 'dart:io';

import 'package:loom_design/loom_design.dart';
import 'package:loom_next/features/accounts/presentation/accounts_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

import 'widget_smoke_test.dart' show host;

class _AccountPaths extends PathProviderPlatform {
  _AccountPaths(this.supportPath);
  final String supportPath;

  @override
  Future<String?> getApplicationSupportPath() async => supportPath;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('empty legacy account list still offers Add account', (
    tester,
  ) async {
    final directory = (await tester.runAsync(
      () => Directory.systemTemp.createTemp('loom-account-switcher-'),
    ))!;
    final previousPaths = PathProviderPlatform.instance;
    PathProviderPlatform.instance = _AccountPaths(directory.path);
    addTearDown(() async {
      PathProviderPlatform.instance = previousPaths;
      await tester.runAsync(() => directory.delete(recursive: true));
    });

    var added = false;
    await tester.pumpWidget(
      host(
        LoomGlassScope(
          quality: LoomGlassQuality.disabled,
          child: LoomAccountsScreen(
            onSwitch: (_) async {},
            onAddAccount: () async {
              added = true;
            },
          ),
        ),
      ),
    );
    for (
      var attempt = 0;
      attempt < 10 && find.text('Add another account').evaluate().isEmpty;
      attempt++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await tester.pump();
    }

    expect(find.text('Add another account'), findsOneWidget);
    await tester.tap(find.text('Add another account'));
    await tester.pumpAndSettle();
    expect(added, isTrue);
    expect(tester.takeException(), isNull);
  });
}
