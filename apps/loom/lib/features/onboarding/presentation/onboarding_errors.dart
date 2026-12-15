import 'package:flutter/widgets.dart';

import '../../../app/loom_strings.dart';

/// Consistent, human wording for registration and sign-in failures.
///
/// Protocol errors arrive either as short snake_case codes (for example
/// `username_taken`) or as sentences. Raw codes must never reach the user,
/// so known codes map to specific guidance and unknown codes fall back to a
/// friendly generic message instead of leaking the token.
String loomOnboardingErrorText(BuildContext context, String message) {
  final trimmed = message.trim();
  final singleLine = trimmed.replaceAll(RegExp(r'[\r\n]+'), ' ').trim();
  return switch (singleLine) {
    'username_taken' || 'identity_already_registered' => tr(
      context,
      'That username is already taken. Choose another one.',
      'این نام کاربری قبلاً گرفته شده است. نام دیگری انتخاب کنید.',
    ),
    'invalid_username' => tr(
      context,
      'That username is not allowed. Use 3–32 English letters, numbers, _ . or -.',
      'این نام کاربری مجاز نیست. ۳ تا ۳۲ حرف یا عدد انگلیسی، _ . یا - وارد کنید.',
    ),
    'invalid_credentials' => tr(
      context,
      'The username or password is incorrect.',
      'نام کاربری یا رمز عبور نادرست است.',
    ),
    'invalid_password' => tr(
      context,
      'That password is not accepted. Use 12–256 characters.',
      'این گذرواژه پذیرفته نمی‌شود. ۱۲ تا ۲۵۶ نویسه وارد کنید.',
    ),
    'invalid_display_name' => tr(
      context,
      'That display name is not allowed. Use 1–80 characters.',
      'این نام نمایشی مجاز نیست. ۱ تا ۸۰ نویسه وارد کنید.',
    ),
    _ when _looksLikeRawErrorCode(singleLine) => tr(
      context,
      'Something went wrong. Please try again.',
      'مشکلی پیش آمد. دوباره تلاش کنید.',
    ),
    _ => singleLine,
  };
}

/// snake_case protocol tokens such as `device_link_expired` — always a code,
/// never a sentence (sentences contain spaces or uppercase letters).
bool _looksLikeRawErrorCode(String message) =>
    RegExp(r'^[a-z][a-z0-9_]*(_[a-z0-9_]+)+$').hasMatch(message);
