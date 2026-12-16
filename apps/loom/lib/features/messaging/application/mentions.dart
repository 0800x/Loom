import 'package:loom_protocol/loom_protocol.dart';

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

/// Best-effort address behind a tapped @mention: an exact `@name:host` token
/// normalizes directly, bare names prefer any already-known address with that
/// username (current chat, group roster, conversation list, own address) and
/// otherwise resolve on the signed-in Home Node. Returns null when the token
/// cannot be a valid Loom address.
String? loomResolveMentionAddress(
  String token, {
  required Iterable<String?> knownAddresses,
  required String homeNode,
}) {
  final raw = token.trim();
  if (raw.isEmpty) return null;
  final candidate = raw.startsWith('@') ? raw : '@$raw';
  final bare = !candidate.substring(1).contains(':');
  if (!bare) {
    try {
      return LoomAddress.normalizeInput(
        candidate,
        homeNode: homeNode,
      ).canonical;
    } on FormatException {
      return null;
    }
  }
  final username = candidate.substring(1).toLowerCase();
  for (final address in knownAddresses) {
    if (address == null || address.isEmpty) continue;
    final normalized = address.startsWith('@') ? address : '@$address';
    if (normalized.substring(1).split(':').first.toLowerCase() == username) {
      return normalized;
    }
  }
  try {
    // normalizeInput treats a leading '@' as the canonical form and demands a
    // host separator; bare mentions resolve as plain usernames instead.
    return LoomAddress.normalizeInput(
      candidate.substring(1),
      homeNode: homeNode,
    ).canonical;
  } on FormatException {
    return null;
  }
}

/// Temporary diagnostic sink for the mention tap chain. Wired probes append
/// here so widget tests can read the events back through a failure reason.
/// Remove together with the probe call sites once the chain is verified.
class LoomMentionProbe {
  LoomMentionProbe._();

  /// Events captured since the last [clear].
  static final events = <String>[];

  /// Records one chain event.
  static void log(String event) => events.add(event);

  /// Empties the event list.
  static void clear() => events.clear();
}
