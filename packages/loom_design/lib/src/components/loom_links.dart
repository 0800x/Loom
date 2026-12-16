/// Launchable links plus tappable @mention tokens (`@alice`,
/// `@alice:home.example`).
///
/// Mentions map to `loom-mention:` URIs whose percent-encoded path carries the
/// raw token (e.g. `loom-mention:%40alice%3Ahome.example`), so consumers can
/// tell mentions apart from HTTP(S) links before launching anything.
/// Results are sorted by position and never overlap.
List<({int start, int end, Uri uri})> loomDetectLinks(String text) {
  final found = <({int start, int end, Uri uri})>[];
  final pattern = RegExp(
    r'(?:https?://|www\.)[^\s<>\u200c]+|(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]*[a-zA-Z0-9])?\.)+[a-zA-Z]{2,24}(?:/[^\s<>\u200c]*)?',
    caseSensitive: false,
  );
  for (final match in pattern.allMatches(text)) {
    if (match.start > 0 &&
        RegExp(r'[\w@:/.-]').hasMatch(text[match.start - 1])) {
      continue;
    }
    var value = match.group(0)!;
    value = value.replaceFirst(RegExp(r'[.,!?;:،؛؟]+$'), '');
    while (value.endsWith(')') &&
        ')'.allMatches(value).length > '('.allMatches(value).length) {
      value = value.substring(0, value.length - 1);
    }
    while (value.endsWith(']') || value.endsWith('}')) {
      value = value.substring(0, value.length - 1);
    }
    final uri = Uri.tryParse(value.contains('://') ? value : 'https://$value');
    if (uri == null ||
        !['http', 'https'].contains(uri.scheme.toLowerCase()) ||
        uri.host.isEmpty ||
        uri.userInfo.isNotEmpty) {
      continue;
    }
    found.add((start: match.start, end: match.start + value.length, uri: uri));
  }

  // Full (`@name:host`) and bare (`@name`) mentions. The bare alternative
  // stops at a dot so address-shaped text (`@ali.com`) is never half-tapped.
  final mentionPattern = RegExp(
    r'(?<![\w@])@(?:[A-Za-z0-9_][A-Za-z0-9_.-]*:[A-Za-z0-9.-]+|[A-Za-z0-9_][A-Za-z0-9_-]*)(?![A-Za-z0-9_.-])',
  );
  for (final match in mentionPattern.allMatches(text)) {
    final value = match.group(0)!.replaceFirst(RegExp(r'[.,!?;:،؛؟]+$'), '');
    if (value.isEmpty || value == '@') continue;
    found.add((
      start: match.start,
      end: match.start + value.length,
      uri: Uri(scheme: 'loom-mention', path: Uri.encodeComponent(value)),
    ));
  }

  found.sort((a, b) => a.start.compareTo(b.start));
  final links = <({int start, int end, Uri uri})>[];
  for (final link in found) {
    if (links.isNotEmpty && link.start < links.last.end) {
      continue;
    }
    links.add(link);
  }
  return links;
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
