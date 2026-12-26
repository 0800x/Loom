import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/loom_design.dart';

/// The chat redesign ships on Loom's own icon catalog: every glyph comes
/// from the Amicons-backed [LoomIcons] surface instead of Flutter's Material
/// or Cupertino sets, so iconography stays original and consistent. These
/// tests pin that contract for the chat surfaces.

Directory get _chatSources => Directory('lib/features/home/presentation');

File get _catalog => File('../../packages/loom_design/lib/src/loom_icons.dart');

List<File> _chatDartFiles() => _chatSources
    .listSync()
    .whereType<File>()
    .where((file) => file.path.endsWith('.dart'))
    .toList();

void main() {
  test('chat sources reference only the Loom icon catalog', () {
    final files = _chatDartFiles();
    expect(files, isNotEmpty);
    final materialOrCupertino = RegExp(r'(?<![\w])(Icons|CupertinoIcons)\.');
    final offenders = files
        .where((file) => materialOrCupertino.hasMatch(file.readAsStringSync()))
        .map((file) => file.path)
        .toList();
    expect(
      offenders,
      isEmpty,
      reason:
          'Chat UI must use LoomIcons, not Material/Cupertino icons: '
          '$offenders',
    );
  });

  test('every LoomIcons name used by chat exists in the catalog', () {
    final catalog = _catalog.readAsStringSync();
    final declared = RegExp(
      r'static const IconData ([a-z0-9_]+)',
    ).allMatches(catalog).map((match) => match.group(1)!).toSet();
    expect(declared, isNotEmpty);
    final reference = RegExp(r'LoomIcons\.([a-z0-9_]+)');
    final missing = <String>{};
    for (final file in _chatDartFiles()) {
      for (final match in reference.allMatches(file.readAsStringSync())) {
        final name = match.group(1)!;
        if (!declared.contains(name)) missing.add('${file.path}: $name');
      }
    }
    expect(missing, isEmpty, reason: 'Unknown catalog icons: $missing');
  });

  test('the catalog itself is sourced only from Amicons glyphs', () {
    final catalog = _catalog.readAsStringSync();
    final rightHandSides = {
      for (final match in RegExp(
        r'static const IconData ([a-z0-9_]+)\s*=\s*([^;]+);',
      ).allMatches(catalog))
        match.group(1)!: match.group(2)!.trim(),
    };
    expect(rightHandSides, isNotEmpty);
    // Entries may alias another catalog name, but every chain must end on an
    // Amicons glyph — never a Material/Cupertino/raw IconData literal.
    String resolve(String rhs, int depth) {
      expect(depth, lessThan(8), reason: 'icon alias cycle around $rhs');
      if (rhs.startsWith('Amicons.')) return rhs;
      final target = rightHandSides[rhs];
      if (target != null) return resolve(target, depth + 1);
      return rhs;
    }

    final foreign = rightHandSides.entries
        .where((entry) => !resolve(entry.value, 0).startsWith('Amicons.'))
        .map((entry) => '${entry.key} = ${entry.value}')
        .toList();
    expect(
      foreign,
      isEmpty,
      reason: 'LoomIcons entries must wrap Amicons glyphs: $foreign',
    );
  });

  testWidgets('core chat icons render from the catalog', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Row(
            children: [
              Icon(LoomIcons.send_rounded),
              Icon(LoomIcons.attachment),
              Icon(LoomIcons.search_rounded),
              Icon(LoomIcons.mic_rounded),
              Icon(LoomIcons.call_outlined),
              Icon(LoomIcons.reply_rounded),
            ],
          ),
        ),
      ),
    );
    expect(find.byIcon(LoomIcons.send_rounded), findsOneWidget);
    expect(find.byIcon(LoomIcons.attachment), findsOneWidget);
    expect(find.byIcon(LoomIcons.search_rounded), findsOneWidget);
    expect(find.byIcon(LoomIcons.mic_rounded), findsOneWidget);
    expect(find.byIcon(LoomIcons.call_outlined), findsOneWidget);
    expect(find.byIcon(LoomIcons.reply_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
