import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/src/components/loom_format.dart';

void main() {
  test('format just the selected RTL text and clear it again', () {
    const value = TextEditingValue(
      text: 'a سلام b',
      selection: TextSelection(baseOffset: 6, extentOffset: 2),
    );
    final bold = formatLoomSelection(value, '**');
    expect(bold.text, 'a **سلام** b');
    expect(bold.selection.extentOffset, 10);
    final inner = bold.copyWith(
      selection: const TextSelection(baseOffset: 4, extentOffset: 8),
    );
    expect(formatLoomSelection(inner, 'clear').text, value.text);
    expect(formatLoomSelection(bold, '__'), bold);
    expect(loomMarks.firstMatch(bold.text)?[2], 'سلام');
  });
}
