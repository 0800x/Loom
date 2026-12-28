# Loom 0.7.9 Beta · Build 66

- Host Loom Web at `/web/` on your own Node. The redesigned homepage offers a browser launch button, app downloads, a connection QR code and optional donations. The web client follows the Loom release version.
- Web hosting is off by default. Run `bash setup.sh --web-on` from the extracted Linux offline ZIP or choose Loom Web in the Windows Node manager. Both include the compiled browser client. For an existing Docker deployment, back up and upgrade the Node, set `LOOM_WEB_ENABLED=true` in `deploy/.env` and recreate the Node service. Set `LOOM_SHOW_PROJECT_SUPPORT=true` to show the Donate button.
- Use a trusted HTTPS origin. Importing the local certificate in the native app does not configure browser trust. The browser supports direct chats and media. Use the native app for group messaging and calls. The standalone LAN kit does not include LiveKit or TURN.
- Owners and administrators can end a group call for everyone from the native call screen. Leaving only disconnects you. Login uses the standalone Loom mark.

Android uses the existing signing certificate. Windows and Linux packages are unsigned. macOS uses ad hoc signatures.

## فارسی

- با فعال کردن وب، دکمهٔ اجرای لوم بدون نصب در صفحهٔ اصلی نود ظاهر می‌شود. کلاینت وب با نسخهٔ لوم هماهنگ است و از مسیر `/web/` باز می‌شود.
- وب در حالت پیش‌فرض خاموش است. در پوشهٔ استخراج‌شدهٔ بستهٔ آفلاین لینوکس `bash setup.sh --web-on` را اجرا کنید. در مدیر ویندوز گزینهٔ Loom Web را بزنید. هر دو بسته وب آماده دارند.
- برای داکر، پس از پشتیبان‌گیری و ارتقا، در `deploy/.env` مقدار `LOOM_WEB_ENABLED=true` را بگذارید و سرویس نود را دوباره بسازید. نمایش حمایت مالی با `LOOM_SHOW_PROJECT_SUPPORT=true` فعال می‌شود.
- گواهی HTTPS باید برای مرورگر معتبر باشد. نسخهٔ وب از چت خصوصی و رسانه پشتیبانی می‌کند. برای پیام گروهی و تماس از اپ استفاده کنید. بستهٔ مستقل شبکهٔ محلی شامل LiveKit و TURN نیست.
- مالک و مدیر گروه در اپ می‌توانند تماس را برای همه پایان دهند. خروج فقط اتصال خودتان را قطع می‌کند. لوگوی صفحهٔ ورود بدون زمینهٔ آبی نمایش داده می‌شود.

اندروید با گواهی قبلی امضا شده است. بسته‌های ویندوز و لینوکس امضا ندارند و امضای مک محلی است.
