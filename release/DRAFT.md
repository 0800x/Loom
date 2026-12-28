# Loom 0.8.1 Beta · Build 68

- Play music with circular seeking, animated artwork, favorites, shuffle, repeat and the upcoming queue. The app and browser share a new envelope icon.
- Install Loom Web from a supported browser at `/web/` over trusted HTTPS. Set a local passcode under **Settings → Security & data** to protect saved credentials. It does not cover all browser metadata. Messaging requires connectivity to your Node.
- The web interface adds Web A colors, chat customization, voice recording and experimental OpenMLS groups. Each browser device needs an MLS Welcome. Prior group history does not transfer.
- Browser calls are experimental. Direct calls use WebRTC. Group calls require LiveKit on the Node and leave when you close the chat. The standalone LAN kit does not include LiveKit or TURN. Cross-platform media and MLS interoperability still need field testing.
- Back up before upgrading. With Node 0.10.25 and terminal Manager 0.8.20, use **Services → Web client** or **Public page** to enable the browser client. Web hosting defaults to off. **Services → Restart Node** recreates the Node service and briefly interrupts connections.

Android uses the existing signing certificate. Windows and Linux packages are unsigned. macOS uses ad hoc signatures.

- Select text in the composer to format it. Older clients display the plain markup. Spoilers hide text visually and are not an access control.
- The web player distinguishes uploaded tracks from voice notes. The native player has a scrollable queue, playback motion and a seek slider.

## فارسی

- با انتخاب متن در کادر پیام، ابزار قالب‌بندی باز می‌شود. در نسخه‌های قدیمی علامت‌های قالب‌بندی دیده می‌شوند.
- صف پخش در برنامهٔ نصبی جداگانه اسکرول می‌شود. نسخهٔ وب فایل موسیقی را از پیام صوتی تشخیص می‌دهد.

- پخش‌کنندهٔ جدید با کاور متحرک، جابه‌جایی روی حلقهٔ زمان، علاقه‌مندی‌ها و صف آهنگ‌های بعدی در اپ نصبی در دسترس است.
- پیش از ارتقا نسخهٔ پشتیبان بگیرید. در مدیر ۰.۸.۲۰ از بخش Services گزینهٔ Web client را روشن کنید. گزینهٔ Restart Node در همین بخش اتصال کاربران را موقتاً قطع می‌کند.
- مسیر `/web/` را با HTTPS معتبر باز کنید. در مرورگرهای سازگار می‌توانید لوم را نصب کنید. رمز محلی در Settings → Security & data از اطلاعات ورود ذخیره‌شده محافظت می‌کند. برای پیام‌رسانی باید به نود وصل باشید.
- گروه‌های MLS و تماس مرورگر آزمایشی‌اند. هر دستگاه برای عضویت به دعوت جداگانه نیاز دارد و تاریخچهٔ قبلی گروه منتقل نمی‌شود. تماس گروهی به LiveKit نیاز دارد و با خروج از صفحهٔ گروه قطع می‌شود. بستهٔ مستقل شبکهٔ محلی شامل LiveKit و TURN نیست.
