<div align="center">
  <img src="assets/brand/loom-logo.png" width="92" alt="لوم" />

# لوم

**پیام‌رسان اندروید و دسکتاپ با امکان راه‌اندازی سرور شخصی**

[![نسخه آلفا](https://img.shields.io/badge/alpha-0.6.5-087F74?style=flat-square)](release/DRAFT.md)
[![بررسی کد](https://img.shields.io/github/actions/workflow/status/0800x/Loom/checks.yml?branch=main&style=flat-square&label=checks)](https://github.com/0800x/Loom/actions/workflows/checks.yml)
[![دانلود نسخه‌های عمومی](https://img.shields.io/github/downloads/0800x/Loom/total?style=flat-square&label=release%20downloads&color=087F74)](https://github.com/0800x/Loom/releases)
[![ستاره‌ها](https://img.shields.io/github/stars/0800x/Loom?style=flat-square)](https://github.com/0800x/Loom/stargazers)

[English](README.md) · [دریافت اندروید](https://github.com/0800x/Loom/actions/workflows/android.yml) · [نصب سرور](docs/node-setup.fa.md) · [کانال تلگرام](https://t.me/LoomMessanger)

</div>

لوم پیام‌ها را هنگام قطع ارتباط در صف نگه می‌دارد. وقتی مسیر ارتباطی پیدا شود، دستگاه می‌تواند پیام رمزگذاری‌شده را از طریق سرور، شبکهٔ محلی تأییدشده یا دستگاه اندرویدی سازگار در نزدیکی شما بفرستد. تماس صوتی و تصویری به ارتباط زنده نیاز دارد.

<p align="center">
  <img src="docs/screenshots/loom-current/mobile-light-chats-en.png" width="31%" alt="فهرست گفتگوها" />
  <img src="docs/screenshots/loom-current/mobile-dark-conversation-en.png" width="31%" alt="صفحهٔ گفتگو" />
  <img src="docs/screenshots/loom-current/mobile-call-en.png" width="31%" alt="تماس صوتی" />
</p>

## تازه‌های نسخهٔ ۰.۶.۵

- با حساب قبلی وارد شوید یا نام، نام کاربری و رمز عبور را مرحله‌به‌مرحله وارد کنید.
- تماس صوتی یا تصویری را مستقیم از منوی گفتگو شروع کنید. جست‌وجو جای نام مخاطب را می‌گیرد و با بستن آن، پیش‌نویس پیام باقی می‌ماند.
- کادر پیام با تایپ چند خط به سمت بالا بزرگ می‌شود. برای ضبط ویدیو، روی میکروفون بزنید، دکمهٔ دوربین را نگه دارید و به بالا بکشید. قبل از ارسال، ویدیو را در قاب گرد ببینید.
- برای ایران، نقشهٔ اسنپ پیشنهاد می‌شود. اگر نقشه بارگذاری نشد، می‌توانید به OpenStreetMap بروید.
- پخش موسیقی را از کنترل‌های رسانهٔ اندروید مدیریت کنید.

[همهٔ تصاویر](docs/screenshots/loom-current) با ویجت‌های واقعی برنامه و داده‌های آزمایشی ساخته شده‌اند. محوشدگی زنده در تصاویر آزمایشی چت خاموش است.

## نصب روی گوشی

۱. برای بیشتر گوشی‌های جدید [Loom-0.6.5-arm64-v8a.apk](https://github.com/0800x/Loom/releases/download/preview-0.6.5-4367d76c4d0b/Loom-0.6.5-arm64-v8a.apk) را دانلود کنید. [نسخه‌های دیگر](https://github.com/0800x/Loom/releases/tag/preview-0.6.5-4367d76c4d0b) هم در دسترس‌اند. قبل از ارتقا به بیلد ۴۱ از اطلاعات بازیابی خود نسخهٔ پشتیبان بگیرید.

۲. کد QR یک سرور مورداعتماد را اسکن کنید یا آدرس آن را وارد کنید. اگر اثرانگشت سرور تغییر کرد، آن را با مدیر سرور بررسی کنید.

۳. حساب بسازید یا حساب قبلی را بازیابی کنید. عبارت بازیابی را آفلاین نگه دارید و برای کسی نفرستید.

شمارندهٔ دانلود، مجموع دریافت فایل‌های [انتشارهای عمومی گیت‌هاب](https://github.com/0800x/Loom/releases) را نمایش می‌دهد. دانلودهای Actions در این عدد حساب نمی‌شوند.

<a id="architecture"></a>

## سرور و حریم خصوصی

می‌توانید سرور خودتان را اجرا کنید. پیام مستقیم بین دو سرور به تأیید دوطرفه نیاز دارد. اعضای گروه فعلاً باید روی یک سرور باشند و تماس گروهی به سرویس رسانه نیاز دارد.

**لوم در مرحلهٔ آلفاست و هنوز ممیزی امنیتی مستقل ندارد.** مدیر سرور می‌تواند زمان فعالیت و اطلاعات مسیریابی را ببیند. پیام مستقیم فعلاً محرمانگی پیشرو ندارد. عبارت بازیابی هم وضعیت رمزنگاری ازدست‌رفتهٔ گروه را برنمی‌گرداند. برای آزمایش از گفتگوهای غیرحساس استفاده کنید.

[راهنمای کامل فارسی نصب، دامنه، HTTPS و میرورهای ایران](docs/node-setup.fa.md) · [راهنمای ساخت برنامه](docs/messenger-guide.md#build-from-source) · [مجوز](LICENSE)
