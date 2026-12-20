# Loom 0.6.10 Alpha · Build 47

**Android** · Choose `Loom-0.6.10-arm64-v8a.apk` for most current phones. Install over the previous version and keep your app data. Back up recovery material first. Recovery words alone cannot restore conversations.

## Changes to test

- Hold the video-note button, slide up and lift your finger while the camera starts. Recording should stay locked until you stop or cancel.
- Outgoing attachments animate into the chat, show a spinner while sending and keep their caption. Tap the map preview to open it. The location picker now has a glass send button.
- Import or reuse an animation in Attach → GIF. Tap the bookmark on an incoming GIF to save it. Saved GIFs are account-specific and encrypted locally. The library keeps up to 24 GIFs, 8 MiB each and 64 MiB total.
- Choose the compact music player's position under Settings → Appearance. Expand and collapse the player. A playing song can finish while Loom is locked. The lock hides its metadata and clears the rest of the queue.
- Contacts and chat folders have updated layouts. Nearby backs off after repeated Wi-Fi Aware attach failures while keeping other available radios in rotation.

## Compatibility

No server upgrade is required for these client changes. Node 0.10.12 and Manager 0.8.9 remain the same component versions. Windows and Linux builds are unsigned. macOS builds use ad hoc signatures without notarization.

## Testing on devices

Please test recording, locked background music, nearby radios and actual message receipt on two phones. If a conversation closes or messages stay queued, share only the sanitized report from Settings → About Loom and the steps to reproduce. Use non-sensitive chats during the alpha.

**فارسی** · برای بیشتر گوشی‌ها نسخهٔ ARM64 مناسب است. موقع آپدیت داده‌های لوم را پاک نکنید. ضبط با کشیدن به بالا، گیف‌های ذخیره‌شده، باز شدن نقشه و پخش موسیقی هنگام قفل را امتحان کنید. جای پخش‌کننده از تنظیمات ← ظاهر تغییر می‌کند. این نسخه به آپدیت سرور نیاز ندارد.
