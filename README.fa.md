<div align="center" dir="rtl">

<img src="assets/brand/png/loom-app-icon-1024.png" width="90" height="90" alt="Loom" />

<h1>لوم (Loom)</h1>

<p><strong>پیام‌رسان خصوصی و خودمیزبان برای وب، اندروید و دسکتاپ؛ کارآمد روی شبکهٔ داخلی و اینترنت.</strong></p>

<p dir="ltr">
  <a href="https://github.com/0800x/Loom/releases/tag/v0.8.5"><img src="https://img.shields.io/badge/Release-0.8.5_(Build_76)-087F74?style=for-the-badge" alt="0.8.5" /></a>
  <a href="https://github.com/0800x/Loom/actions/workflows/checks.yml"><img src="https://img.shields.io/github/actions/workflow/status/0800x/Loom/checks.yml?branch=main&label=Checks&style=for-the-badge" alt="Checks" /></a>
  <a href="https://github.com/0800x/Loom/commits/main"><img src="https://img.shields.io/github/last-commit/0800x/Loom?color=4462AA&label=Last_Commit&style=for-the-badge" alt="Last Commit" /></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-GPL--3.0--only-087F74?style=for-the-badge" alt="License GPL-3.0-only" /></a>
</p>

<p dir="ltr">
  <a href="https://github.com/0800x/Loom/releases"><img src="https://img.shields.io/github/downloads/0800x/Loom/total?color=087F74&label=Downloads&style=for-the-badge" alt="Downloads" /></a>
  <a href="https://github.com/0800x/Loom/stargazers"><img src="https://img.shields.io/github/stars/0800x/Loom?color=4462AA&label=Stars&style=for-the-badge" alt="Stars" /></a>
  <a href="https://github.com/0800x/Loom/network/members"><img src="https://img.shields.io/github/forks/0800x/Loom?color=087F74&label=Forks&style=for-the-badge" alt="Forks" /></a>
  <a href="https://github.com/0800x/Loom/issues"><img src="https://img.shields.io/github/issues/0800x/Loom?color=4462AA&label=Issues&style=for-the-badge" alt="Issues" /></a>
  <a href="https://github.com/0800x/Loom"><img src="https://hits.sh/github.com/0800x/Loom.svg?style=for-the-badge&label=Views&color=087F74" alt="Repository Views" /></a>
</p>

<p dir="ltr">
  <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/flutter/flutter-original.svg" width="20" height="20" title="Flutter" alt="Flutter" />&nbsp;&nbsp;
  <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/rust/rust-original.svg" width="20" height="20" title="Rust" alt="Rust" />&nbsp;&nbsp;
  <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/wasm/wasm-original.svg" width="20" height="20" title="WebAssembly (OpenMLS)" alt="WebAssembly" />&nbsp;&nbsp;
  <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/nodejs/nodejs-original.svg" width="20" height="20" title="Node.js" alt="Node.js" />&nbsp;&nbsp;
  <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/docker/docker-original.svg" width="20" height="20" title="Docker" alt="Docker" />&nbsp;&nbsp;
  <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/postgresql/postgresql-original.svg" width="20" height="20" title="PostgreSQL" alt="PostgreSQL" />&nbsp;&nbsp;
  <img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/sqlite/sqlite-original.svg" width="20" height="20" title="SQLite" alt="SQLite" />
</p>

<p dir="rtl">
  <a href="#download">دانلود کلاینت‌ها</a> &nbsp;·&nbsp;
  <a href="#host-a-home-node">راه‌اندازی و دانلود سرور</a> &nbsp;·&nbsp;
  <a href="#first-conversation">شروع سریع</a> &nbsp;·&nbsp;
  <a href="#loom-web">نسخه وب</a> &nbsp;·&nbsp;
  <a href="#security-boundaries">محدودیت‌های امنیتی</a> &nbsp;·&nbsp;
  <a href="https://t.me/LoomMessanger">انجمن تلگرام</a> &nbsp;·&nbsp;
  <a href="README.md">English</a>
</p>

</div>

---

<h2 dir="rtl"><img src="https://api.iconify.design/lucide/network.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; لوم چیست؟</h2>

<p dir="rtl">
با <strong>لوم (Loom)</strong> پیام‌رسان اختصاصی خودتان را روی سرور شخصی‌تان اجرا کنید. دو گوشی متصل به یک شبکهٔ وای‌فای می‌توانند از طریق یک لپ‌تاپ یا سرور خانگی در حال اجرای <strong>Home Node</strong> پیام‌های رمزگذاری‌شده ردوبدل کنند؛ حتی اگر اینترنت مودم به‌طور کامل قطع باشد. برای ارتباط داخل شبکه، داشتن یک آدرس محلی ثابت و روشن ماندن سرور کافی است، و برای ارتباط از بیرون شبکه تنها به یک مسیر دسترس‌پذیر به سرور مقصد نیاز دارید.
</p>

<p align="center" dir="ltr">
  <img src="docs/screenshots/web-a/loom-desktop.jpg" width="72%" alt="گفتگو در نسخه وب با پوسته تیره" />
  <img src="docs/screenshots/web-a/loom-mobile.jpg" width="21%" alt="نمای روشن در عرض موبایل" />
</p>
<p align="center" dir="rtl">
  <sub><strong>نسخهٔ وب لوم روی شاخهٔ <code>main</code></strong> — گفتگوی رمزگذاری‌شده بین دو حساب آزمایشی از طریق نود محلی (حالت تیره دسکتاپ و روشن موبایل).</sub>
</p>

<h3 dir="rtl">وضعیت قابلیت‌ها در نسخهٔ <code>0.8.5</code></h3>

<table dir="rtl" width="100%">
  <thead>
    <tr>
      <th align="right">بخش</th>
      <th align="right">امکانات آماده در بتای ۰.۸.۵</th>
      <th align="right">محدودیت‌های فعلی</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/message-square-lock.svg?color=%23087F74" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>پیام‌رسانی</strong></td>
      <td align="right">گفتگوی مستقیم رمزگذاری‌شده، گروه‌های <strong>MLS</strong> و صف نگه‌داری پیام هنگام قطعی</td>
      <td align="right">رسیدن بسته به سرور به معنی تحویل به گوشی نیست؛ علامت ساعت یعنی انتظار ارسال و رسید مقصد تحویل نهایی را تأیید می‌کند.</td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/clapperboard.svg?color=%23087F74" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>رسانه</strong></td>
      <td align="right">ضبط صدا و ویدیو، ویرایش عکس و برش ابتدا و انتهای کلیپ روی نوار زمان</td>
      <td align="right">پشتیبانی از کدک‌ها و ویرایش ویدیو به امکانات مرورگر کاربر وابسته است.</td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/wifi.svg?color=%23087F74" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>اتصال</strong></td>
      <td align="right">نود خانگی در شبکهٔ محلی بدون نیاز به اینترنت کار می‌کند</td>
      <td align="right">نسخهٔ مرورگر اتصال رادیویی DTN و اعلان در حالت بسته‌بودن صفحه ندارد.</td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/phone-call.svg?color=%23087F74" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>تماس</strong></td>
      <td align="right">سیگنالینگ تماس در آزمون‌های خودکار با موفقیت آزمایش شده است</td>
      <td align="right">پایداری انتقال زندهٔ صدا و تصویر بین دستگاه‌های فیزیکی هنوز نیاز به بررسی عملی دارد.</td>
    </tr>
  </tbody>
</table>

