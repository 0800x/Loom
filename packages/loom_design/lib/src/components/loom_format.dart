import 'package:flutter/material.dart';

// Shared with Loom Web. Legacy clients receive legible plain text.
final loomMarks = RegExp(
  r'(\*\*|__|\+\+|~~|\|\||``|>>|\^\^)([\s\S]+?)\1|\[([^\]\n]+)\]\((https?://[^\s()]+)\)',
);
const loomFormats = <String, String>{
  '>>': 'Quote',
  '||': 'Spoiler',
  '**': 'Bold',
  '__': 'Italic',
  '++': 'Underline',
  '~~': 'Strikethrough',
  '``': 'Monospace',
  '^^': 'Code block',
  'link': 'Link',
  'clear': 'Clear formatting',
};

TextEditingValue formatLoomSelection(
  TextEditingValue value,
  String mark, {
  String? url,
}) {
  final range = value.selection;
  if (!range.isValid || range.isCollapsed || range.end > value.text.length) {
    return value;
  }
  final selected = range.textInside(value.text);
  final clean = selected.replaceAllMapped(loomMarks, (m) => m[2] ?? m[3]!);
  var left = range.start, right = range.end;
  final prefix = range.textBefore(value.text),
      suffix = range.textAfter(value.text);
  final wrapped = prefix.length >= 2 ? prefix.substring(prefix.length - 2) : '';
  if (wrapped.length == 2 &&
      loomFormats.containsKey(wrapped) &&
      suffix.startsWith(wrapped)) {
    left -= 2;
    right += 2;
    if (mark == wrapped) mark = 'clear';
  }
  final replacement = mark == 'clear'
      ? clean
      : mark == 'link'
          ? '[$clean]($url)'
          : '$mark$clean$mark';
  return TextEditingValue(
    text: value.text.replaceRange(left, right, replacement),
    selection: TextSelection.collapsed(offset: left + replacement.length),
  );
}

Widget loomFormatMenu(
  BuildContext context,
  EditableTextState editable,
  TextEditingController controller,
) {
  final value = controller.value;
  if (!value.selection.isValid || value.selection.isCollapsed) {
    return AdaptiveTextSelectionToolbar.editableText(
      editableTextState: editable,
    );
  }
  Future<void> apply(String mark) async {
    editable.hideToolbar();
    String? url;
    if (mark == 'link') {
      var address = '';
      url = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Link'),
          content: TextField(
            autofocus: true,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(hintText: 'https://'),
            onChanged: (v) => address = v.trim(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(MaterialLocalizations.of(ctx).cancelButtonLabel),
            ),
            TextButton(
              onPressed: () {
                final uri = Uri.tryParse(address);
                if (uri != null &&
                    ['http', 'https'].contains(uri.scheme) &&
                    uri.host.isNotEmpty &&
                    uri.userInfo.isEmpty &&
                    !RegExp(r'[\s()]').hasMatch(address)) {
                  Navigator.pop(ctx, address);
                }
              },
              child: Text(MaterialLocalizations.of(ctx).okButtonLabel),
            ),
          ],
        ),
      );
      if (url == null || !editable.mounted || controller.text != value.text) {
        return;
      }
    }
    controller.value = formatLoomSelection(value, mark, url: url);
  }

  const glyphs = ['❞', '░', 'B', 'I', 'U', 'S', 'M', '{ }', '↗', 'Tx'];
  return AdaptiveTextSelectionToolbar(
    anchors: editable.contextMenuAnchors,
    children: [
      for (final (i, entry) in loomFormats.entries.indexed)
        TextButton(
          style: TextButton.styleFrom(
            minimumSize: const Size(36, 44),
            padding: const EdgeInsets.symmetric(horizontal: 6),
          ),
          onPressed: () => apply(entry.key),
          child: Tooltip(
            message: entry.value,
            child: Text(
              glyphs[i],
              style: TextStyle(
                fontSize: 17,
                fontWeight: i == 2 ? FontWeight.w900 : FontWeight.w500,
                fontStyle: i == 3 ? FontStyle.italic : FontStyle.normal,
                decoration: i == 4
                    ? TextDecoration.underline
                    : i == 5
                        ? TextDecoration.lineThrough
                        : null,
              ),
            ),
          ),
        ),
      ...AdaptiveTextSelectionToolbar.getAdaptiveButtons(
        context,
        editable.contextMenuButtonItems,
      ),
    ],
  );
}
