# Loom 0.7.6 Beta · Build 63

- Group calls check both signaling routes before joining and report where connection failed. LiveKit and reachable media ports are still required.
- Install this build manually if needed. Future in-app APK updates verify the checksum and package ID, request permission when needed and open Android's installer for confirmation.
- Devices and Privacy have grouped controls and a separate linking screen. Animated charts show media cache usage and transfers. Android media breakdowns cover the running app session. Device counters are shown separately.
- Standalone nodes can issue local HTTPS certificates for an IP and a DNS name. See the [offline setup guide](https://github.com/0800x/Loom/blob/preview-0.7.6-3f9ea53cc514/docs/node-setup.md).

Android APKs use the existing release certificate. Windows and Linux packages are unsigned. macOS builds use ad hoc signatures. Back up server data and configuration before [upgrading Docker installations](https://github.com/0800x/Loom/blob/preview-0.7.6-3f9ea53cc514/release/node-upgrade.md).

## فارسی

- تماس گروهی پیش از ورود، هر دو مسیر اتصال را بررسی می‌کند. سرور همچنان به LiveKit و پورت‌های در دسترس رسانه نیاز دارد.
- اگر نسخهٔ قبلی نصب را شروع نکرد، این نسخه را دستی نصب کنید. از این نسخه به بعد، برنامه هش و شناسهٔ بسته را بررسی می‌کند و در صورت نیاز صفحهٔ مجوز و سپس نصب‌کنندهٔ اندروید را باز می‌کند. تأیید نصب با شماست.
- صفحه‌های دستگاه‌ها و حریم خصوصی بازطراحی شده‌اند. نمودارهای متحرک مصرف حافظه و انتقال رسانه اضافه شده‌اند. تفکیک مصرف رسانه در اندروید مربوط به اجرای فعلی برنامه است.
- نود مستقل برای IP و نام محلی گواهی می‌سازد. [راهنمای نصب آفلاین](https://github.com/0800x/Loom/blob/preview-0.7.6-3f9ea53cc514/docs/node-setup.fa.md)

نسخهٔ اندروید با گواهی قبلی امضا شده است. بسته‌های ویندوز و لینوکس امضا ندارند و امضای مک محلی است. پیش از [ارتقای سرور داکر](https://github.com/0800x/Loom/blob/preview-0.7.6-3f9ea53cc514/release/node-upgrade.fa.md) از داده‌ها و تنظیمات پشتیبان بگیرید.
