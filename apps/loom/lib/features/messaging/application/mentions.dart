/// A detected or in-progress `@mention` inside composer/message text.
class LoomMention {
  const LoomMention({
    required this.start,
    required this.end,
    required this.token,
  });

  /// Index of the leading `@`.
  final int start;

  /// One past the last token character.
  final int end;

  /// The token without the leading `@` (may include a `:server` part).
  final String token;
}

final RegExp _mentionToken = RegExp(r'[A-Za-z0-9_.:-]');
final RegExp _wordish = RegExp(r'[A-Za-z0-9_]');

/// Every `@mention` token in [text], left to right. An `@` directly after a
/// word character (as in `bob@example.com`) is an address, not a mention.
List<LoomMention> loomDetectMentions(String text) {
  final mentions = <LoomMention>[];
  final pattern = RegExp(r'(?<![\w])@([A-Za-z0-9][A-Za-z0-9_.:-]*)');
  for (final match in pattern.allMatches(text)) {
    mentions.add(
      LoomMention(start: match.start, end: match.end, token: match.group(1)!),
    );
  }
  return mentions;
}

/// The mention being typed immediately to the left of [caret], if the caret
/// sits inside an `@token` that has not been closed by a space.
LoomMention? loomActiveMention(String text, int caret) {
  if (caret < 0 || caret > text.length) return null;
  var index = caret;
  while (index > 0) {
    final char = text[index - 1];
    if (char == '@') {
      if (index - 1 > 0 && _wordish.hasMatch(text[index - 2])) return null;
      return LoomMention(
        start: index - 1,
        end: caret,
        token: text.substring(index, caret),
      );
    }
    if (!_mentionToken.hasMatch(char)) return null;
    index--;
  }
  return null;
}