<table dir="rtl" width="100%">
  <tr>
    <td align="right">
      <img src="https://api.iconify.design/lucide/info.svg?color=%232F81F7" width="17" height="17" align="absmiddle" alt="" />&nbsp; <strong>نکته</strong><br />
      برای مشاهدهٔ جزئیات کامل پیاده‌سازی و نتایج آزمون‌ها به <a href="IMPLEMENTATION_STATUS.md"><strong>گزارش وضعیت پیاده‌سازی</strong></a> و <a href="services/loom_server/web/UPSTREAM-NOTICE.md"><strong>مجوزها و منابع Web A</strong></a> سر بزنید.
    </td>
  </tr>
</table>

---

<a id="download"></a>

<details dir="rtl">
<summary>اندروید ۰٫۸٫۶ و بسته‌های دسکتاپ و نود ۰٫۸٫۵</summary>
<p><a href="https://github.com/0800x/Loom/releases/tag/v0.8.6">اندروید ۰٫۸٫۶، بیلد ۷۷</a> · برای مرور فایل‌ها داخل لوم «پیوست ← فایل» را بزنید. اگر فایل دیده نمی‌شود، در برنامهٔ مبدأ اشتراک‌گذاری با لوم را بزنید و در گفتگوی مقصد «فایل اشتراکی» را انتخاب کنید. <a href="https://github.com/0800x/Loom/releases/download/v0.8.6/SHA256SUMS">هش بسته‌های اندروید</a></p>
<p><b>اندروید با امضای قبلی</b> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.6/Loom-0.8.6-arm64-v8a.apk">arm64-v8a</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.6/Loom-0.8.6-armeabi-v7a.apk">armeabi-v7a</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.6/Loom-0.8.6-x86_64.apk">x86_64</a></p>
<p><b>دسکتاپ</b> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-windows-x64-installer.exe">Windows</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-linux-x64.tar.gz">Linux</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-macos-arm64-adhoc.dmg">macOS ARM64 (ad hoc)</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-macos-x64-adhoc.dmg">macOS Intel (ad hoc)</a></p>
<p><b>نود ۰٫۱۰٫۲۷ با وب ۰٫۸٫۵</b> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-amd64-offline.zip">Linux amd64 offline</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-arm64-offline.zip">Linux arm64 offline</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-windows-x64-portable.zip">Windows portable</a></p>
<p><b>لینوکس آسان</b> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-amd64-easy.tar.gz">amd64</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-arm64-easy.tar.gz">arm64</a> &nbsp; | &nbsp; <b>مک، فایل ZIP</b> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-macos-arm64-adhoc.zip">Apple Silicon</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-macos-x64-adhoc.zip">Intel</a></p>
<p><a href="https://github.com/0800x/Loom/releases/tag/v0.8.5">همهٔ فایل‌ها و تغییرات</a> · <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/SHA256SUMS">SHA256SUMS</a> · <a href="docs/voice-0.8.5.md">آزمون‌ها و محدودیت‌ها</a></p>
<p>هش فایل SHA256SUMS برای بررسی آفلاین<br/><code dir="ltr">d5d4dcd090e38189f12c67e60d9f7b12c511d8146c2cc6e0895af9b81b06e576</code></p>
<p>شبیه‌ساز اندروید ۱۵ در RC6 پیام‌های صوتی کوتاه فارسی و انگلیسی را به متن تبدیل کرد. پیش از ارتقا پشتیبان بگیرید. تماس اندروید با وب روی دستگاه فیزیکی هنوز تأیید نشده است.</p>
</details>

<h2 dir="rtl"><img src="https://api.iconify.design/lucide/download.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; دانلود کلاینت‌ها · اندروید ۰٫۸٫۶ و دسکتاپ ۰٫۸٫۵</h2>

<table dir="rtl" width="100%">
  <tr>
    <td align="right">
      <img src="https://api.iconify.design/lucide/lightbulb.svg?color=%233FB950" width="17" height="17" align="absmiddle" alt="" />&nbsp; <strong>تازه‌های این نسخه</strong><br />
      پیش از قطع اینترنت، برنامه و بستهٔ مناسب نود را دانلود کنید. بررسی خودکار اختیاری است. برای دریافت فوری از «بررسی نسخه جدید» استفاده کنید. <a href="docs/voice-0.8.5.md">نتایج آزمون پیام صوتی</a> · نسخه‌های مک امضای موردی دارند.
    </td>
  </tr>
</table>

<table dir="rtl" width="100%">
  <thead>
    <tr>
      <th align="right">پلتفرم</th>
      <th align="right">بسته‌های قابل دانلود</th>
      <th align="right">وضعیت امضا</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="right" nowrap><img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/android/android-original.svg" width="20" height="20" align="absmiddle" alt="Android" />&nbsp; <strong>اندروید (Android)</strong></td>
      <td align="right">
        <a href="https://github.com/0800x/Loom/releases/download/v0.8.6/Loom-0.8.6-arm64-v8a.apk"><img src="https://api.iconify.design/lucide/smartphone.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <strong>ARM64</strong> (<code>.apk</code>)</a> &nbsp;·&nbsp;
        <a href="https://github.com/0800x/Loom/releases/download/v0.8.6/Loom-0.8.6-armeabi-v7a.apk"><img src="https://api.iconify.design/lucide/smartphone.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <strong>ARMv7</strong> (<code>.apk</code>)</a> &nbsp;·&nbsp;
        <a href="https://github.com/0800x/Loom/releases/download/v0.8.6/Loom-0.8.6-x86_64.apk"><img src="https://api.iconify.design/lucide/cpu.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <strong>x86_64</strong> (<code>.apk</code>)</a>
      </td>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/badge-check.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" />&nbsp; امضای انتشار</td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/windows8/windows8-original.svg" width="20" height="20" align="absmiddle" alt="Windows" />&nbsp; <strong>ویندوز (Windows)</strong></td>
      <td align="right">
        <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-windows-x64-installer.exe"><img src="https://api.iconify.design/lucide/hard-drive-download.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" /> <strong>نصب‌کننده x64</strong> (<code>.exe</code>)</a> &nbsp;·&nbsp;
        <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-windows-x64-portable.zip"><img src="https://api.iconify.design/lucide/file-archive.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" /> <strong>نسخه پرتابل</strong> (<code>.zip</code>)</a>
      </td>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/shield-off.svg?color=%23888888" width="15" height="15" align="absmiddle" alt="" />&nbsp; بدون امضا</td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/linux/linux-original.svg" width="20" height="20" align="absmiddle" alt="Linux" />&nbsp; <strong>لینوکس (Linux)</strong></td>
      <td align="right">
        <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-linux-x64.tar.gz"><img src="https://api.iconify.design/lucide/package.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" /> <strong>آرشیو x64</strong> (<code>.tar.gz</code>)</a>
      </td>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/shield-off.svg?color=%23888888" width="15" height="15" align="absmiddle" alt="" />&nbsp; بدون امضا</td>
    </tr>
  </tbody>
</table>

<p dir="ltr" align="right">
  <a href="https://github.com/0800x/Loom/releases/tag/v0.8.5"><img src="https://img.shields.io/badge/All_Release_Files-v0.8.5-087F74?style=for-the-badge&logo=github" alt="تمام فایل‌های انتشار" /></a>
  <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/SHA256SUMS"><img src="https://img.shields.io/badge/Verify-SHA256SUMS-4462AA?style=for-the-badge&logo=gnuprivacyguard&logoColor=white" alt="SHA256SUMS" /></a>
</p>

