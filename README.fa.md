<div align="center">
<img src="assets/brand/png/loom-app-icon-1024.png" width="72" alt="Loom" />

# لوم

**پیام‌رسان وب، اندروید و دسکتاپ روی سرور خودتان**

[![0.8.3 Beta](https://img.shields.io/badge/0.8.3-beta-087F74)](https://github.com/0800x/Loom/releases/tag/v0.8.3)
[![Checks](https://img.shields.io/github/actions/workflow/status/0800x/Loom/checks.yml?branch=main&label=checks)](https://github.com/0800x/Loom/actions/workflows/checks.yml)
[![Downloads](https://img.shields.io/github/downloads/0800x/Loom/total?color=087F74&label=downloads)](https://github.com/0800x/Loom/releases)
[![Stars](https://img.shields.io/github/stars/0800x/Loom?color=4462AA)](https://github.com/0800x/Loom/stargazers)

[English](README.md)　·　[Android](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-arm64-v8a.apk)　·　[Windows](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-windows-x64-installer.exe)　·　[macOS](#download)　·　[Linux](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-linux-x64.tar.gz)　·　[Node](docs/node-setup.fa.md)　·　[تلگرام](https://t.me/LoomMessanger)

</div>

**لوم در مرورگر** · با فعال کردن وب، دکمهٔ اجرای لوم بدون نصب به صفحهٔ اصلی نود اضافه می‌شود. مسیر ورود `/web/` است. در مرورگرهای سازگار می‌توانید پیش از ارسال ویدیو، ابتدا و انتهای کلیپ را روی نوار زمان تنظیم کنید. وب و دکمهٔ حمایت مالی در حالت پیش‌فرض خاموش‌اند.

**نصب پیام‌رسان** · [دانلود برنامه](#download) و [شروع گفتگو](#اولین-گفتگو)

**راه‌اندازی سرور جدید** · [شبکهٔ داخلی یا سرور عمومی](docs/node-setup.fa.md) و [تماس گروهی](docs/group-calls.md)

**ارتقای سرور فعلی** · [به‌روزرسانی و بازگشت به نسخهٔ قبلی در لینوکس](release/node-upgrade.fa.md)

<p align="center">
  <img src="docs/screenshots/web-a/loom-desktop.jpg" width="72%" alt="گفتگو در نسخهٔ وب با پوستهٔ تیره" />
  <img src="docs/screenshots/web-a/loom-mobile.jpg" width="20%" alt="نمای روشن در عرض موبایل" />
</p>

## لوم در یک نگاه

| قابلیت | وضعیت بتای ۰.۸.۳ |
| --- | --- |
| گفتگو | پیام مستقیم رمزگذاری‌شده، گروه‌های MLS و صف ارسال هنگام قطعی |
| رسانه | ضبط صدا و ویدیو، ویرایش عکس و برش محلی ویدیو در مرورگرهای سازگار |
| اتصال | در شبکهٔ محلی دسترسی به نود کافی است. مرورگر اتصال رادیویی DTN ندارد. |
| تماس | سیگنالینگ آزمایش شده است. انتقال صدا و تصویر بین دستگاه‌های واقعی هنوز نیاز به بررسی دارد. |

[وضعیت پیاده‌سازی و آزمون‌ها](IMPLEMENTATION_STATUS.md) · [مجوزها و منابع Web A](services/loom_server/web/UPSTREAM-NOTICE.md)

وقتی ارتباط قطع می‌شود، پیام در صف گوشی می‌ماند. اگر سرور در دسترس باشد، می‌تواند پیام را تا زمان اتصال مخاطب نگه دارد. علامت ساعت یعنی پیام هنوز منتظر ارسال است. برای اطمینان از تحویل، رسید مقصد را بررسی کنید.

<a id="download"></a>

## دانلود بتای ۰.۸.۳ · ساخت ۷۴

**در حال توسعه روی main** · در [وب ۰.۸.۴](services/loom_server/web/README.md#084-development-on-main) می‌توانید ضبط را داخل گفتگو بازبینی کنید، عکس را بزرگ کنید و چند پیوست را پیش از ارسال مدیریت کنید. برای خواندن متن فارسی یا انگلیسی از بخش Settings → Security & data گزینهٔ Read aloud on this device را فعال کنید. اولین پخش با eSpeak NG حدود ۱۸ مگابایت از نود می‌گیرد. لینک‌های زیر هنوز مربوط به ۰.۸.۳ هستند.

| پلتفرم | فایل نصب | امضا |
| --- | --- | --- |
| Android | [ARM64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-arm64-v8a.apk) · [ARMv7](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-armeabi-v7a.apk) · [x86_64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-x86_64.apk) | امضای انتشار |
| Windows | [x64 · EXE](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-windows-x64-installer.exe) · [Portable ZIP](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-windows-x64-portable.zip) | بدون امضا |
| macOS | [Apple Silicon](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-macos-arm64-adhoc.dmg) · [Intel](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-macos-x64-adhoc.dmg) | امضای محلی، بدون تأیید اپل |
| Linux | [x64 · tar.gz](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-linux-x64.tar.gz) | بدون امضا |

[همهٔ فایل‌های انتشار](https://github.com/0800x/Loom/releases/tag/v0.8.3) · [SHA256SUMS](https://github.com/0800x/Loom/releases/download/v0.8.3/SHA256SUMS)

**سرور شبکهٔ داخلی**　[ستاپ ویندوز](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-windows-x64-setup.exe) · [لینوکس x64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-linux-amd64-easy.tar.gz) · [لینوکس ARM64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-linux-arm64-easy.tar.gz)

### اجزای مخزن

| بخش | سورس و بیلدها |
| --- | --- |
| [Messenger](apps/loom) | [Android](https://github.com/0800x/Loom/actions/workflows/android.yml) · [Windows / macOS / Linux](https://github.com/0800x/Loom/actions/workflows/packages.yml) |
| [Home Node](services/loom_server) · 0.10.26 | [Linux x64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-linux-amd64-source-bundle.tar.gz) · [ARM64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-linux-arm64-source-bundle.tar.gz) · [Windows](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-windows-amd64-source-bundle.zip) |
| [Manager](tools/loom_node_manager) · 0.8.21 | [Linux x64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-manager-linux-amd64) · [ARM64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-manager-linux-arm64) · [Windows](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-manager-windows-amd64.exe) |
| [Node UI](apps/loom_node_ui) | سورس فلاتر |
| [Shared packages](packages) | [CI](https://github.com/0800x/Loom/actions/workflows/checks.yml) · [Docs](docs/README.md) |

**[ارتقای سرور لینوکسی موجود](release/node-upgrade.fa.md)** · [amd64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-Node-0.10.26-Manager-0.8.21-linux-amd64.zip) · [arm64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-Node-0.10.26-Manager-0.8.21-linux-arm64.zip)

**قبل از ارتقا نسخهٔ پشتیبان بگیرید.** برنامه را روی نسخهٔ قبلی نصب کنید. عبارت بازیابی به‌تنهایی تاریخچهٔ گفتگو را برنمی‌گرداند.

## اولین گفتگو

۱. کد QR سروری را که به آن اعتماد دارید اسکن کنید یا نشانی آن را وارد کنید. اثر انگشت سرور را با مدیر آن تطبیق دهید.

۲. اطلاعات بازیابی را در جای امنی نگه دارید. مخاطب را با کد QR یا نشانی کامل اضافه کنید.

۳. یک پیام کوتاه بفرستید و دریافتش را روی دستگاه مقصد بررسی کنید.

## گالری وب و نصب PWA

<img align="right" width="168" src="docs/screenshots/web-a/navigation.gif" alt="حرکت بین گفتگوها و تغییر پوسته" />

<p align="center">
  <img src="docs/screenshots/web-a/group.jpg" width="48%" alt="Group chat" />
  <img src="docs/screenshots/web-a/player.jpg" width="48%" alt="Music player" />
</p>

در مدیر نود از بخش **Services → Web client** وب را فعال کنید. در مرورگر به مسیر `/web/` روی آدرس HTTPS همان نود بروید. گواهی و هویت سرور را با مدیر بررسی کنید. در مرورگرهای سازگار از گزینهٔ نصب یا افزودن به صفحهٔ اصلی استفاده کنید.

دکمهٔ بازگشت ابتدا ابزار ویرایش و سپس پیش‌نمایش را می‌بندد. اعلان عمومی پیام فقط هنگام باز بودن صفحه کار می‌کند. بستهٔ تبدیل گفتار به متن فارسی و انگلیسی اختیاری است.

<br clear="right" />

<details>
<summary>گالری اندروید از نسخهٔ ۰.۶.۱۴</summary>

e.fa.md)

<p align="center">
  <a href="docs/screenshots/0.6.14/music-header.png"><img src="docs/screenshots/0.6.14/music-header.png" width="32%" alt="Music in Chats" /></a>
  <a href="docs/screenshots/0.6.14/dark-conversation.png"><img src="docs/screenshots/0.6.14/dark-conversation.png" width="32%" alt="Conversation" /></a>
  <a href="docs/screenshots/0.6.14/contacts.png"><img src="docs/screenshots/0.6.14/contacts.png" width="32%" alt="Search contacts" /></a>
  <br/>
  <a href="docs/screenshots/0.6.14/live-location.png"><img src="docs/screenshots/0.6.14/live-location.png" width="32%" alt="Live duration selector" /></a>
  <a href="docs/screenshots/0.6.14/gallery.png"><img src="docs/screenshots/0.6.14/gallery.png" width="32%" alt="Gallery picker" /></a>
  <a href="docs/screenshots/0.6.14/oled-settings.png"><img src="docs/screenshots/0.6.14/oled-settings.png" width="32%" alt="OLED settings" /></a>
</p>

پیش‌نمایش‌های فلاتر با حساب‌های ساختگی و نقشه</details>

## در این نسخه امتحان کنید

- **پروفایل** در موبایل آلبوم را داخل لوم انتخاب کنید و پیش‌نمایش گرد عکس را ببینید.
- **قفل** رمز چهار یا شش رقمی را روی صفحه‌کلید گرد بزنید. در صورت اشتباه روی همان صفحه دوباره امتحان کنید.
- **تماس گروهی** دکمهٔ ورود روی بنر شما را با دوربین و میکروفن خاموش وارد همان تماس می‌کند. [راهنمای سرویس رسانه](docs/group-calls.md)
- **دسکتاپ** عرض فهرست را با کشیدن جداکننده تغییر دهید. دوبار کلیک آن را بازنشانی می‌کند. با Ctrl+K جست‌وجو، با Ctrl+N گفتگوی تازه و با Ctrl+, تنظیمات را باز کنید. در مک از Command استفاده کنید.
- **ظاهر** هشت تم تازه، حالت نمایش و رنگ اصلی را با هم تغییر می‌دهند. پس‌زمینه حفظ می‌شود. در تنظیمات پوشه‌ها پیش‌نمایش تب‌ها و ترتیبشان را ببینید.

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

### شبکهٔ داخلی با IP و HTTPS

بستهٔ سبک نسخهٔ 0.10.26 برای شبکهٔ خصوصی است. Node.js، دیتابیس SQLite و ابزار ساخت گواهی همراه بسته‌اند. فایل‌ها را قبل از قطعی اینترنت بگیرید. برای کارکرد پیام‌رسان باید مسیر شبکه بین دستگاه‌ها و سرور برقرار بماند.

**ویندوز ۶۴ بیتی** · [نصب‌کنندهٔ سرور](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-windows-x64-setup.exe) امضای دیجیتال ندارد. هش فایل را با [فهرست انتشار](https://github.com/0800x/Loom/releases/download/v0.8.3/SHA256SUMS) مقایسه کنید. پس از نصب از منوی Start گزینهٔ Loom Home Node → Loom Manager را اجرا کنید.

**لینوکس x64 و ARM64** · با کاربر عادی روی توزیع جدید مبتنی بر glibc با Bash و curl و tar و coreutils اجرا کنید.

```bash
bash -c 'set -e; f=$(mktemp); curl -fsSL --connect-timeout 20 --max-time 90 --retry 3 --proto "=https" --proto-redir "=https" https://raw.githubusercontent.com/0800x/Loom/d1c1b0804e5b8dd4255324668fdf76f05d1c5ff5/easy.sh -o "$f"; echo "17442e3d9de286cd6e51883bc58244ef21ee6f3bd78a983e90310681bf7ba95f  $f" | sha256sum -c -; bash "$f" easy; rm -f "$f"' && "$HOME/.local/bin/loom-easy"
```

برای نصب آفلاین، آرشیو لینوکس را از قبل بررسی و در پوشه‌ای خصوصی و خالی استخراج کنید و داخل آن `./node --experimental-strip-types easy.mjs` را اجرا کنید.

۱. یک IPv4 خصوصی ثابت انتخاب کنید و آن را در روتر رزرو کنید. پورت TCP شمارهٔ 7483 را فقط برای دستگاه‌های مورد اعتماد باز کنید. پنجرهٔ سرور باید باز بماند.

۲. در صفحهٔ انتخاب سرور، نشانی نمایش‌داده‌شده مثل `192.168.1.20:7483` را وارد کنید. «وارد کردن گواهی HTTPS محلی» را بزنید و فقط فایل Loom-public.pem را بگیرید. کل اثر انگشت SHA-256 را از راهی مطمئن با سرور تطبیق دهید و سپس تأیید کنید. private.pem را هرگز به کسی ندهید. نصب گواهی روی سیستم‌عامل لازم نیست.

۳. بعد از درخواست ثبت‌نام، روی سرور P و Enter را بزنید. هویت درخواست‌کننده را بررسی کنید. برای تأیید نفر اول `a 1` و برای رد `r 1` را بزنید. I مشخصات اتصال را نشان می‌دهد و Q سرور را می‌بندد.

۴. برای ارتقا ابتدا سرور را ببندید و از کل پوشهٔ داده و کلیدها در `%LOCALAPPDATA%\LoomNodeData` یا `~/.local/share/loom-node-easy` پشتیبان بگیرید. نسخهٔ جدید را با همان کاربر نصب کنید. دستور اجرای مجدد لینوکس `~/.local/bin/loom-easy` است. پیش از انقضای گواهی، سرور را ببندید و از Renew certificate یا `~/.local/bin/loom-easy --renew` استفاده کنید. گواهی جدید روی همهٔ کلاینت‌ها باید دوباره تأیید شود.

### مدیریت سرور

| کار | کنسول نسخهٔ سبک ویندوز و لینوکس | مدیر نسخهٔ کامل لینوکس |
| --- | --- | --- |
| ثبت‌نام | P | Registration |
| آمار آپلود هر کاربر | U برای ۵۰۰ حساب اخیر | انتخاب کاربر در Users |
| سقف فایل رمزگذاری‌شده | L از ۱ تا ۲۰۴۸ مگابایت دودویی، سپس خروج با Q و اجرای مجدد | انتخاب اندازه در Storage و تأیید |
| بررسی تماس گروهی | نیاز به استقرار کامل دارد | Calls → Check group media service |

از نود 0.10.15 تعداد و حجم فایل‌های رمزگذاری‌شدهٔ آپلودشده به تفکیک حساب ثبت می‌شود. فایل‌های قبلی، دانلود و ترافیک پیام‌ها در این عدد نیستند. آپلود موفق تکراری هم شمرده می‌شود. محدودیت کلاینت یا پراکسی ممکن است کمتر باشد.

### ارتقای سرور قبلی لینوکس

برای تماس، [رسانهٔ گروهی](docs/group-calls.md) و ارتباط بین سرورها از استقرار کامل استفاده کنید. در نصب سبک تماس و فدراسیون غیرفعال‌اند. این نصب سرور مستقلی می‌سازد و حساب‌های Docker را منتقل نمی‌کند.

برای ارتقای خودکار با یک دستور، با یا بدون فعال بودن کانال بتا، در نصب سالم Docker Compose v2 در /opt/loom-node ابتدا از داده و تنظیمات بکاپ بگیرید و مدیر را ببندید. ابزارهای curl، unzip یا Python 3، flock و sha256sum لازم‌اند. سرویس لحظه‌ای ری‌استارت می‌شود. پوشهٔ چاپ‌شده را برای [بازگشت](release/node-upgrade.fa.md) نگه دارید.

**نود را روشن نگه دارید.** قبل از ارتقا از داده‌ها و تنظیمات پشتیبان بگیرید. اگر نود را متوقف کرده‌اید، `loom start` را اجرا کنید و با `sudo loom doctor` سلامت آن را بررسی کنید. برای بررسی قفل از `sudo lslocks | grep loom` استفاده کنید. قفل را حذف نکنید و هم‌زمان دو آپدیت اجرا نکنید.

مسیر `Keep for rollback` پیش از دانلود چاپ می‌شود. در اسکریپت قدیمی حجم `upgrade.zip` را در همان پوشه بررسی کنید. نسخهٔ زیر پیشرفت دانلود را نشان می‌دهد. در صورت قطع دانلود، بعد از خروج آپدیتر دوباره اجرا کنید.

```bash
sudo bash -c 'set -e; f=$(mktemp); curl -fsSL --connect-timeout 20 --max-time 90 --retry 3 --proto "=https" --proto-redir "=https" https://raw.githubusercontent.com/0800x/Loom/d1c1b0804e5b8dd4255324668fdf76f05d1c5ff5/easy.sh -o "$f"; echo "17442e3d9de286cd6e51883bc58244ef21ee6f3bd78a983e90310681bf7ba95f  $f" | sha256sum -c -; bash "$f" upgrade; rm -f "$f"'
```

برای فعال کردن دریافت بتاهای بعدی با دستور آپدیت، فقط اگر سیاست فعلی publisher است و Python 3 و CLI استاندارد دارید، قبل از اجرا `upgrade;` را به `upgrade-track;` تغییر دهید. برای تأیید دستی از [راهنمای مرحله‌ای](release/node-upgrade.fa.md) استفاده کنید.

[نصب سرور، دامنه و به‌روزرسانی](docs/node-setup.fa.md) · [مستندات](docs/README.md) · [مجوز](LICENSE) · [حمایت از پروژه](https://nowpayments.io/donation/loom)

[راهنمای مسیرهای ارسال](docs/messenger-guide.md) · [ساخت از سورس](README.md#build-from-source) · [آمار بازدید برای مدیران مخزن](https://github.com/0800x/Loom/graphs/traffic)

## نصب آفلاین نود مستقل

[ویندوز x64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-windows-x64-setup.exe) · [لینوکس amd64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-linux-amd64-offline.zip) · [لینوکس arm64](https://github.com/0800x/Loom/releases/download/v0.8.3/Loom-0.8.3-node-linux-arm64-offline.zip)

در ویندوز نصب‌کننده را اجرا کنید. در لینوکس با glibc جدید، فایل ZIP را استخراج کنید و با کاربر عادی `bash setup.sh` را اجرا کنید. ترمینال باید باز بماند. این نود با SQLite و بدون دانلود یا داکر اجرا می‌شود. LiveKit داخل بسته نیست و برای ارتقای نصب داکر باید از راهنمای ارتقا استفاده کنید.

در اجرای اول IP شبکهٔ داخلی را انتخاب کنید. برای افزودن نام، مثلاً `192.168.1.20 loom.home.arpa` را وارد کنید و DNS محلی را به همان IP وصل کنید. سرور گواهی یک‌ساله می‌سازد. فقط `Loom-public.pem` را از Share با فلش مطمئن منتقل کنید. هرگز `private.pem` را نفرستید. در لوم گزینهٔ **Import local HTTPS certificate** را بزنید و پیش از تأیید، کل اثر انگشت SHA-256 را با کنسول سرور تطبیق دهید. آدرس HTTPS و پورت باید با آدرس ثبت‌شده یکی باشد. پورت پیش‌فرض ۷۴۸۳ است.


## مشارکت و مجوز

در [گزارش خطا](https://github.com/0800x/Loom/issues) نسخهٔ برنامه و نود، سیستم‌عامل، نوع اتصال و مراحل بازتولید را بنویسید. کلیدها، عبارت بازیابی و متن خصوصی را حذف کنید.

[مجوز GPL-3.0-only](LICENSE) · [پدیدآورندگان](COPYRIGHT) · [منابع و تغییرات Web A](services/loom_server/web/UPSTREAM-NOTICE.md)
