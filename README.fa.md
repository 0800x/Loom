<div align="center">
<img src="assets/brand/loom-animated.svg" width="72" alt="Loom" />

# لوم

**پیام‌رسان اندروید و دسکتاپ با امکان راه‌اندازی سرور شخصی**

[![0.6.16 Alpha](https://img.shields.io/badge/0.6.16-alpha-087F74)](https://github.com/0800x/Loom/releases/tag/preview-0.6.16-9c54e21be7a4)
[![Checks](https://img.shields.io/github/actions/workflow/status/0800x/Loom/checks.yml?branch=main&label=checks)](https://github.com/0800x/Loom/actions/workflows/checks.yml)
[![Downloads](https://img.shields.io/github/downloads/0800x/Loom/total?color=087F74&label=downloads)](https://github.com/0800x/Loom/releases)
[![Stars](https://img.shields.io/github/stars/0800x/Loom?color=4462AA)](https://github.com/0800x/Loom/stargazers)

[English](README.md)　·　[Android](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-arm64-v8a.apk)　·　[Windows](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-windows-x64-installer.exe)　·　[macOS](https://github.com/0800x/Loom/releases/tag/preview-0.6.16-9c54e21be7a4)　·　[Linux](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-linux-x64.tar.gz)　·　[Node](docs/node-setup.fa.md)　·　[تلگرام](https://t.me/LoomMessanger)

</div>

<p align="center">
  <a href="docs/screenshots/0.6.14/music-header.png"><img src="docs/screenshots/0.6.14/music-header.png" width="32%" alt="Music in Chats" /></a>
  <a href="docs/screenshots/0.6.14/dark-conversation.png"><img src="docs/screenshots/0.6.14/dark-conversation.png" width="32%" alt="Conversation" /></a>
  <a href="docs/screenshots/0.6.14/contacts.png"><img src="docs/screenshots/0.6.14/contacts.png" width="32%" alt="Search contacts" /></a>
  <br/>
  <a href="docs/screenshots/0.6.14/live-location.png"><img src="docs/screenshots/0.6.14/live-location.png" width="32%" alt="Live duration selector" /></a>
  <a href="docs/screenshots/0.6.14/gallery.png"><img src="docs/screenshots/0.6.14/gallery.png" width="32%" alt="Gallery picker" /></a>
  <a href="docs/screenshots/0.6.14/oled-settings.png"><img src="docs/screenshots/0.6.14/oled-settings.png" width="32%" alt="OLED settings" /></a>
</p>

پیش‌نمایش‌های فلاتر با حساب‌های ساختگی و نقشهٔ نمونه.

وقتی ارتباط قطع می‌شود، پیام در صف گوشی می‌ماند. اگر سرور در دسترس باشد، می‌تواند پیام را تا زمان اتصال مخاطب نگه دارد. علامت ساعت یعنی پیام هنوز منتظر ارسال است. برای اطمینان از تحویل، رسید مقصد را بررسی کنید.

## دانلود آلفای ۰.۶.۱۶ · ساخت ۵۳

| پلتفرم | فایل نصب | امضا |
| --- | --- | --- |
| Android | [ARM64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-arm64-v8a.apk) · [ARMv7](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-armeabi-v7a.apk) · [x86_64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-x86_64.apk) | امضای انتشار |
| Windows | [x64 · EXE](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-windows-x64-installer.exe) · [Portable ZIP](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-windows-x64-portable.zip) | بدون امضا |
| macOS | [Apple Silicon](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-macos-arm64-adhoc.dmg) · [Intel](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-macos-x64-adhoc.dmg) | امضای محلی، بدون تأیید اپل |
| Linux | [x64 · tar.gz](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-linux-x64.tar.gz) | بدون امضا |

[سایر معماری‌ها، نسخه‌های پرتابل و SHA256SUMS](https://github.com/0800x/Loom/releases/tag/preview-0.6.16-9c54e21be7a4)

### اجزای مخزن

| بخش | سورس و بیلدها |
| --- | --- |
| [Messenger](apps/loom) | [Android](https://github.com/0800x/Loom/actions/workflows/android.yml) · [Windows / macOS / Linux](https://github.com/0800x/Loom/actions/workflows/packages.yml) |
| [Home Node](services/loom_server) · 0.10.13 | [Linux x64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-node-linux-amd64-source-bundle.tar.gz) · [ARM64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-node-linux-arm64-source-bundle.tar.gz) · [Windows](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-node-windows-amd64-source-bundle.zip) |
| [Manager](tools/loom_node_manager) · 0.8.10 | [Linux x64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-manager-linux-amd64) · [ARM64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-manager-linux-arm64) · [Windows](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-0.6.16-manager-windows-amd64.exe) |
| [Node UI](apps/loom_node_ui) | سورس فلاتر |
| [Shared packages](packages) | [CI](https://github.com/0800x/Loom/actions/workflows/checks.yml) · [Docs](docs/README.md) |

**[ارتقای سرور لینوکسی موجود](release/node-upgrade.fa.md)** · [amd64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-Node-0.10.13-Manager-0.8.10-linux-amd64.zip) · [arm64](https://github.com/0800x/Loom/releases/download/preview-0.6.16-9c54e21be7a4/Loom-Node-0.10.13-Manager-0.8.10-linux-arm64.zip)

**قبل از ارتقا نسخهٔ پشتیبان بگیرید.** برنامه را روی نسخهٔ قبلی نصب کنید. عبارت بازیابی به‌تنهایی تاریخچهٔ گفتگو را برنمی‌گرداند.

## اولین گفتگو

۱. کد QR سروری را که به آن اعتماد دارید اسکن کنید یا نشانی آن را وارد کنید. اثر انگشت سرور را با مدیر آن تطبیق دهید.

۲. اطلاعات بازیابی را در جای امنی نگه دارید. مخاطب را با کد QR یا نشانی کامل اضافه کنید.

۳. یک پیام کوتاه بفرستید و دریافتش را روی دستگاه مقصد بررسی کنید.

## در این نسخه امتحان کنید

- **مخاطبین** انگشتتان را روی حروف سمت راست بکشید یا نام و نشانی را جستجو کنید. با پیمایش به بالا دکمهٔ افزودن برمی‌گردد.
- **گروه‌ها** در گروه روی گوشی تلفن بزنید. مدیر می‌تواند شروع تماس را برای همه فعال کند. ورود اختیاری است و میکروفن و دوربین در ابتدا خاموش‌اند.

[نمای پخش‌کننده و صف موسیقی دسکتاپ](docs/screenshots/0.6.14/desktop-light-music-player-en.png)

- **موسیقی** در تنظیمات ← ظاهر، جای پخش‌کننده را روی «بالا» بگذارید. نام لوم کنار آهنگ می‌ماند. آهنگ دانلودشده در صورت وجود نسخهٔ محلی از حافظه پخش می‌شود. در دسکتاپ پنجره را بازتر کنید تا صف پخش را ببینید.
- **موقعیت و رسانه** کلید زنده را روی نقشه تغییر دهید. پیش‌نمایش عکس‌های جدید را قبل از دانلود فایل اصلی بررسی کنید.
- **گیف و ایموجی** روی یک گیف نگه دارید و «ذخیره به‌عنوان گیف» را بزنید. متن شما باید در کادر بماند. برای گیف جدید ابتدا پیش‌نمایش را بررسی کنید.
- **گفتگو** از دکمهٔ تلفن برای تماس صوتی و منوی سه‌نقطه برای جستجو یا تماس تصویری استفاده کنید. انتخاب آهنگ، ویرایش عکس و باز کردن موقعیت در نقشه را هم امتحان کنید.

<a id="architecture"></a>

## مسیر پیام

در اندروید، دستگاه‌های نزدیک و سازگار می‌توانند بسته‌های رمزگذاری‌شده را جابه‌جا کنند. پذیرش بسته توسط یک واسطه به معنی تحویل به مخاطب نیست. گفتگوی مستقیم بین دو سرور به تأیید مسیر از طرف هر دو مدیر نیاز دارد.

## محدودیت‌ها و گزارش مشکل

این نسخه آزمایشی است. اطلاعات بازیابی به‌تنهایی تاریخچهٔ گفتگو را برنمی‌گرداند. بعضی سرویس‌ها هنوز به سرور اولیه وابسته‌اند. تماس به ارتباط زنده نیاز دارد و ارسال از طریق دستگاه‌های نزدیک به مجوز، سخت‌افزار و مسیر ارتباطی وابسته است. بررسی اختیاری آپدیت مستقیماً به گیت‌هاب وصل می‌شود.

اگر برنامه بسته شد یا پیام در صف ماند، از **تنظیمات ← دربارهٔ لوم** گزارش تشخیصی را کپی کنید. فقط گزارش پاک‌سازی‌شده و مراحل بازتولید را بفرستید. متن گفتگو، نشانی حساب و اطلاعات بازیابی را منتشر نکنید.

لوم هنوز ممیزی امنیتی مستقل ندارد. مدیر سرور می‌تواند زمان فعالیت و اطلاعات مسیریابی را ببیند. پیام مستقیم فعلاً محرمانگی پیشرو ندارد. عبارت بازیابی هم وضعیت رمزنگاری ازدست‌رفتهٔ گروه را برنمی‌گرداند. برای آزمایش از گفتگوهای غیرحساس استفاده کنید.

## راه‌اندازی سرور

اگر سرور نسخهٔ 0.10.13 دارد، ارتقا لازم نیست. برای تنظیم مجوز شروع تماس به همین نسخه یا جدیدتر نیاز دارید. [سرویس تماس گروهی](docs/group-calls.md) جداگانه فعال می‌شود. برای استفاده از دستور `loom update` ابتدا [راهنمای ارتقای دستی](release/node-upgrade.fa.md) به Manager 0.8.10 را دنبال کنید. دریافت بسته‌های آزمایشی به انتخاب مدیر سرور فعال می‌شود.

[نصب سرور، دامنه و به‌روزرسانی](docs/node-setup.fa.md) · [مستندات](docs/README.md) · [مجوز](LICENSE) · [حمایت از پروژه](https://nowpayments.io/donation/loom)

[راهنمای مسیرهای ارسال](docs/messenger-guide.md) · [ساخت از سورس](README.md#build-from-source) · [آمار بازدید برای مدیران مخزن](https://github.com/0800x/Loom/graphs/traffic)