<table dir="rtl" width="100%">
  <tr>
    <td align="right">
      <img src="https://api.iconify.design/lucide/alert-circle.svg?color=%23A371F7" width="17" height="17" align="absmiddle" alt="" />&nbsp; <strong>مهم · قصد به‌روزرسانی نسخهٔ قبلی را دارید؟</strong><br />
      پیش از ارتقا نسخهٔ پشتیبان بگیرید و نسخهٔ جدید را مستقیماً روی برنامهٔ فعلی نصب کنید تا داده‌های محلی حفظ شوند. عبارت بازیابی ۲۴ کلمه‌ای تنها <strong>هویت</strong> شما را برمی‌گرداند و نمی‌تواند تاریخچهٔ گفتگو یا وضعیت ازدست‌رفتهٔ گروه‌های MLS را بازسازی کند.
    </td>
  </tr>
</table>

---

<a id="first-conversation"></a>

<h2 dir="rtl"><img src="https://api.iconify.design/lucide/rocket.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; اولین گفتگو در ۳ گام</h2>

<ol dir="rtl">
  <li><strong>اتصال به سرور مطمئن:</strong> کد QR سرور مورد اعتماد را اسکن کنید یا نشانی آن را وارد نمایید و اثر انگشت گواهی را از طریق یک کانال مطمئن با مدیر سرور تطبیق دهید.</li>
  <li><strong>ثبت‌نام و ذخیرهٔ کلید بازیابی:</strong> حساب بسازید (با نشانی شبیه <code dir="ltr">@sam:chat.example.org</code>) و اطلاعات بازیابی را در جای امن و آفلاین نگه دارید.</li>
  <li><strong>افزودن مخاطب و بررسی تحویل:</strong> مخاطب را با کد QR یا نشانی کامل اضافه کرده و پیام کوتاهی بفرستید؛ سپس اتصال مخاطب را قطع و پیام دیگری ارسال کنید تا پس از اتصال دوباره، تحویل صف‌شده را روی دستگاه مقصد ببینید.</li>
</ol>

---

<a id="loom-web"></a>

<h2 dir="rtl"><img src="https://api.iconify.design/lucide/globe.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; لوم در مرورگر (<code>Web 0.8.5</code>) و نصب PWA</h2>

<img src="docs/screenshots/web-a/navigation.gif" align="left" width="184" alt="حرکت بین گفتگوها و تغییر پوسته در نسخه وب" />

<p dir="rtl">
پس از فعال‌کردن وب در بخش <strong>Services → Web client</strong> مدیر نود، دکمهٔ اجرای بدون نصب لوم به صفحهٔ اصلی سرور اضافه می‌شود و در مسیر <code dir="ltr">/web/</code> روی نشانی HTTPS همان نود در دسترس قرار می‌گیرد (وب و دکمهٔ حمایت مالی به‌طور پیش‌فرض خاموش‌اند). گواهی و هویت سرور را با مدیر چک کنید و در مرورگرهای سازگار از گزینهٔ نصب یا افزودن به صفحهٔ اصلی (<strong>PWA</strong>) استفاده نمایید.
</p>

<ul dir="rtl">
  <li><strong>کنترل و جستجو:</strong> دکمهٔ بازگشت ابتدا ابزار ویرایش و سپس پیش‌نمایش یا صفحهٔ تنظیمات را می‌بندد. در جستجو با کلید <code>↓</code> مستقیماً روی اولین نتیجه بروید.</li>
  <li><strong>ضبط و برش ویدیو:</strong> روی میکروفن یا دوربین بزنید؛ با کشیدن به چپ لغو و با کشیدن به بالا قفل می‌شود. پیش از ارسال می‌توانید کلیپ را بازبینی کرده و ابتدا و انتهای ویدیو را روی نوار زمان ببرید.</li>
  <li><strong>اعلان و خواندن متن:</strong> در بخش <strong>Settings → Security &amp; data</strong>، اعلان عمومی پیام (بدون نمایش نام فرستنده و متن، فقط هنگام باز بودن تب) و بستهٔ اختیاری تبدیل گفتار فارسی و انگلیسی قابل فعال‌سازی است.</li>
</ul>

<table dir="rtl" width="100%">
  <tr>
    <td align="right">
      <img src="https://api.iconify.design/lucide/shield-alert.svg?color=%23F85149" width="17" height="17" align="absmiddle" alt="" />&nbsp; <strong>احتیاط امنیتی</strong><br />
      در نسخهٔ وب، <strong>کدی که کلیدهای رمزنگاری شما را مدیریت می‌کند توسط سرور نود ارسال می‌شود</strong>؛ بنابراین تنها روی نودهایی از نسخهٔ وب استفاده کنید که به گردانندهٔ آن‌ها اعتماد کامل دارید.
    </td>
  </tr>
</table>

<br clear="left" />

<h3 dir="rtl">امکانات نسخهٔ وب</h3>

<table dir="rtl" width="100%">
  <thead>
    <tr>
      <th align="right">امکانات</th>
      <th align="right">نحوهٔ استفاده و عملکرد</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/users.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>چند حساب کاربری</strong></td>
      <td align="right"><strong>منوی اصلی ← Add account.</strong> تا ۴ نشست در پایگاه‌داده‌های مجزای مرورگر ذخیره می‌شوند؛ با جابه‌جایی، صفحه بارگذاری مجدد می‌شود و تنها نشست فعال در آن تب اجراست.</td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/history.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>تاریخچه و جستجو</strong></td>
      <td align="right">در گفتگوی مستقیم برای بارگذاری پیام‌های قدیمی‌تر به بالا اسکرول کنید. جستجو در گروه روی ۵۰۰ پیام اخیر ذخیره‌شده در مرورگر انجام می‌شود.</td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/shield-check.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>گروه‌های MLS</strong></td>
      <td align="right"><strong>منوی اصلی ← New group.</strong> اعضا باید دستگاه MLS روی همان نود داشته باشند. از سرصفحهٔ گروه به اعضا، لینک دعوت، درخواست‌ها و مجوز تماس دسترسی دارید (تأیید نهایی دعوت‌نامه‌ها توسط ادمین با کلاینت بومی انجام می‌شود).</td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/video.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>تماس دوطرفه و گروهی</strong></td>
      <td align="right">از سرصفحهٔ گفتگو تماس صوتی یا تصویری برقرار کنید؛ در نودهای دارای سرویس رسانهٔ گروهی، با زدن <strong>Group call</strong> با میکروفن و دوربین خاموش وارد اتاق شوید.</td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/sliders-horizontal.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>تنظیمات محلی</strong></td>
      <td align="right"><strong>Settings → Appearance</strong> برای رنگ و پس‌زمینه؛ <strong>Security &amp; data</strong> برای قفل مرورگر؛ <strong>Data and storage</strong> برای بررسی صف ارسال و همگام‌سازی تاریخچه.</td>
    </tr>
  </tbody>
</table>

<p align="center" dir="ltr">
  <img src="docs/screenshots/web-a/group.jpg" width="48%" alt="گفتگوی گروهی در نسخه وب" />
  <img src="docs/screenshots/web-a/player.jpg" width="48%" alt="پخش‌کننده موسیقی در نسخه وب" />
</p>

<details dir="rtl">
<summary>پیش‌نمایش وب · ویرایش و ارسال عکس</summary>
<p align="center"><img src="docs/screenshots/web-a/photo-editor.gif" width="820" alt="پیش‌نمایش وب · ویرایش و ارسال عکس" /></p>
<p>هشت تصویر از اجرای واقعی مرورگر، برش عکس با نسبت ۱۶ به ۹، تنظیم نور و نقاشی را نشان می‌دهند. در دو تصویر آخر، حساب دوم عکس را دریافت و بزرگ‌نمایی می‌کند. هر دو حساب به یک نود آزمایشی محلی متصل بودند.</p>
</details>

