# Loom 0.8.5 · Build 76

**Pre-release rc.3** for testing with Node 0.10.27 and Web 0.8.5. Stable remains 0.8.4. Back up the node and recovery data before upgrading.

- Expand Persian or English transcripts directly below voice messages in Web and Android after local setup. Transcription can make mistakes.
- Removing a participant ends the shared room for everyone. Removing someone from future key access requires an MLS membership change before restarting. There is no seamless in-call rekey.
- Database migration checks the export and preserves recovery files on failure. Contact search accepts Persian and Arabic spelling variants.
- Physical Android-to-Web media and signed upgrades are still under evaluation.

- Fixed retries on an unattached Android WebView, added a native AAC fallback and reduced the space below short voice clips. The Android emulator run is unconfirmed at staging. Hardware microphone and handset behavior remain unverified. See the [voice test record](https://github.com/0800x/Loom/blob/main/docs/voice-0.8.5.md).
- Android APKs use the existing signer. macOS packages use ad hoc signing. Verify SHA256SUMS before manual testing. The embedded Web client ships with the Node.

## فارسی

این پیش‌انتشار برای آزمایش با نود ۰٫۱۰٫۲۷ و وب ۰٫۸٫۵ آماده شده است. پیش از ارتقا از نود و اطلاعات بازیابی پشتیبان بگیرید.

- پس از راه‌اندازی محلی، متن فارسی یا انگلیسی زیر پیام صوتی باز می‌شود. تشخیص گفتار ممکن است اشتباه کند.
- حذف شرکت‌کننده، تماس را برای همه پایان می‌دهد. برای قطع دسترسی به کلیدهای آینده باید پیش از تماس جدید، عضویت او در گروه MLS لغو شود. تغییر کلید بدون قطع تماس هنوز پشتیبانی نمی‌شود.
- هنگام انتقال پایگاه داده، نسخهٔ جدید بررسی می‌شود و در صورت خطا فایل‌های بازیابی حفظ می‌شوند.
- تبادل رسانه بین گوشی اندرویدی و وب و ارتقای نسخهٔ امضاشده هنوز نیاز به آزمایش دارند.

- زمان انتظار تشخیص گفتار در اندروید محدود شده و برای AAC مسیر دیکود صدا به‌صورت محلی اضافه شده است. هنگام آماده‌سازی این بسته هنوز نتیجهٔ شبیه‌ساز و میکروفون گوشی واقعی تأیید نشده است.
- نسخهٔ پایدار همچنان ۰٫۸٫۴ است. بسته‌های اندروید با همان گواهی قبلی و بسته‌های مک با امضای موردی ساخته شده‌اند. پیش از نصب دستی، هش فایل را با SHA256SUMS تطبیق دهید. وب داخل بستهٔ نود قرار دارد.
