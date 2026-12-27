import 'dart:async';

import 'package:loom_crypto_bridge/loom_crypto_bridge.dart';
import 'package:loom_design/loom_design.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/loom_strings.dart';

class LoomAppLockGate extends StatefulWidget {
  const LoomAppLockGate({
    required this.child,
    required this.onLocked,
    required this.onUnlocked,
    super.key,
  });
  final Widget child;
  final VoidCallback onLocked;
  final VoidCallback onUnlocked;
  @override
  State<LoomAppLockGate> createState() => _LoomAppLockGateState();
}

class _LoomAppLockGateState extends State<LoomAppLockGate>
    with WidgetsBindingObserver {
  final lock = LoomAppLock.instance;
  bool _covered = false;
  bool _prompted = false;
  int _resumeToken = 0;

  void _maybePrompt() {
    if (!mounted ||
        _prompted ||
        !lock.initialized ||
        !lock.locked ||
        !lock.automatic ||
        !lock.available ||
        lock.authenticating ||
        WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
      return;
    }
    _prompted = true;
    scheduleMicrotask(() {
      if (mounted &&
          lock.locked &&
          !lock.authenticating &&
          WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        unawaited(_unlock());
      }
    });
  }

  Future<void> _resume(int token) async {
    try {
      await lock.refreshStatus();
    } catch (_) {
      if (mounted && token == _resumeToken) {
        unawaited(lock.lock());
      }
      return;
    }
    if (mounted && token == _resumeToken) {
      setState(() => _covered = false);
      _maybePrompt();
    }
  }

  bool _wasLocked = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    lock.addListener(_changed);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_initialize());
    });
  }

  Future<void> _initialize() async {
    if (mounted) {
      setState(() => _error = null);
    }
    try {
      await lock.initialize();
      _maybePrompt();
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'unavailable');
      }
    }
  }

  void _changed() {
    if (!mounted) {
      return;
    }
    final state = WidgetsBinding.instance.lifecycleState;
    if (lock.enabled &&
        !lock.locked &&
        !lock.authenticating &&
        (state == AppLifecycleState.hidden ||
            state == AppLifecycleState.paused)) {
      // Authentication may finish after the user backgrounds the OS prompt.
      // Keep the cover up and revoke the released key on the next microtask.
      scheduleMicrotask(() {
        final current = WidgetsBinding.instance.lifecycleState;
        if (!lock.authenticating &&
            (current == AppLifecycleState.hidden ||
                current == AppLifecycleState.paused)) {
          unawaited(lock.lock());
        }
      });
    }
    if (lock.locked && !_wasLocked) {
      widget.onLocked();
    }
    if (!lock.locked && _wasLocked) {
      widget.onUnlocked();
    }
    if (!lock.locked) {
      _prompted = false;
      _usingPin = false;
    }
    _wasLocked = lock.locked;
    _maybePrompt();
    setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final token = ++_resumeToken;
    if (state == AppLifecycleState.resumed &&
        lock.enabled &&
        !lock.authenticating) {
      unawaited(_resume(token));
      return;
    }
    if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused) {
      if (!lock.authenticating && lock.delaySeconds == 0) {
        unawaited(lock.lock());
      }
    }
    if (mounted) {
      setState(() => _covered = state != AppLifecycleState.resumed);
    }
  }

  bool _usingPin = false;
  bool _submitting = false;
  Future<void> _pinUnlock(Uint8List? pin) async {
    if (pin == null) {
      setState(() => _usingPin = false);
      return;
    }
    setState(() => _submitting = true);
    try {
      if (mounted && lock.locked) await _unlock(pin: pin);
    } finally {
      pin.fillRange(0, pin.length, 0);
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _unlock({Uint8List? pin}) async {
    setState(() => _error = null);
    try {
      final success = await lock.unlock(
        tr(context, 'Unlock Loom', 'بازکردن لوم'),
        pin: pin,
      );
      if (!success && mounted) {
        setState(() => _error = 'cancelled');
      }
    } catch (error) {
      if (mounted) {
        setState(
          () => _error = error is PlatformException
              ? error.code
              : 'app_lock_unexpected_error',
        );
      }
    }
  }

  @override
  void dispose() {
    lock.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!lock.initialized || lock.locked) {
      // Remove the navigator subtree so drafts and selected plaintext in route
      // widgets are disposed. The encrypted database/outbox remain intact.
      final p = context.loom;
      final pinMode = lock.initialized && lock.hasPin && _usingPin;
      return Material(
        color: p.background,
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              center: const Alignment(0, -.55),
              radius: .94,
              colors: [
                Color.alphaBlend(
                  p.primary.withValues(alpha: .15),
                  p.background,
                ),
                p.background,
              ],
            ),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(18),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: pinMode ? 54 : 86,
                        height: pinMode ? 54 : 86,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: p.primary.withValues(alpha: .13),
                          border: Border.all(
                            color: p.primary.withValues(alpha: .25),
                          ),
                        ),
                        child: Icon(
                          LoomIcons.lock_outline_rounded,
                          color: p.primaryStrong,
                          size: pinMode ? 26 : 38,
                        ),
                      ),
                      SizedBox(height: pinMode ? 10 : 22),
                      Text(
                        'Loom',
                        style: Theme.of(context).textTheme.headlineMedium
                            ?.copyWith(
                              fontWeight: FontWeight.w700,
                              letterSpacing: -.8,
                            ),
                      ),
                      if (!pinMode) ...[
                        const SizedBox(height: 8),
                        Text(
                          tr(
                            context,
                            'Your conversations are locked',
                            'گفتگوهای شما قفل‌اند',
                          ),
                          textAlign: TextAlign.center,
                          style: TextStyle(color: p.textSecondary),
                        ),
                      ],
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            appLockStatusMessage(context, _error!),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      const SizedBox(height: 24),
                      if (!lock.initialized && _error == null)
                        const CircularProgressIndicator()
                      else if (!lock.initialized)
                        FilledButton(
                          onPressed: _initialize,
                          child: Text(tr(context, 'Retry', 'تلاش دوباره')),
                        )
                      else if (_submitting)
                        const CircularProgressIndicator()
                      else if (pinMode)
                        _PinPad(setup: false, submit: _pinUnlock)
                      else ...[
                        SizedBox(
                          width: 260,
                          height: 54,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: p.primary,
                              foregroundColor: p.onPrimary,
                              shape: const StadiumBorder(),
                            ),
                            onPressed: lock.authenticating ? null : _unlock,
                            icon: const Icon(LoomIcons.fingerprint_rounded),
                            label: Text(tr(context, 'Unlock', 'بازکردن قفل')),
                          ),
                        ),
                        if (lock.hasPin)
                          TextButton(
                            onPressed: lock.authenticating
                                ? null
                                : () => setState(() => _usingPin = true),
                            child: Text(
                              tr(context, 'Use Loom PIN', 'ورود با رمز لوم'),
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    // Cover immediately on focus loss; permission/picker dialogs do not lock
    // until the app is hidden. Screen-reader semantics are covered as well.
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(offstage: lock.enabled && _covered, child: widget.child),
        if (lock.enabled && _covered)
          Positioned.fill(
            child: ColoredBox(
              color: context.loom.background,
              child: Center(
                child: Icon(
                  LoomIcons.lock_outline_rounded,
                  size: 40,
                  color: context.loom.primary,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class LoomAppLockSettings extends StatefulWidget {
  const LoomAppLockSettings({super.key});
  @override
  State<LoomAppLockSettings> createState() => _LoomAppLockSettingsState();
}

class _LoomAppLockSettingsState extends State<LoomAppLockSettings>
    with WidgetsBindingObserver {
  final lock = LoomAppLock.instance;
  String? _errorCode;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    lock.addListener(_changed);
    unawaited(_refreshStatus());
  }

  Future<void> _refreshStatus() async {
    try {
      await lock.refreshStatus();
    } catch (error) {
      if (mounted) {
        setState(() => _errorCode = _code(error));
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshStatus());
    }
  }

  void _changed() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    lock.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _configure(bool value) async {
    setState(() => _errorCode = null);
    try {
      final accepted = await lock.configure(
        value,
        tr(context, 'Protect Loom', 'محافظت از لوم'),
      );
      if (!accepted && mounted) {
        setState(() => _errorCode = 'cancelled');
      }
    } catch (error) {
      if (mounted) {
        setState(() => _errorCode = _code(error));
      }
    }
  }

  String _code(Object error) =>
      error is PlatformException ? error.code : 'app_lock_unexpected_error';

  Future<void> _pin({bool remove = false}) async {
    setState(() => _errorCode = null);
    final digits = remove ? Uint8List(0) : await _askPin(context, setup: true);
    if (digits == null) return;
    try {
      if (!mounted) return;
      final accepted = await lock.setPin(
        tr(context, 'Confirm with device lock', 'تأیید با قفل دستگاه'),
        digits,
      );
      if (!accepted && mounted) setState(() => _errorCode = 'cancelled');
    } catch (error) {
      if (mounted) setState(() => _errorCode = _code(error));
    } finally {
      digits.fillRange(0, digits.length, 0);
    }
  }

  Future<void> _preferences({int? delay, bool? automatic}) async {
    setState(() => _errorCode = null);
    try {
      await lock.preferences(
        auto: automatic ?? lock.automatic,
        delay: delay ?? lock.delaySeconds,
      );
    } catch (error) {
      if (mounted) setState(() => _errorCode = _code(error));
    }
  }

  Future<void> _openDeviceSettings() async {
    try {
      await lock.openDeviceSecuritySettings();
    } catch (error) {
      if (mounted) {
        setState(() => _errorCode = _code(error));
      }
    }
  }

  @override
  Widget build(BuildContext context) => LoomSettingsGroup(
    children: [
      SwitchListTile.adaptive(
        secondary: Icon(
          LoomIcons.fingerprint_rounded,
          color: context.loom.primary,
        ),
        title: Text(tr(context, 'App lock', 'قفل برنامه')),
        subtitle: Text(
          lock.available
              ? tr(
                  context,
                  'Fingerprint, face or device PIN',
                  'اثر انگشت، چهره یا رمز دستگاه',
                )
              : appLockStatusMessage(context, lock.availabilityReason),
        ),
        value: lock.enabled,
        onChanged:
            (!lock.available && !lock.enabled) ||
                lock.changing ||
                lock.authenticating
            ? null
            : _configure,
      ),
      if (lock.enabled &&
          !lock.locked &&
          !lock.changing &&
          !lock.authenticating) ...[
        ListTile(
          title: Text(
            lock.hasPin
                ? tr(context, 'Change Loom PIN', 'تغییر رمز لوم')
                : tr(context, 'Set Loom PIN', 'تعیین رمز لوم'),
          ),
          subtitle: Text(
            tr(
              context,
              'Optional 4 or 6 digit alternative to device unlock.',
              'رمز اختیاری ۴ یا ۶ رقمی برای ورود به‌جای قفل دستگاه.',
            ),
          ),
          onTap: () => _pin(),
        ),
        if (lock.hasPin)
          ListTile(
            title: Text(tr(context, 'Remove Loom PIN', 'حذف رمز لوم')),
            onTap: () => _pin(remove: true),
          ),
        SwitchListTile.adaptive(
          title: Text(
            tr(context, 'Prompt automatically', 'درخواست خودکار احراز هویت'),
          ),
          value: lock.automatic,
          onChanged: (value) => _preferences(automatic: value),
        ),
        ListTile(
          title: Text(tr(context, 'Lock after leaving', 'قفل پس از خروج')),
          subtitle: DropdownButton<int>(
            value: lock.delaySeconds,
            isExpanded: true,
            items: [
              for (final delay in const [0, 30, 60, 300])
                DropdownMenuItem(
                  value: delay,
                  child: Text(
                    delay == 0
                        ? tr(context, 'Immediately', 'فوری')
                        : tr(context, '$delay seconds', '$delay ثانیه'),
                  ),
                ),
            ],
            onChanged: (delay) => _preferences(delay: delay),
          ),
        ),
      ],
      if (lock.changing || lock.authenticating)
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: LinearProgressIndicator(),
        ),
      if (_errorCode != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Semantics(
            liveRegion: true,
            child: Text(
              appLockStatusMessage(context, _errorCode!),
              style: TextStyle(
                color: _errorCode == 'cancelled'
                    ? context.loom.textSecondary
                    : context.loom.critical,
              ),
            ),
          ),
        ),
      if (lock.availabilityReason == 'not_enrolled')
        TextButton.icon(
          onPressed: _openDeviceSettings,
          icon: const Icon(LoomIcons.fingerprint_rounded),
          label: Text(tr(context, 'Set up device lock', 'تنظیم قفل دستگاه')),
        ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Text(
          tr(
            context,
            'Locks when you leave the app. Protects stored identity keys and sessions, hides screenshots, and clears opened messages. Reading and signed receipts resume after unlock.',
            'با خروج از برنامه قفل می‌شود. کلیدهای هویت و نشست را محافظت و اسکرین‌شات را مسدود می‌کند و متن پیام‌های بازشده را پاک می‌کند. خواندن پیام و رسیدهای امضاشده پس از بازکردن قفل ادامه می‌یابند.',
          ),
          style: Theme.of(
            context,
          ).textTheme.bodySmall?.copyWith(color: context.loom.textSecondary),
        ),
      ),
      if (lock.enabled)
        TextButton.icon(
          onPressed: () => unawaited(lock.lock()),
          icon: const Icon(LoomIcons.lock_outline_rounded),
          label: Text(tr(context, 'Lock now', 'قفل‌کردن همین حالا')),
        ),
    ],
  );
}

String appLockStatusMessage(
  BuildContext context,
  String code,
) => switch (code) {
  'wrong_pin' => tr(context, 'Incorrect PIN', 'رمز اشتباه است'),
  'pin_wait' => tr(
    context,
    'Wait or use device unlock. After 10 attempts device unlock is required.',
    'کمی صبر کنید یا از قفل دستگاه استفاده کنید. بعد از ۱۰ تلاش فقط قفل دستگاه قابل استفاده است.',
  ),
  'cancelled' => tr(
    context,
    'Authentication was cancelled. No change was made.',
    'احراز هویت لغو شد. تنظیمات تغییر نکرد.',
  ),
  'android_version' || 'vault_unsupported' => tr(
    context,
    'App lock requires Android 11 or newer.',
    'قفل برنامه به اندروید ۱۱ یا جدیدتر نیاز دارد.',
  ),
  'unsupported_platform' => tr(
    context,
    'App lock is currently available on Android.',
    'قفل برنامه در حال حاضر برای اندروید در دسترس است.',
  ),
  'app_lock_native_bridge_missing' => tr(
    context,
    'This APK has an older Android App Lock bridge than the Dart code. Fully rebuild and reinstall the APK; clearing app data is not enough. Support code: app_lock_native_bridge_missing.',
    'پل اندرویدی قفل برنامه در این APK قدیمی‌تر از کد Dart است. APK را کامل rebuild و دوباره نصب کنید؛ پاک‌کردن دادهٔ برنامه کافی نیست. کد پشتیبانی: app_lock_native_bridge_missing.',
  ),
  'not_enrolled' => tr(
    context,
    'Set a device PIN, password or strong biometric in Android settings first.',
    'ابتدا رمز یا اثر انگشت دستگاه را در تنظیمات اندروید فعال کنید.',
  ),
  'authenticator_unavailable' || 'vault_auth_unavailable' => tr(
    context,
    'Device authentication is unavailable. Check your device PIN or strong biometric in Android settings, then retry.',
    'احراز هویت دستگاه در دسترس نیست. رمز یا اثر انگشت را در تنظیمات اندروید بررسی کنید و دوباره تلاش کنید.',
  ),
  'vault_auth_lockout' => tr(
    context,
    'Android temporarily blocked authentication. Unlock your phone with its PIN, then retry.',
    'اندروید احراز هویت را موقتاً مسدود کرده است. گوشی را با رمز باز کنید و دوباره تلاش کنید.',
  ),
  'vault_key_invalidated' || 'vault_key_missing' => tr(
    context,
    'The protected key is unavailable after a device security change. Keep your app data; account recovery may be required.',
    'کلید محافظت‌شده پس از تغییر امنیت دستگاه در دسترس نیست. داده‌های برنامه را پاک نکنید؛ ممکن است بازیابی حساب لازم باشد.',
  ),
  'vault_integrity_failed' => tr(
    context,
    'The saved data could not be authenticated with this device key. Keep app data and report support code: vault_integrity_failed.',
    'دادهٔ ذخیره‌شده با کلید این دستگاه تأیید نشد. داده‌های برنامه را پاک نکنید و این کد را گزارش دهید: vault_integrity_failed.',
  ),
  'vault_auth_required' || 'vault_locked' => tr(
    context,
    'Device authentication did not authorize the protected key. Retry with your fingerprint or device PIN.',
    'احراز هویت دستگاه مجوز بازکردن کلید را نداد. با اثر انگشت یا رمز دستگاه دوباره تلاش کنید.',
  ),
  'vault_not_foreground' => tr(
    context,
    'Return to Loom, then unlock again. Your saved data has not been removed.',
    'به لوم برگردید و دوباره قفل را باز کنید. داده‌های ذخیره‌شده حذف نشده‌اند.',
  ),
  'vault_verification_failed' => tr(
    context,
    'Android could not verify protected storage. Existing credentials were kept; retry after restarting the app.',
    'اندروید نتوانست ذخیره‌سازی محافظت‌شده را تأیید کند. اطلاعات قبلی حفظ شد؛ برنامه را دوباره باز کنید و تلاش کنید.',
  ),
  'vault_persist_failed' => tr(
    context,
    'App Lock could not persist its protected key. Support code: vault_persist_failed.',
    'قفل برنامه نتوانست کلید محافظت‌شده را ذخیره کند. کد پشتیبانی: vault_persist_failed.',
  ),
  'secure_storage_read_failed' => tr(
    context,
    'Loom could not read the Android credential store. Clear app data for this pre-release build and retry. Support code: secure_storage_read_failed.',
    'لوم نتوانست مخزن اعتبارنامهٔ اندروید را بخواند. برای این نسخهٔ آزمایشی داده‌های برنامه را پاک کنید و دوباره تلاش کنید. کد پشتیبانی: secure_storage_read_failed.',
  ),
  'secure_storage_write_failed' => tr(
    context,
    'Loom could not update the Android credential store. Support code: secure_storage_write_failed.',
    'لوم نتوانست مخزن اعتبارنامهٔ اندروید را به‌روزرسانی کند. کد پشتیبانی: secure_storage_write_failed.',
  ),
  'app_lock_unexpected_error' => tr(
    context,
    'App Lock could not finish. Support code: app_lock_unexpected_error.',
    'قفل برنامه کامل نشد. کد پشتیبانی: app_lock_unexpected_error.',
  ),
  'secure_storage_unavailable' => tr(
    context,
    'A protected storage operation failed. Support code: secure_storage_unavailable.',
    'عملیات ذخیره‌سازی محافظت‌شده ناموفق بود. کد پشتیبانی: secure_storage_unavailable.',
  ),
  _ => tr(
    context,
    'Android could not complete protected unlock. Unlock your phone, return here and retry.',
    'اندروید نتوانست قفل محافظت‌شده را باز کند. قفل گوشی را باز کنید، به برنامه برگردید و دوباره تلاش کنید.',
  ),
};

Future<Uint8List?> _askPin(BuildContext context, {required bool setup}) =>
    showModalBottomSheet<Uint8List>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _PinPad(setup: setup),
    );

class _PinPad extends StatefulWidget {
  const _PinPad({required this.setup, this.submit});
  final ValueChanged<Uint8List?>? submit;
  final bool setup;
  @override
  State<_PinPad> createState() => _PinPadState();
}

class _PinPadState extends State<_PinPad> with WidgetsBindingObserver {
  final digits = Uint8List(6);
  Uint8List? first;
  int count = 0;
  bool mismatch = false;
  bool done = false;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  void _clear() {
    digits.fillRange(0, 6, 0);
    first?.fillRange(0, first!.length, 0);
    first = null;
    count = 0;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed && mounted && !done) {
      _clear();
      if (widget.submit != null) {
        setState(() {});
        return;
      }
      if (ModalRoute.of(context)?.isCurrent == true) {
        done = true;
        Navigator.of(context).pop();
      }
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clear();
    super.dispose();
  }

  void _accept() {
    if (done || (count != 4 && count != 6)) return;
    if (widget.setup && first == null) {
      setState(() {
        first = digits.sublist(0, count);
        digits.fillRange(0, 6, 0);
        count = 0;
      });
      return;
    }
    if (first != null &&
        (first!.length != count ||
            Iterable<int>.generate(count).any((i) => first![i] != digits[i]))) {
      setState(() {
        _clear();
        mismatch = true;
      });
      return;
    }
    done = true;
    final value = digits.sublist(0, count);
    _clear();
    _finish(value);
  }

  void _finish(Uint8List? value) {
    if (widget.submit != null) {
      widget.submit!(value);
    } else {
      Navigator.of(context).pop(value);
    }
  }

  Widget _number(int n) => Expanded(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 4),
      child: Center(
        child: SizedBox.square(
          dimension: 64,
          child: TextButton(
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              shape: const CircleBorder(),
              side: BorderSide(
                color: context.loom.textPrimary.withValues(alpha: .08),
              ),
              backgroundColor: context.loom.textPrimary.withValues(alpha: .055),
              foregroundColor: context.loom.textPrimary,
            ),
            onPressed: count == 6
                ? null
                : () => setState(() {
                    mismatch = false;
                    digits[count++] = n;
                  }),
            child: Text(
              '$n',
              style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w500,
                height: 1.15,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 294),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                mismatch
                    ? tr(
                        context,
                        'PINs differ. Start again.',
                        'رمزها یکسان نبودند. دوباره وارد کنید.',
                      )
                    : first != null
                    ? tr(context, 'Confirm PIN', 'تکرار رمز')
                    : tr(
                        context,
                        'Loom PIN · 4 or 6 digits',
                        'رمز لوم · ۴ یا ۶ رقم',
                      ),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                label: tr(
                  context,
                  '$count digits entered',
                  '$count رقم وارد شده',
                ),
                child: ExcludeSemantics(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < 6; i++)
                        AnimatedContainer(
                          duration: LoomMotion.component,
                          width: i < count ? 18 : 10,
                          height: 10,
                          margin: const EdgeInsets.symmetric(horizontal: 5),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            color: i < count
                                ? context.loom.primary
                                : context.loom.border,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Column(
                  children: [
                    for (int i = 1; i < 10; i += 3)
                      Row(
                        children: [_number(i), _number(i + 1), _number(i + 2)],
                      ),
                    Row(
                      children: [
                        Expanded(
                          child: IconButton(
                            tooltip: MaterialLocalizations.of(
                              context,
                            ).cancelButtonLabel,
                            onPressed: () => _finish(null),
                            icon: const Icon(LoomIcons.close_rounded),
                          ),
                        ),
                        _number(0),
                        Expanded(
                          child: IconButton(
                            tooltip: tr(context, 'Backspace', 'حذف رقم'),
                            onPressed: count == 0
                                ? null
                                : () => setState(() => digits[--count] = 0),
                            icon: const Icon(LoomIcons.arrow_back_rounded),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              FilledButton(
                onPressed: count == 4 || count == 6 ? _accept : null,
                style: FilledButton.styleFrom(minimumSize: const Size(220, 48)),
                child: Text(MaterialLocalizations.of(context).okButtonLabel),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