<details dir="rtl">
<summary>وب ۰٫۸٫۵ در عرض موبایل · آلبوم، لایه‌ها و صف پخش</summary>
<p>دو عکس و یک ویدیو را با هم بفرستید. در گالری با کشیدن انگشت بین آن‌ها جابه‌جا شوید. اگر دریافت ویدیو قطع شد، از همان‌جا دوباره تلاش کنید یا فایل اصلی را ذخیره کنید.</p>
<p align="center" dir="ltr">
  <img src="docs/screenshots/web-a/0.8.5/album-preview.jpg" width="30%" alt="پیش‌نمایش سه پیوست" />
  <img src="docs/screenshots/web-a/0.8.5/album-sent.jpg" width="30%" alt="آلبوم بعد از باز کردن دوبارهٔ گفتگو" />
  <img src="docs/screenshots/web-a/0.8.5/album-video.jpg" width="30%" alt="پخش ویدیو در آلبوم" />
</p>
<p>در ویرایشگر روی استیکر بزنید و با دو انگشت اندازه‌اش را تغییر دهید. در صف پخش، تصویر هر قطعه کنار نام آن می‌ماند، حتی وقتی قطعهٔ بعدی کاور ندارد.</p>
<p align="center" dir="ltr">
  <img src="docs/screenshots/web-a/0.8.5/layers.jpg" width="30%" alt="تغییر اندازهٔ استیکر با دو انگشت" />
  <img src="docs/screenshots/web-a/0.8.5/music-list.jpg" width="30%" alt="صف پخش و تصویر آلبوم" />
</p>
<p><em>این تصاویر در کرومیوم با عرض ۳۶۰ پیکسل، نود محلی، حساب آزمایشی و رسانه‌های ساختگی ثبت شده‌اند.</em></p>
</details>

<details dir="rtl">
<summary>پیش‌نمایش نسخهٔ در حال توسعه · مخاطبان در موبایل</summary>
<p align="center"><img src="docs/screenshots/web-a/contacts-mobile.png" width="260" alt="پیش‌نمایش نسخهٔ در حال توسعه · مخاطبان در موبایل" /></p>
<p>با نام، نشانی یا شناسهٔ هویت جست‌وجو کنید. جست‌وجو شکل‌های فارسی و عربی «ک» و «ی» را یکسان در نظر می‌گیرد. در موبایل با دکمهٔ بازگشت از فرم افزودن مخاطب به فهرست برمی‌گردید. این تصویر در کرومیوم با حساب‌های آزمایشی روی نود محلی ثبت شده است.</p>
</details>

<details dir="rtl">
<summary>۰٫۸٫۵ · پیام صوتی و تبدیل محلی گفتار در اندروید و وب</summary>
<h4>اندروید · فلاتر، بیلد ۷۶</h4>
<p align="center"><img src="docs/screenshots/development/voice-closed-fa.png" width="330" alt="پیام صوتی سه‌ثانیه‌ای" />
<img src="docs/screenshots/development/voice-expanded-fa.png" width="330" alt="متن فارسی درون پیام" /></p>
<p align="center"><img src="docs/screenshots/development/voice-fa.gif" width="330" alt="دو حالت نمایش پیام صوتی" /></p>
<p>این تصاویر خروجی ویجت‌های واقعی فلاتر با متن و موج نمونه‌اند. GIF دو حالت آزمون را نشان می‌دهد. این بخش ضبط گوشی یا معیار دقت تشخیص گفتار نیست.</p>
<h4>وب · فارسی و انگلیسی</h4>
<p align="center"><img src="docs/screenshots/web-a/persian-closed.png" width="220" alt="فارسی · پیام صوتی" />
<img src="docs/screenshots/web-a/persian-transcript.png" width="220" alt="فارسی · متن باز" />
<img src="docs/screenshots/web-a/persian-dark.png" width="220" alt="فارسی · حالت تیره" /></p>
<p align="center"><img src="docs/screenshots/web-a/english-closed.png" width="220" alt="انگلیسی · پیام صوتی" />
<img src="docs/screenshots/web-a/english-transcript.png" width="220" alt="انگلیسی · متن باز" />
<img src="docs/screenshots/web-a/english-dark.png" width="220" alt="انگلیسی · حالت تیره" /></p>
<p align="center"><img src="docs/screenshots/web-a/persian-voice.gif" width="260" alt="ضبط و تبدیل محلی گفتار فارسی در کرومیوم" /></p>
<p>مرورگر برای این آزمایش دو نمونهٔ صدای انسانی را از ورودی مجازی دریافت کرد. مدل واقعی TinyASR روی همان دستگاه اجرا شد. با دکمهٔ →A زبان را انتخاب کنید. پس از دریافت بسته، باز و بسته کردن متن به پردازش دوباره نیاز ندارد.</p>
<p>نود ۰٫۱۰٫۲۶ با بستهٔ مدل سازگار است. در نسخهٔ ۰٫۱۰٫۲۷ بسته به‌صورت پیش‌فرض در ساخت Docker قرار می‌گیرد. <a href="docs/voice-0.8.5.md">منبع نمونه‌ها، بررسی فایل‌ها و رفع خطا</a> · <a href="docs/security-0.8.5.md">محدودیت‌های امنیتی</a></p>
</details>
<p align="center" dir="rtl">
  <sub>اجزای رابط کاربری از <a href="services/loom_server/web/UPSTREAM-NOTICE.md">Telegram Web A</a> اقتباس شده‌اند، اما تمام حساب‌ها، قالب پیام‌ها، گروه‌های MLS و تماس‌ها اختصاصی لوم هستند (امکان ورود به تلگرام وجود ندارد).</sub>
</p>

<details dir="rtl">
<summary><img src="https://api.iconify.design/lucide/images.svg?color=%23087F74" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>رابط کاربری موبایل و دسکتاپ</strong></summary>

<br />

<p align="center" dir="ltr">
  <img src="docs/screenshots/development/mobile-music-header-en.png" width="32%" alt="موسیقی در فهرست گفتگوها" />
  <img src="docs/screenshots/development/mobile-dark-conversation-en.png" width="32%" alt="گفتگو با پوستهٔ تیره" />
  <img src="docs/screenshots/development/mobile-contacts-en.png" width="32%" alt="جستجوی مخاطبان" />
  <br />
  <img src="docs/screenshots/development/mobile-live-location-en.png" width="32%" alt="اشتراک موقعیت زنده" />
  <img src="docs/screenshots/development/mobile-gallery-en.png" width="32%" alt="انتخاب رسانه" />
  <img src="docs/screenshots/development/mobile-oled-settings-en.png" width="32%" alt="تنظیمات OLED" />
  <br />
  <img src="docs/screenshots/development/desktop-dark-conversation-en.png" width="96%" alt="گفتگو و مشخصات مخاطب در دسکتاپ" />
</p>
<p align="center"><sub>رابط فلاتر در ابعاد موبایل و دسکتاپ با حساب‌ها و نقشهٔ آزمایشی. این تصاویر از اجرای تست ویجت‌ها به دست آمده‌اند و عملکرد روی دستگاه واقعی را تأیید نمی‌کنند. <a href="https://github.com/0800x/Loom/actions/runs/52907843471">7d6ea28</a></sub></p>
<p align="center">
  <a href="docs/screenshots/development/mobile-player-en.png">پخش‌کنندهٔ موبایل</a> ·
  <a href="docs/screenshots/development/desktop-light-music-player-en.png">صف موسیقی دسکتاپ</a> ·
  <a href="https://github.com/0800x/Loom/actions/runs/52909111901/job/163802101805">541b154</a>
