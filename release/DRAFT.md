# Loom 0.6.11 Alpha · Build 48

**Android** · Install the signed ARM64 APK over the previous version on most phones. Keep the existing app and storage. Back up your data first. Recovery words alone cannot restore chat history.

## Chats and playback

- Tap the smile beside your draft to open emoji categories or saved GIFs. The keyboard button returns to typing. Tap the handset in the header to call, or open the menu for search and video calls.
- Scroll photos behind the attachment toolbar. The map send action floats over the map. Full glass now uses backdrop blur on Android with a lower-cost mode if frames slow down. Reduced transparency and high contrast still take precedence.
- Filter contacts by initial. Wider phones also show a call shortcut.
- In Settings → Appearance, choose from 23 accent colors plus the default, preview the music bar, switch to compact mode or move it to the top.
- The player recognizes more audio file types and can read embedded cover art through Android. Tracks without artwork use a placeholder. The player opens and closes with a slide and scale transition.

## Existing databases

Encrypted exports now preserve the schema version and check conversation, message and pending-operation counts. Loom can recognize an intact v7 database whose version was reset during export. This does not restore deleted files or missing keys. If your history is missing, keep the app installed, do not clear storage and share only the sanitized diagnostic report.

## Linux operators

Node 0.10.12 remains compatible. Manager 0.8.10 adds `loom update --check` and `loom update`. Existing installations need the [one-time Linux upgrade](https://github.com/0800x/Loom/blob/main/release/node-upgrade.md). Preview tracking requires explicit opt-in and publisher policy. Back up first.

Windows and Linux clients are unsigned. macOS builds use ad hoc signatures without notarization. Device testing is still needed for upgrades from real SQLCipher databases, cover art and animation performance.

**فارسی** · نسخهٔ ARM64 را روی نسخهٔ قبلی نصب کنید. اگر تاریخچه ناپدید شده، برنامه یا داده‌هایش را حذف نکنید. این نسخه مشکل شمارهٔ ساختار دیتابیس را در انتقال به SQLCipher اصلاح می‌کند. بازگرداندن داده‌های حذف‌شده تضمین نمی‌شود. برای فعال‌کردن آپدیت خط فرمان سرور، راهنمای ارتقای دستی را بخوانید.
