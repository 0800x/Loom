# Loom 0.8.5 · Build 76

**Public release** with Node 0.10.27 and Web 0.8.5. Download the app and offline node package while connected. RC6 users already have this build. Back up the node and recovery data before upgrading.

- Easy Node checks the replacement TLS certificate and matching private key before rotation.
- The Web client rechecks group media permissions before retrying a stalled video subscription.
- Expand Persian or English transcripts directly below voice messages in Web and Android after local setup. Transcription can make mistakes.
- Removing a participant ends the shared room for everyone. Removing someone from future key access requires an MLS membership change before restarting. There is no seamless in-call rekey.
- Database migration checks the export and preserves recovery files on failure. Contact search accepts Persian and Arabic spelling variants.
- Physical Android-to-Web media and upgrades with populated accounts still need testing.

- Replaced the failed RC3 speech bootstrap with a locally served WebView document, added decode deadlines and corrected the transcript arrow. The Android 15 emulator recognized short human Persian and English samples, recorded and decoded AAC and handled cancellation. Web now supports cancelling a pending decode and retrying offline notification links. Hardware microphone and handset behavior remain unverified. See the [voice test record](https://github.com/0800x/Loom/blob/main/docs/voice-0.8.5.md).
- Android APKs use the existing signer. macOS packages use ad hoc signing. Verify SHA256SUMS before installation. The embedded Web client ships with the Node.

## فارسی

انتشار عمومی همراه نود ۰٫۱۰٫۲۷ و وب ۰٫۸٫۵. تا زمانی که اینترنت دارید، برنامه و بستهٔ آفلاین نود را دریافت کنید. کاربران RC6 همین بیلد را دارند. پیش از ارتقا از نود و اطلاعات بازیابی پشتیبان بگیرید.

- نود پیش از تعویض گواهی محلی، اعتبار گواهی جدید و تطابق کلید خصوصی را بررسی می‌کند.
- وب پیش از تلاش مجدد برای دریافت ویدیوی متوقف‌شده در تماس گروهی، مجوزهای رسانه را دوباره بررسی می‌کند.
- پس از راه‌اندازی محلی، متن فارسی یا انگلیسی زیر پیام صوتی باز می‌شود. تشخیص گفتار ممکن است اشتباه کند.
- حذف شرکت‌کننده، تماس را برای همه پایان می‌دهد. برای قطع دسترسی به کلیدهای آینده باید پیش از تماس جدید، عضویت او در گروه MLS لغو شود. تغییر کلید بدون قطع تماس هنوز پشتیبانی نمی‌شود.
- هنگام انتقال پایگاه داده، نسخهٔ جدید بررسی می‌شود و در صورت خطا فایل‌های بازیابی حفظ می‌شوند.
- تبادل رسانه بین گوشی اندرویدی و وب و ارتقای حساب دارای سابقهٔ پیام هنوز نیاز به آزمایش دارند.

- زمان انتظار تشخیص گفتار در اندروید محدود شده و برای AAC مسیر دیکود صدا به‌صورت محلی اضافه شده است. پس از اصلاح راه‌اندازی WebView، شبیه‌ساز اندروید ۱۵ صدای فارسی و انگلیسی را تشخیص داد. ضبط و دیکود AAC و لغو پردازش نیز آزموده شد. میکروفون گوشی فیزیکی هنوز بررسی نشده است.
- در وب امکان لغو دیکود و تلاش دوباره برای باز کردن اعلان‌های آفلاین اضافه شده است.
- بسته‌های اندروید با همان گواهی قبلی و بسته‌های مک با امضای موردی ساخته شده‌اند. پیش از نصب دستی، هش فایل را با SHA256SUMS تطبیق دهید. وب داخل بستهٔ نود قرار دارد.