</p>

</details>

<details dir="rtl">
<summary><img src="https://api.iconify.design/lucide/sparkles.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>قابلیت‌هایی که می‌توانید در نسخهٔ بومی امتحان کنید</strong></summary>

<br />

<ul dir="rtl">
  <li><strong>پروفایل و قفل برنامه:</strong> در موبایل آلبوم را از داخل لوم انتخاب کنید و برش گرد عکس را ببینید. رمز ۴ یا ۶ رقمی را روی صفحه‌کلید دایره‌ای بزنید و در صورت خطا روی همان صفحه دوباره امتحان کنید.</li>
  <li><strong>تماس و گروه‌ها:</strong> در گروه روی آیکون تلفن بزنید (مدیر می‌تواند شروع تماس را برای همه باز کند). دکمهٔ ورود روی بنر شما را با دوربین و میکروفن خاموش وارد تماس می‌کند (<a href="docs/group-calls.md">راهنمای سرویس رسانه</a>).</li>
  <li><strong>دسکتاپ و شخصی‌سازی:</strong> عرض فهرست گفتگوها را با کشیدن جداکننده تغییر دهید (دوبار کلیک آن را بازنشانی می‌کند). از <code dir="ltr">Ctrl+K</code> برای جستجو، <code dir="ltr">Ctrl+N</code> برای گفتگوی جدید و <code dir="ltr">Ctrl+,</code> برای تنظیمات استفاده کنید (در مک با <code dir="ltr">Command</code>). هشت تم تازه حالت نمایش و رنگ اصلی را با حفظ پس‌زمینه تغییر می‌دهند.</li>
  <li><strong>مخاطبین و گفتگو:</strong> انگشت خود را روی نوار حروف سمت راست بکشید یا نام و نشانی را جستجو کنید. از دکمهٔ تلفن برای تماس صوتی و منوی سه‌نقطه برای جستجو یا تماس تصویری استفاده کنید.</li>
  <li><strong>موسیقی، موقعیت و رسانه:</strong> جای پخش‌کنندهٔ موسیقی را در تنظیمات ظاهر روی «بالا» بگذارید؛ آهنگ‌های دانلودشده از حافظه پخش می‌شوند و در پنجرهٔ بازتر دسکتاپ صف پخش دیده می‌شود. کلید موقعیت زنده را روی نقشه امتحان کنید، پیش‌نمایش عکس‌های جدید را پیش از دانلود ببینید و با نگه داشتن روی گیف، «ذخیره به‌عنوان گیف» را بزنید.</li>
</ul>

</details>

---

<a id="host-a-home-node"></a>

<h2 dir="rtl"><img src="https://api.iconify.design/lucide/server.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; راه‌اندازی سرور و دانلود بسته‌های نود</h2>

<p dir="rtl">بسته به زیرساخت و نیاز خود، یکی از مدل‌های زیر را انتخاب کنید:</p>

<table dir="rtl" width="100%">
  <thead>
    <tr>
      <th align="right">روش استقرار</th>
      <th align="right">مناسب چه زمانی است؟</th>
      <th align="right">راهنماها</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="right" nowrap><img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/sqlite/sqlite-original.svg" width="18" height="18" align="absmiddle" alt="SQLite" />&nbsp; <strong>سرور سبک شبکهٔ داخلی (ویندوز / لینوکس)</strong></td>
      <td align="right">سرور کم‌حجم با SQLite، Node.js و ابزار ساخت گواهی؛ بدون داکر و بدون دانلود هنگام نصب آفلاین (تماس و فدراسیون غیرفعال‌اند).</td>
      <td align="right" nowrap><a href="docs/node-setup.fa.md">راهنمای فارسی</a> · <a href="docs/node-setup.md">English</a></td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/docker/docker-original.svg" width="18" height="18" align="absmiddle" alt="Docker" />&nbsp; <strong>استقرار کامل لینوکس (Docker)</strong></td>
      <td align="right">سرور کامل با PostgreSQL، ذخیرهٔ اشیا، ارتباط بین سرورها (فدراسیون) و سرویس تماس گروهی LiveKit.</td>
      <td align="right" nowrap><a href="services/loom_server/deploy/README.md">راهنمای استقرار</a> · <a href="docs/group-calls.md">تماس گروهی</a></td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/linux/linux-original.svg" width="18" height="18" align="absmiddle" alt="Linux" />&nbsp; <strong>ارتقای سرور لینوکسی موجود</strong></td>
      <td align="right">به‌روزرسانی امن و بازگشت به نسخهٔ قبلی با حفظ هویت رمزنگاری‌شدهٔ سرور.</td>
      <td align="right" nowrap><a href="release/node-upgrade.fa.md">ارتقا و بازگشت</a> · <a href="docs/node-manager.md">مدیریت نود</a></td>
    </tr>
  </tbody>
</table>

<h3 dir="rtl"><img src="https://api.iconify.design/lucide/hard-drive.svg?color=%234462AA" width="18" height="18" align="absmiddle" alt="" />&nbsp; دانلود سرور شبکهٔ داخلی و نصب آفلاین</h3>

<p dir="rtl">پیش از انتقال فایل‌ها به شبکهٔ خصوصی، هش را با <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/SHA256SUMS"><code>SHA256SUMS</code></a> مقایسه کنید:</p>

<table dir="rtl" width="100%">
  <thead>
    <tr>
      <th align="right">سیستم‌عامل و معماری</th>
      <th align="right">بستهٔ نصب آسان (<code>Easy</code>)</th>
      <th align="right">بستهٔ مستقل کاملاً آفلاین (<code>Offline</code>)</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="right" nowrap><img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/windows8/windows8-original.svg" width="18" height="18" align="absmiddle" alt="Windows" />&nbsp; <strong>ویندوز ۶۴ بیتی (x64)</strong></td>
      <td align="right"><a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-windows-x64-setup.exe"><img src="https://api.iconify.design/lucide/hard-drive-download.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" /> <strong>نصب‌کننده سرور</strong> (<code>.exe</code>)</a></td>
      <td align="right"><a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-windows-x64-setup.exe"><img src="https://api.iconify.design/lucide/hard-drive-download.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" /> <strong>نصب‌کننده آفلاین</strong> (<code>.exe</code>)</a></td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/linux/linux-original.svg" width="18" height="18" align="absmiddle" alt="Linux" />&nbsp; <strong>لینوکس amd64 / x64</strong></td>
      <td align="right"><a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-amd64-easy.tar.gz"><img src="https://api.iconify.design/lucide/package.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <strong>بسته Easy لینوکس x64</strong> (<code>.tar.gz</code>)</a></td>
      <td align="right"><a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-amd64-offline.zip"><img src="https://api.iconify.design/lucide/file-archive.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <strong>بسته آفلاین amd64</strong> (<code>.zip</code>)</a></td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/linux/linux-original.svg" width="18" height="18" align="absmiddle" alt="Linux ARM64" />&nbsp; <strong>لینوکس ARM64</strong></td>
      <td align="right"><a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-arm64-easy.tar.gz"><img src="https://api.iconify.design/lucide/package.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <strong>بسته Easy لینوکس ARM64</strong> (<code>.tar.gz</code>)</a></td>
      <td align="right"><a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-arm64-offline.zip"><img src="https://api.iconify.design/lucide/file-archive.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <strong>بسته آفلاین arm64</strong> (<code>.zip</code>)</a></td>
    </tr>
  </tbody>
</table>

