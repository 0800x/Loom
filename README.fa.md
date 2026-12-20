<div align="center">
<img src="assets/brand/loom-logo.png" width="82" alt="Loom" />

# لوم

پیام‌رسان با سرور شخصی برای اندروید و دسکتاپ

[![0.6.11 Alpha](https://img.shields.io/badge/0.6.11-alpha-087F74?style=flat-square)](https://github.com/0800x/Loom/releases/tag/preview-0.6.11-9c5b7e7956b0)
[![بررسی کد](https://img.shields.io/github/actions/workflow/status/0800x/Loom/checks.yml?branch=main&style=flat-square&label=checks)](https://github.com/0800x/Loom/actions/workflows/checks.yml)
[![دانلود نسخه‌های عمومی](https://img.shields.io/github/downloads/0800x/Loom/total?style=flat-square&label=release%20downloads&color=087F74)](https://github.com/0800x/Loom/releases)

[English](README.md) · [دریافت برنامه](https://github.com/0800x/Loom/releases) · [راه‌اندازی سرور](docs/node-setup.fa.md) · [تلگرام](https://t.me/LoomMessanger)

</div>

## آلفای ۰.۶.۱۱، ساخت ۴۸

[اندروید ARM64](https://github.com/0800x/Loom/releases/download/preview-0.6.11-9c5b7e7956b0/Loom-0.6.11-arm64-v8a.apk) · [ویندوز](https://github.com/0800x/Loom/releases/download/preview-0.6.11-9c5b7e7956b0/Loom-0.6.11-windows-x64-installer.exe) · [مک Apple Silicon](https://github.com/0800x/Loom/releases/download/preview-0.6.11-9c5b7e7956b0/Loom-0.6.11-macos-arm64-adhoc.dmg) · [مک Intel](https://github.com/0800x/Loom/releases/download/preview-0.6.11-9c5b7e7956b0/Loom-0.6.11-macos-x64-adhoc.dmg) · [لینوکس](https://github.com/0800x/Loom/releases/download/preview-0.6.11-9c5b7e7956b0/Loom-0.6.11-linux-x64.tar.gz) · [همهٔ فایل‌ها](https://github.com/0800x/Loom/releases/tag/preview-0.6.11-9c5b7e7956b0)

اگر ارتباط قطع شود، لوم پیام را در صف گوشی نگه می‌دارد. سرور می‌تواند پیام را تا زمان اتصال گیرنده نگه دارد. در اندروید، دستگاه‌های سازگار نزدیک شما هم می‌توانند بسته‌های رمزگذاری‌شده را منتقل کنند. علامت ساعت یعنی پیام هنوز منتظر ارسال است. پذیرش بسته توسط یک دستگاه واسط به معنی تحویل به مخاطب نیست.

<p align="center">
  <img src="docs/screenshots/0.6.11/mobile-light-chats-en.png" width="31%" alt="فهرست گفتگوها" />
  <img src="docs/screenshots/0.6.11/mobile-dark-conversation-en.png" width="31%" alt="صفحهٔ گفتگو" />
  <img src="docs/screenshots/0.6.11/mobile-gallery-en.png" width="31%" alt="گالری و نوار شناور پیوست" />
</p>

*پیش‌نمایش‌های تست فلاتر نسخهٔ ۰.۶.۱۱ · [گالری](docs/screenshots/0.6.11)*

## شروع گفتگو

۱. برای بیشتر گوشی‌های اندرویدی نسخهٔ ARM64 را نصب کنید. برای به‌روزرسانی، برنامهٔ قبلی و داده‌های آن را حذف نکنید.

۲. کد QR سرور مورداعتماد را اسکن کنید یا نشانی آن را بنویسید. اثر انگشت سرور را با مدیر آن تطبیق دهید و اطلاعات بازیابی را جای امنی نگه دارید.

۳. با کد QR یا نشانی کامل، مخاطب را اضافه کنید. یک پیام کوتاه بفرستید و دریافتش را از طرف مقابل بپرسید.

## چه چیزهایی را امتحان کنیم؟

- کنار کادر پیام، روی شکلک بزنید و بین ایموجی و گیف‌های ذخیره‌شده جابه‌جا شوید. پیش‌نویس باید باقی بماند.
- تماس صوتی کنار سه‌نقطه است. جستجو و تماس تصویری از منوی گفتگو در دسترس‌اند.
- در تنظیمات ← ظاهر، رنگ، میزان محوشدگی و اندازه و جای پخش‌کننده را تغییر دهید. پیش‌نمایش با انتخاب شما تغییر می‌کند.
- فهرست مخاطبین را با حرف اول نام فیلتر کنید. روی گوشی‌های عریض‌تر از همان ردیف تماس بگیرید.
- آهنگی را که در فایلش تصویر جلد دارد پخش کنید. با لمس نوار، پخش‌کننده باز می‌شود.

## محدودیت‌ها و گزارش مشکل

این نسخه آزمایشی است. اطلاعات بازیابی به‌تنهایی تاریخچهٔ گفتگو را برنمی‌گرداند. بعضی سرویس‌ها هنوز به سرور اولیه وابسته‌اند. تماس به ارتباط زنده نیاز دارد و ارسال از طریق دستگاه‌های نزدیک به مجوز، سخت‌افزار و مسیر ارتباطی وابسته است. بررسی اختیاری آپدیت مستقیماً به گیت‌هاب وصل می‌شود.

اگر برنامه بسته شد یا پیام در صف ماند، از **تنظیمات ← دربارهٔ لوم** گزارش تشخیصی را کپی کنید. فقط گزارش پاک‌سازی‌شده و مراحل بازتولید را بفرستید. متن گفتگو، نشانی حساب و اطلاعات بازیابی را منتشر نکنید.

لوم هنوز ممیزی امنیتی مستقل ندارد. مدیر سرور می‌تواند زمان فعالیت و اطلاعات مسیریابی را ببیند. پیام مستقیم فعلاً محرمانگی پیشرو ندارد. عبارت بازیابی هم وضعیت رمزنگاری ازدست‌رفتهٔ گروه را برنمی‌گرداند. برای آزمایش از گفتگوهای غیرحساس استفاده کنید.

## راه‌اندازی سرور

نسخهٔ Node همان 0.10.12 است. برای استفاده از دستور `loom update` ابتدا [راهنمای ارتقای دستی](release/node-upgrade.md) به Manager 0.8.10 را دنبال کنید. دریافت بسته‌های آزمایشی به انتخاب مدیر سرور فعال می‌شود.

[نصب سرور، دامنه و به‌روزرسانی](docs/node-setup.fa.md) · [مستندات](docs/README.md) · [مجوز](LICENSE) · [حمایت از پروژه](https://nowpayments.io/donation/loom)
