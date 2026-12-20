# Loom 0.6.9 Alpha · Android build 46

For Android phones including the Redmi Note 11, choose **Loom-0.6.9-arm64-v8a.apk**. Install over the previous version and keep app data. Back up recovery material first. A recovery phrase alone cannot restore chat history.

## What to test

- Open several chats on a Redmi Note 11 running Android 13. The Android renderer changed after reports of native crashes.
- Exchange plain text on two phones. Confirm receipt on the other phone, then repeat after reconnecting and restarting. The client now tries the Home Node before offline fallback and retries queued sends on reconnect.
- Try horizontal attachment scrolling, ordered photo selection, editing and sending. Check the compact location card, live sharing controls, contact shortcuts, PIN keypad and Settings navigation.

**Known issues under investigation** include crashes on Redmi and messages staying queued despite visible last seen. Physical confirmation is pending. If delivery stalls, wait 30 seconds. After a crash, reopen Loom. Copy only the sanitized report from Settings → About Loom. Keep messages, account identifiers and recovery material private.

برای تست روی دو گوشی، بدون حذف داده‌ها آپدیت کنید. رفع کرش Redmi و تحویل پیام‌های مانده در صف هنوز روی گوشی واقعی تأیید نشده. در صورت تکرار، فقط گزارش تشخیصی «تنظیمات ← دربارهٔ لوم» را ارسال کنید.

## Packages

Android APKs use the existing signing certificate. Windows and Linux builds are unsigned. macOS builds are signed ad hoc and are not notarized. GitHub update checks require opt-in in About and disclose your IP to GitHub.

**Node 0.10.12 and Manager 0.8.9** are available for testing. Existing Linux installations can use the matching Loom-Node upgrade ZIP with the [upgrade and rollback guide](https://github.com/0800x/Loom/blob/2fff51066836d2d7e5c22fe3263563be02abe222/release/node-upgrade.md). Back up the server before installing. The production Node channel is unchanged.

[Validation and limitations](https://github.com/0800x/Loom/blob/861e3a06d9146fb4f035fb9f71e09308801e10b1/release/0.6.9-progress.md) · [Build source](https://github.com/0800x/Loom/commit/2fff51066836d2d7e5c22fe3263563be02abe222)