<h3 dir="rtl"><img src="https://api.iconify.design/lucide/layers.svg?color=%234462AA" width="18" height="18" align="absmiddle" alt="" />&nbsp; بسته‌های سورس سرور، مدیر نود و آرشیوهای ارتقا</h3>

<table dir="rtl" width="100%">
  <thead>
    <tr>
      <th align="right">بخش</th>
      <th align="right">سورس و فایل‌های سرور</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="right" nowrap><img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/nodejs/nodejs-original.svg" width="17" height="17" align="absmiddle" alt="Node.js" />&nbsp; <a href="services/loom_server"><strong>Home Node</strong></a> (<code>0.10.27</code>)</td>
      <td align="right">
        <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-amd64-source-bundle.tar.gz"><img src="https://api.iconify.design/lucide/package.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <strong>لینوکس x64</strong> (<code>.tar.gz</code>)</a> &nbsp;·&nbsp;
        <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-linux-arm64-source-bundle.tar.gz"><img src="https://api.iconify.design/lucide/package.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <strong>لینوکس ARM64</strong> (<code>.tar.gz</code>)</a> &nbsp;·&nbsp;
        <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-node-windows-amd64-source-bundle.zip"><img src="https://api.iconify.design/lucide/file-archive.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" /> <strong>ویندوز</strong> (<code>.zip</code>)</a>
      </td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/rust/rust-original.svg" width="17" height="17" align="absmiddle" alt="Rust" />&nbsp; <a href="tools/loom_node_manager"><strong>Node Manager</strong></a> (<code>0.8.21</code>)</td>
      <td align="right">
        <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-manager-linux-amd64"><img src="https://api.iconify.design/lucide/terminal.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <strong>لینوکس x64</strong></a> &nbsp;·&nbsp;
        <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-manager-linux-arm64"><img src="https://api.iconify.design/lucide/terminal.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <strong>لینوکس ARM64</strong></a> &nbsp;·&nbsp;
        <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-0.8.5-manager-windows-amd64.exe"><img src="https://api.iconify.design/lucide/terminal-square.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" /> <strong>ویندوز</strong> (<code>.exe</code>)</a>
      </td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/docker/docker-original.svg" width="17" height="17" align="absmiddle" alt="Docker" />&nbsp; <a href="release/node-upgrade.fa.md"><strong>بسته‌های ارتقای سرور لینوکس</strong></a></td>
      <td align="right">
        <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-Node-0.10.27-Manager-0.8.21-linux-amd64.zip"><img src="https://api.iconify.design/lucide/arrow-up-circle.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <strong>ارتقای amd64</strong> (<code>.zip</code>)</a> &nbsp;·&nbsp;
        <a href="https://github.com/0800x/Loom/releases/download/v0.8.5/Loom-Node-0.10.27-Manager-0.8.21-linux-arm64.zip"><img src="https://api.iconify.design/lucide/arrow-up-circle.svg?color=%23087F74" width="15" height="15" align="absmiddle" alt="" /> <strong>ارتقای arm64</strong> (<code>.zip</code>)</a>
      </td>
    </tr>
  </tbody>
</table>

<h3 dir="rtl">نصب سریع و آفلاین در شبکهٔ داخلی</h3>

<h4 dir="rtl">الف) نصب سریع آنلاین (پیش از قطع اینترنت)</h4>

<ul dir="rtl">
  <li><strong>ویندوز ۶۴ بیتی:</strong> فایل نصبی را اجرا کنید (امضای دیجیتال ندارد؛ حتماً هش را با <code>SHA256SUMS</code> چک کنید) و از منوی Start گزینهٔ <code dir="ltr">Loom Home Node → Loom Manager</code> را اجرا نمایید.</li>
  <li><strong>لینوکس x64 و ARM64:</strong> با کاربر عادی روی توزیع جدید مبتنی بر <code dir="ltr">glibc</code> (دارای <code dir="ltr">Bash</code>، <code dir="ltr">curl</code>، <code dir="ltr">tar</code> و <code dir="ltr">coreutils</code>) دستور زیر را بزنید:</li>
</ul>

<div dir="ltr">

```bash
bash -c 'set -e; f=$(mktemp); curl -fsSL --connect-timeout 20 --max-time 90 --retry 3 --proto "=https" --proto-redir "=https" https://raw.githubusercontent.com/0800x/Loom/4eec0bd8ee1c97ef7551876970eb7e08f644de55/easy.sh -o "$f"; echo "bedb08f93b7e9d707a9f1009d330eb704b11832cba73af45d49ee1dc531c3989  $f" | sha256sum -c -; bash "$f" easy; rm -f "$f"' && "$HOME/.local/bin/loom-easy"
```

</div>

<p dir="rtl"><em>(برای نصب آفلاین بستهٔ <code>easy</code>، آرشیو لینوکس را از قبل بررسی و در پوشه‌ای خالی استخراج کنید و سپس <code dir="ltr">./node --experimental-strip-types easy.mjs</code> را اجرا نمایید.)</em></p>

<h4 dir="rtl">ب) نصب کاملاً آفلاین نود مستقل (<code>Standalone</code>)</h4>

<p dir="rtl">روی ویندوز نصب‌کننده را اجرا کنید. در لینوکس با <code dir="ltr">glibc</code> جدید، فایل ZIP آفلاین را در پوشه‌ای خصوصی استخراج کرده و با کاربر عادی اجرا کنید (پنجرهٔ ترمینال باید باز بماند):</p>

<div dir="ltr">

```sh
bash setup.sh --web-on
```

</div>

<ul dir="rtl">
  <li><strong>وب و دامنهٔ شبکه:</strong> با <code dir="ltr">--web-off</code> دسترسی به کلاینت‌های بومی محدود می‌شود (و در کنسول با کلید <strong>W</strong> تغییر می‌کند). این نود با SQLite کار می‌کند، فاقد LiveKit است و نمی‌تواند نصب داکر را ارتقا دهد.</li>
  <li><strong>آدرس ثابت و گواهی HTTPS (پورت <code>7483</code>):</strong> یک IPv4 خصوصی ثابت در روتر رزرو کنید (برای نام دامنهٔ محلی، مثلاً <code dir="ltr">192.168.1.20 loom.home.arpa</code> وارد کرده و DNS محلی را وصل کنید). تنها فایل <code dir="ltr">Loom-public.pem</code> را از پوشهٔ <code>Share</code> با فلش مطمئن به دستگاه‌ها بدهید و پیش از تأیید در <strong>Import local HTTPS certificate</strong>، کل اثر انگشت SHA-256 را با سرور تطبیق دهید. <strong><code dir="ltr">private.pem</code> را هرگز از سرور خارج نکنید.</strong></li>
  <li><strong>تأیید ثبت‌نام در کنسول:</strong> پس از درخواست ثبت‌نام روی سرور <code>P</code> و <code>Enter</code> بزنید؛ برای تأیید نفر اول <code dir="ltr">a 1</code> و برای رد <code dir="ltr">r 1</code> را وارد کنید (<code>I</code> مشخصات اتصال را نمایش می‌دهد و <code>Q</code> سرور را می‌بندد).</li>
  <li><strong>پشتیبان‌گیری و تمدید گواهی:</strong> پیش از ارتقا سرور را ببندید و از <code dir="ltr">%LOCALAPPDATA%\LoomNodeData</code> (ویندوز) یا <code dir="ltr">~/.local/share/loom-node-easy</code> (لینوکس) بکاپ بگیرید. برای تمدید گواهی از <code>Renew certificate</code> یا <code dir="ltr">~/.local/bin/loom-easy --renew</code> استفاده کنید (گواهی جدید باید روی کلاینت‌ها دوباره تأیید شود).</li>
</ul>

