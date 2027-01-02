import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_next/features/media/presentation/document_picker.dart';

void main() {
  testWidgets(
    'browse, search and select a real local document without opening Android Files',
    (tester) async {
      final root = await tester.runAsync(() async {
        final dir = await Directory.systemTemp.createTemp('loom-files-');
        final folder = await Directory('${dir.path}/Download').create();
        await File('${folder.path}/گزارش.pdf').writeAsString('sample');
        await File('${folder.path}/other.txt').writeAsString('other');
        await File('${folder.path}/.hidden').writeAsString('private');
        return dir;
      });
      addTearDown(() async {
        await root!.delete(recursive: true);
      });
      const channel = MethodChannel('loom/documents');
      final calls = <String>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
            calls.add(call.method);
            return call.method == 'root' ? root!.path : false;
          });
      String? selected;
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                selected = await Navigator.push<String>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const LoomDocumentPicker(limit: 100),
                  ),
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      );
      Future<void> waitFor(String label) async {
        for (var i = 0; i < 80 && find.text(label).evaluate().isEmpty; i++) {
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 25)),
          );
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(find.text(label), findsOneWidget);
        await tester.pumpAndSettle();
      }

      await tester.tap(find.text('Open'));
      await tester.pump();
      await waitFor('Download');
      await tester.tap(find.text('Download'));
      await waitFor('گزارش.pdf');
      expect(find.text('.hidden'), findsNothing);
      expect(find.text('other.txt'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'گزارش');
      await tester.pump();
      expect(find.text('other.txt'), findsNothing);
      await tester.tap(find.text('گزارش.pdf'));
      await waitFor('Open');
      expect(selected, '${root!.path}/Download/گزارش.pdf');
      expect(calls, ['available', 'root']);
    },
  );
}
