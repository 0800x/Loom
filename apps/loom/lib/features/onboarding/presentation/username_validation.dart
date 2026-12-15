/// UI-only inspection of the create-identity username.
///
/// This mirrors the registration pattern `^[a-z0-9_][a-z0-9_.-]{2,31}$`
/// (3–32 characters) but returns *which* rule failed so the form can show
/// one specific, friendly message at a time. It never normalizes, trims or
/// rewrites what the user typed, and it does not touch identity creation,
/// key generation or registration logic.
enum LoomUsernameIssue {
  /// Nothing typed yet; the field stays silent until the user interacts.
  none,

  /// The field is empty when the form is explicitly validated.
  empty,

  /// Fewer than 3 characters.
  tooShort,

  /// More than 32 characters.
  tooLong,

  /// The first character is not a lowercase letter, number or underscore.
  badStart,

  /// Valid length and start, but the rest contains forbidden characters
  /// (uppercase letters, spaces, Persian characters, and so on).
  badCharacters,
}

/// Returns the first (most specific) problem with [value], or
/// [LoomUsernameIssue.none] when it matches the registration pattern.
///
/// Order matters for feedback quality: an empty field reports [empty], then
/// length problems, then the leading character, then forbidden characters —
/// so the user always sees one stable message instead of a flickering mix.
LoomUsernameIssue inspectLoomUsername(String value) {
  if (value.isEmpty) return LoomUsernameIssue.empty;
  if (value.length < 3) return LoomUsernameIssue.tooShort;
  if (value.length > 32) return LoomUsernameIssue.tooLong;
  if (!RegExp(r'^[a-z0-9_]').hasMatch(value)) return LoomUsernameIssue.badStart;
  if (!RegExp(r'^[a-z0-9_][a-z0-9_.-]{2,31}$').hasMatch(value)) {
    return LoomUsernameIssue.badCharacters;
  }
  return LoomUsernameIssue.none;
}