<h3 dir="rtl">مدیریت سرور (مقایسهٔ نسخهٔ سبک و کامل)</h3>

<table dir="rtl" width="100%">
  <thead>
    <tr>
      <th align="right">عملیات</th>
      <th align="right">کنسول نسخهٔ سبک (ویندوز و لینوکس)</th>
      <th align="right">مدیر نسخهٔ کامل لینوکس</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/user-plus.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" />&nbsp; <strong>ثبت‌نام</strong></td>
      <td align="right">کلید <code>P</code></td>
      <td align="right">بخش <code>Registration</code></td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/bar-chart-3.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" />&nbsp; <strong>آمار آپلود کاربران</strong></td>
      <td align="right">کلید <code>U</code> (برای ۵۰۰ حساب اخیر)</td>
      <td align="right">انتخاب کاربر در <code>Users</code></td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/hard-drive-upload.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" />&nbsp; <strong>سقف حجم فایل رمزگذاری‌شده</strong></td>
      <td align="right">کلید <code>L</code> (۱ تا ۲۰۴۸ مگابایت دودویی، سپس خروج با <code>Q</code> و اجرای مجدد)</td>
      <td align="right">انتخاب اندازه در <code>Storage</code> و تأیید</td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/phone-call.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" />&nbsp; <strong>بررسی تماس گروهی</strong></td>
      <td align="right">نیاز به استقرار کامل دارد</td>
      <td align="right"><span dir="ltr">Calls → Check group media service</span></td>
    </tr>
  </tbody>
</table>

<p dir="rtl"><sub>از نود <code>0.10.15</code> به بعد، تعداد و حجم فایل‌های رمزگذاری‌شدهٔ آپلودشده به تفکیک حساب ثبت می‌شود (فایل‌های قبلی، دانلودها و ترافیک متنی در این آمار لحاظ نمی‌شوند).</sub></p>

<a id="upgrade"></a>

<details dir="rtl">
<summary><img src="https://api.iconify.design/lucide/refresh-cw.svg?color=%23087F74" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>ارتقای یک‌دستوری سرور Docker Compose v2 در <code dir="ltr">/opt/loom-node</code></strong></summary>

<br />

<table dir="rtl" width="100%">
  <tr>
    <td align="right">
      <img src="https://api.iconify.design/lucide/octagon-alert.svg?color=%23F85149" width="17" height="17" align="absmiddle" alt="" />&nbsp; <strong>احتیاط پیش از ارتقا</strong><br />
      <strong>نود را روشن نگه دارید و پیش از ارتقا از داده‌ها و تنظیمات بکاپ بگیرید.</strong> اگر نود متوقف است، <code dir="ltr">loom start</code> بزنید و با <code dir="ltr">sudo loom doctor</code> سلامت آن را چک کنید (ابزارهای <code dir="ltr">curl</code>، <code dir="ltr">unzip</code> یا Python 3، <code dir="ltr">flock</code> و <code dir="ltr">sha256sum</code> لازم‌اند). برای بررسی قفل از <code dir="ltr">sudo lslocks | grep loom</code> استفاده کنید و منتظر پایان آپدیتر بمانید؛ قفل را دستی پاک نکنید و هم‌زمان دو آپدیت اجرا نکنید. مسیر <code dir="ltr">Keep for rollback</code> پیش از دانلود چاپ می‌شود؛ آن را برای <a href="release/node-upgrade.fa.md">بازگشت به نسخهٔ قبلی</a> نگه دارید.
    </td>
  </tr>
</table>

<div dir="ltr">

```bash
sudo bash -c 'set -e; f=$(mktemp); curl -fsSL --connect-timeout 20 --max-time 90 --retry 3 --proto "=https" --proto-redir "=https" https://raw.githubusercontent.com/0800x/Loom/4eec0bd8ee1c97ef7551876970eb7e08f644de55/easy.sh -o "$f"; echo "bedb08f93b7e9d707a9f1009d330eb704b11832cba73af45d49ee1dc531c3989  $f" | sha256sum -c -; bash "$f" upgrade; rm -f "$f"'
```

</div>

<p dir="rtl"><em>(برای دریافت بتاهای بعدی با همین دستور — در صورت داشتن Python 3 و CLI استاندارد — عبارت <code dir="ltr">upgrade;</code> را به <code dir="ltr">upgrade-track;</code> تغییر دهید.)</em></p>

</details>

---

<a id="architecture"></a>

<h2 dir="rtl"><img src="https://api.iconify.design/lucide/wrench.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; مسیریابی پیام‌ها و عیب‌یابی</h2>

<h3 dir="rtl">پیام‌ها چگونه جابه‌جا می‌شوند؟</h3>

<p dir="rtl">
در <strong>نسخهٔ وب</strong>، پیام‌های مستقیم پیش از ورود به صف پایدار <code>IndexedDB</code> در مرورگر رمزگذاری می‌شوند و عملیات گروه‌ها در ماژول محلی <strong>OpenMLS WebAssembly</strong> انجام می‌گیرد. در <strong>اندروید</strong>، دستگاه‌های نزدیک و سازگار می‌توانند بسته‌های رمزگذاری‌شده را میان خود جابه‌جا کنند (وابسته به مجوزها، سخت‌افزار و مسیر ارتباطی)، اما پذیرش بسته توسط واسطه به معنی تحویل نهایی به گیرنده نیست و گفتگوی مستقیم بین دو سرور نیاز به تأیید مسیر از سوی مدیران هر دو سرور دارد.
</p>

<h3 dir="rtl">اگر ارسال پیام متوقف شد:</h3>

<table dir="rtl" width="100%">
  <thead>
    <tr>
      <th align="right">نشانهٔ خطا</th>
      <th align="right">اولین بررسی</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/clock.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>علامت ساعت روی پیام وب باقی می‌ماند</strong></td>
      <td align="right">دسترس‌پذیری نود را بررسی کرده و تب مرورگر را باز نگه دارید. پیام‌های رمزگذاری‌شده از <code>IndexedDB</code> دوباره تلاش می‌کنند، اما مخاطب جدید یا فهرست دستگاه منقضی‌شده ابتدا به استعلام آنلاین کلید نیاز دارد.</td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/paperclip.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>متن می‌رود اما فایل پیوست خطا می‌دهد</strong></td>
      <td align="right">سقف حجم آپلود و فضای خالی دیسک سرور را چک کنید؛ فایل رمزگذاری‌شده باید پیش از ارجاع در پیام به‌طور کامل آپلود شود.</td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/folder-x.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>مرورگر جدید تاریخچهٔ گروه را ندارد</strong></td>
      <td align="right">از یکی از مدیران گروه بخواهید این دستگاه را به گروه MLS اضافه کند؛ همگام‌سازی پیام‌های مستقیم قادر به بازسازی پیام خوش‌آمدگویی MLS نیست.</td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/phone-off.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>چت گروهی کار می‌کند اما تماس برقرار نمی‌شود</strong></td>
      <td align="right">وضعیت سرویس رسانهٔ گروهی، مسیر وب‌سوکت <code>/conference</code> و پورت‌های رسانه را بررسی کنید (<a href="docs/group-calls.md">راهنمای تماس گروهی</a>).</td>
    </tr>
  </tbody>
</table>

<p dir="ltr" align="right">
  <a href="docs/messenger-guide.md"><img src="https://img.shields.io/badge/Guide-مسیرهای_ارسال-087F74?style=for-the-badge" alt="راهنمای مسیرهای ارسال" /></a>
  <a href="docs/delivery-v2.md"><img src="https://img.shields.io/badge/Architecture-Delivery_v2-4462AA?style=for-the-badge" alt="معماری تحویل پیام" /></a>
  <a href="docs/compatibility.md"><img src="https://img.shields.io/badge/Matrix-Compatibility-087F74?style=for-the-badge" alt="سازگاری" /></a>
