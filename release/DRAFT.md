# Loom 0.6.15 Alpha · Build 52

[Android](https://github.com/0800x/Loom/releases/download/preview-0.6.15-1e0cf997c23f/Loom-0.6.15-arm64-v8a.apk) · [Windows](https://github.com/0800x/Loom/releases/download/preview-0.6.15-1e0cf997c23f/Loom-0.6.15-windows-x64-installer.exe) · [Mac Apple Silicon](https://github.com/0800x/Loom/releases/download/preview-0.6.15-1e0cf997c23f/Loom-0.6.15-macos-arm64-adhoc.dmg) · [Mac Intel](https://github.com/0800x/Loom/releases/download/preview-0.6.15-1e0cf997c23f/Loom-0.6.15-macos-x64-adhoc.dmg) · [Linux](https://github.com/0800x/Loom/releases/download/preview-0.6.15-1e0cf997c23f/Loom-0.6.15-linux-x64.tar.gz)

## Group conversations

- Reopen groups after unlocking even when no messages arrived. Cached history loads before the network check. The active group checks for new messages more often while Loom is in the foreground.
- A failed inbox no longer stops other groups from syncing. Temporary membership verification failures leave the message available for retry.
- Glass effects scale down sooner on slow frames. New messages reuse previously decrypted history during the unlocked session.

## Group voice and video

Tap the handset in a group. Admins can turn on **Anyone can start calls**. By default only admins can start a session. Members can join from the conversation with their microphone and camera off. Speaking approval and moderation remain with admins.

**Server operators** need Node 0.10.13 for the new permission. Follow the [Linux upgrade guide](https://github.com/0800x/Loom/blob/main/release/node-upgrade.md). Updating alone does not activate LiveKit. Check **Calls → Set up group calls** in Node Manager and verify the [media ports](https://github.com/0800x/Loom/blob/main/docs/group-calls.md).

Back up before updating. Install over the previous client. Windows and Linux builds are unsigned. macOS packages use ad hoc signatures without notarization.

## فارسی

گروه‌ها پس از باز کردن قفل دوباره از حافظهٔ محلی خوانده می‌شوند. پیام‌های گروه باز سریع‌تر بررسی می‌شوند و خطای دریافت یک گروه مانع بررسی بقیه نمی‌شود. در دستگاه‌های کندتر شدت بلور زودتر کم می‌شود.

در گروه روی آیکون تلفن بزنید. مدیر می‌تواند گزینهٔ «همه بتوانند تماس را شروع کنند» را فعال کند. ورود به تماس اختیاری است و دوربین و میکروفن در ابتدا خاموش‌اند.

برای تنظیم مجوز جدید، [نود را به نسخهٔ 0.10.13 ارتقا دهید](https://github.com/0800x/Loom/blob/main/release/node-upgrade.fa.md). سرویس تماس گروهی در بخش Calls مدیر سرور جداگانه فعال می‌شود. پیش از ارتقا نسخهٔ پشتیبان بگیرید.
