# Loom builds and releases

[0.8.4](https://github.com/0800x/Loom/releases/tag/v0.8.4) is the published
baseline. See the [release notes](DRAFT.md) and [checksums](0.8.4-SHA256SUMS.txt).
The Android packages target arm64-v8a, armeabi-v7a and x86_64. Windows and
Linux desktop packages are unsigned. The [macOS job](https://github.com/0800x/Loom/actions/runs/52781260684/job/163397106602)
was cancelled without a completed build. No macOS download is listed for this release.

| Component | 0.8.4 baseline |
| --- | --- |
| Messenger | 0.8.4+75 |
| Web | 0.8.4 |
| Node runtime | 0.10.26 |
| Terminal Manager | 0.8.21 |
| Desktop Node UI | 0.8.0+11 |

[version.json](version.json) supplies build inputs. Its internal published flag
remains false. Check GitHub Releases for the public tag and asset list.
The [Android workflow](../.github/workflows/android.yml) separates compilation
from signing in the protected loom-release-signing environment. Preserve the
existing signing identity for upgrades of `app.loom.messenger`.
Keep your Node identity, configuration, volumes and recovery exports together.
See [compatibility](../docs/compatibility.md) and the Linux upgrade guides in
[English](node-upgrade.md) and [Persian](node-upgrade.fa.md).

## 0.8.5 development changelog

- Contacts support keyboard navigation and Persian or Arabic spelling variants.
  Invalid database key replacements now clear the previous configuration.
- Group calls check source permissions and roster revisions. Web waits for
  LiveKit frame encryption and mounts the camera tile before adaptive streaming.
- The Web editor supports layer selection, ordering and duplication. Music
  queues support Play next and resume. The native player uses the app font.
- SQLCipher migration retains interrupted exports. Temporary browser sessions
  keep the outbox in memory. Reloading discards unsent temporary messages.
- Linux archive downloads show byte counts, speed and estimated time. The
  candidate installer can stage an update while the container stays stopped.

**Release on hold.** Read the [security review](../docs/security-0.8.5.md)
and [verification checklist](../IMPLEMENTATION_STATUS.md) before deploying.
Removing someone from a room does not rotate the group key. Native and Web
media interoperability and signed upgrades still require verification.

## تغییرات نسخهٔ در حال توسعهٔ ۰٫۸٫۵

- فهرست مخاطبان وب از پیمایش با صفحه‌کلید و جست‌وجوی شکل‌های فارسی و عربی حروف پشتیبانی می‌کند. اگر کلید جایگزین پایگاه داده نامعتبر باشد، تنظیمات کلید قبلی پاک می‌شود.
- در تماس گروهی، مجوز هر منبع صدا و تصویر و ترتیب تغییرات اعضا بررسی می‌شود.
- ویرایش لایه‌ها و صف پخش موسیقی در وب بهبود یافته است. پخش‌کنندهٔ بومی از قلم برنامه استفاده می‌کند.
- هنگام انتقال پایگاه داده به SQLCipher، نسخه‌های نیمه‌کاره برای بازیابی حفظ می‌شوند. در ورود موقت وب، بارگذاری دوبارهٔ صفحه پیام‌های ارسال‌نشده را از حافظه پاک می‌کند.
- به‌روزرسان لینوکس حجم دانلود، سرعت و زمان باقی‌مانده را نشان می‌دهد. نصب بستهٔ جدید می‌تواند کانتینر متوقف‌شده را خاموش نگه دارد.

**این نسخه هنوز منتشر نشده است.** حذف فرد از تماس به‌تنهایی کلید گروه را تغییر نمی‌دهد.
تماس بین وب و برنامهٔ بومی و ارتقای نسخهٔ امضاشده هنوز به آزمایش نیاز دارند.
