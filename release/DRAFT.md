## Loom 0.7.1 Beta · Build 57

[Android ARM64](https://github.com/0800x/Loom/releases/download/preview-0.7.1-dc9f555e381a/Loom-0.7.1-arm64-v8a.apk) · [Windows, macOS and Linux](https://github.com/0800x/Loom/blob/preview-0.7.1-dc9f555e381a/README.md) · [راهنمای فارسی](https://github.com/0800x/Loom/blob/preview-0.7.1-dc9f555e381a/README.fa.md)

- Update Node and client together. Group calls have a new lobby and speaker list. Retry signaling on a second same-origin WebSocket route when the first fails.
- The composer follows the first strong letter. Text bubbles use less vertical space. Appearance presets wrap across rows and attachments use distinct colours.
- MP4 and MOV clips without an audio track loop as animations. They keep their original video format. File selection recognizes common video formats.
- The Windows LAN installer now opens Loom Manager. Use Start server for the console. Only run one at a time. The LAN edition does not include group calls.
- Node 0.10.17 and Manager 0.8.14 retain Compose overlays on upgrades. Diagnostics distinguish a healthy Node from startup failures. [Linux upgrade and rollback](https://github.com/0800x/Loom/blob/preview-0.7.1-dc9f555e381a/release/node-upgrade.md)

Back up data and configuration before upgrading. Windows and Linux packages are unsigned. macOS packages use ad hoc signatures. Android uses the existing release certificate.

## فارسی

برنامه و نود را با هم به‌روز کنید. اگر اتصال وب‌سوکت تماس گروهی ناموفق بود، در همان گروه «تلاش مجدد» را بزنید. مسیر دوم هم باید در پراکسی فعال باشد. [ارتقای یک‌خطی نود لینوکس](https://github.com/0800x/Loom/blob/preview-0.7.1-dc9f555e381a/release/node-upgrade.fa.md)

جهت نوشتن با زبان متن تغییر می‌کند. ویدیوهای بدون ترک صدا در چت مثل گیف پخش می‌شوند. برای مدیریت سرور محلی ویندوز از Loom Manager استفاده کنید.