</p>

---

<a id="security-boundaries"></a>

<h2 dir="rtl"><img src="https://api.iconify.design/lucide/shield-alert.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; محدودیت‌های امنیتی نسخهٔ آزمایشی</h2>

<table dir="rtl" width="100%">
  <tr>
    <td align="right">
      <img src="https://api.iconify.design/lucide/alert-triangle.svg?color=%23D29922" width="17" height="17" align="absmiddle" alt="" />&nbsp; <strong>هشدار امنیتی نسخهٔ بتا — برای آزمایش از گفتگوهای غیرحساس استفاده کنید</strong><br />
      لوم هنوز ممیزی امنیتی مستقل از سوی شخص ثالث نداشته است؛ گردانندهٔ سرور می‌تواند زمان فعالیت و اطلاعات مسیریابی را مشاهده کند؛ پیام مستقیم فعلاً محرمانگی پیشرو (Forward Secrecy) و Post-Compromise Security ندارد و عبارت بازیابی تاریخچهٔ گفتگو یا وضعیت رمزنگاری ازدست‌رفتهٔ گروه را برنمی‌گرداند. بررسی اختیاری آپدیت در کلاینت مستقیماً به گیت‌هاب متصل می‌شود.
    </td>
  </tr>
</table>

<table dir="rtl" width="100%">
  <thead>
    <tr>
      <th align="right">سند فنی</th>
      <th align="right">مسیر</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/file-warning.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>مدل تهدید (Threat Model)</strong></td>
      <td align="right"><a href="docs/threat-model.md"><code>docs/threat-model.md</code></a></td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/lock.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>راهنمای امنیت و عملیات سرور</strong></td>
      <td align="right"><a href="docs/security-and-operations.md"><code>docs/security-and-operations.md</code></a></td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/key-round.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>مشخصات گروه‌های MLS v1</strong></td>
      <td align="right"><a href="docs/groups-mls-v1.md"><code>docs/groups-mls-v1.md</code></a></td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/headset.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>معماری تماس‌ها</strong></td>
      <td align="right"><a href="docs/calling.md"><code>docs/calling.md</code></a></td>
    </tr>
  </tbody>
</table>

---

<h2 dir="rtl"><img src="https://api.iconify.design/lucide/git-pull-request.svg?color=%23087F74" width="22" height="22" align="absmiddle" alt="" />&nbsp; گزارش خطا، ساخت از سورس و مشارکت</h2>

<p dir="rtl">
اگر برنامه بسته شد یا پیام در صف ماند، گزارش تشخیصی را از <strong>تنظیمات ← دربارهٔ لوم</strong> کپی کنید و در <a href="https://github.com/0800x/Loom/issues"><strong>ثبت خطا (Issues)</strong></a> همراه با نسخهٔ برنامه و نود، سیستم‌عامل، نوع اتصال و کوتاه‌ترین مراحل بازتولید بفرستید. <strong>پیش از ارسال، متن گفتگو، نشانی حساب، کلیدها، توکن‌ها و عبارت بازیابی را پاک کنید.</strong>
</p>

<details dir="rtl">
<summary><img src="https://api.iconify.design/lucide/folder-tree.svg?color=%23087F74" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>ساختار مخزن، ساخت از سورس و گردش‌کارهای CI</strong></summary>

<br />

<table dir="rtl" width="100%">
  <thead>
    <tr>
      <th align="right">بخش</th>
      <th align="right">سورس و گردش‌کارها</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="right" nowrap><img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/flutter/flutter-original.svg" width="15" height="15" align="absmiddle" alt="Flutter" />&nbsp; <a href="apps/loom"><strong>پیام‌رسان (Messenger)</strong></a></td>
      <td align="right"><a href="https://github.com/0800x/Loom/actions/workflows/android.yml">بیلد اندروید</a> &nbsp;·&nbsp; <a href="https://github.com/0800x/Loom/actions/workflows/packages.yml">بیلد ویندوز / مک / لینوکس</a> &nbsp;·&nbsp; <a href="README.md#build-from-source">راهنمای ساخت از سورس</a></td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://cdn.jsdelivr.net/gh/devicons/devicon@latest/icons/flutter/flutter-original.svg" width="15" height="15" align="absmiddle" alt="Flutter" />&nbsp; <a href="apps/loom_node_ui"><strong>رابط گرافیکی نود (Node UI)</strong></a></td>
      <td align="right">سورس فلاتر</td>
    </tr>
    <tr>
      <td align="right" nowrap><img src="https://api.iconify.design/lucide/boxes.svg?color=%234462AA" width="15" height="15" align="absmiddle" alt="" />&nbsp; <a href="packages"><strong>پکیج‌های مشترک</strong></a></td>
      <td align="right"><a href="https://github.com/0800x/Loom/actions/workflows/checks.yml">آزمون‌های CI</a> &nbsp;·&nbsp; <a href="docs/README.md">فهرست مستندات</a> &nbsp;·&nbsp; <a href="https://github.com/0800x/Loom/graphs/traffic">آمار بازدید مدیران مخزن</a></td>
    </tr>
  </tbody>
</table>

</details>

<p dir="ltr" align="right">
  <a href="docs/node-setup.fa.md"><img src="https://img.shields.io/badge/Setup-نصب_سرور_و_دامنه-087F74?style=for-the-badge" alt="نصب سرور و دامنه" /></a>
  <a href="docs/README.md"><img src="https://img.shields.io/badge/Docs-مستندات-4462AA?style=for-the-badge&logo=readthedocs&logoColor=white" alt="مستندات" /></a>
  <a href="https://t.me/LoomMessanger"><img src="https://img.shields.io/badge/Community-تلگرام-087F74?style=for-the-badge&logo=telegram&logoColor=white" alt="تلگرام" /></a>
  <a href="https://nowpayments.io/donation/loom"><img src="https://img.shields.io/badge/Support-حمایت_از_پروژه-4462AA?style=for-the-badge" alt="حمایت از پروژه" /></a>
</p>

<details dir="rtl">
<summary><img src="https://api.iconify.design/lucide/wallet.svg?color=%234462AA" width="16" height="16" align="absmiddle" alt="" />&nbsp; <strong>حمایت اختیاری از پروژه با تتر (USDT)</strong></summary>

<br />

<table dir="rtl" width="100%">
  <thead>
    <tr>
      <th align="right">شبکه</th>
      <th align="right">نشانی کیف پول پروژه</th>
    </tr>
  </thead>
  <tbody>
    <tr>
      <td align="right" nowrap><strong>BNB Smart Chain (BEP-20)</strong></td>
      <td align="right"><code dir="ltr">0x5D303A4DF69C5058c70E0ECf3280BDA600824685</code></td>
    </tr>
    <tr>
      <td align="right" nowrap><strong>Ethereum (ERC-20)</strong></td>
      <td align="right"><code dir="ltr">0x5D303A4DF69C5058c70E0ECf3280BDA600824685</code></td>
    </tr>
  </tbody>
</table>

</details>

---

<div align="center" dir="rtl">

<a href="LICENSE">مجوز GPL-3.0-only</a> &nbsp;·&nbsp; <a href="COPYRIGHT">پدیدآورندگان و حقوق نشر</a> &nbsp;·&nbsp; <a href="services/loom_server/web/UPSTREAM-NOTICE.md">منابع و تغییرات Web A</a>

</div>
