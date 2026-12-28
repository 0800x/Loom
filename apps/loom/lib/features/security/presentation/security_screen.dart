import 'dart:io';
import 'package:flutter/services.dart';
import '../../../app/release_metadata.dart';
import 'dart:async';

import 'package:loom_crypto_bridge/loom_crypto_bridge.dart';
import 'package:loom_design/loom_design.dart';
import 'package:flutter/material.dart';

import '../../../app/loom_strings.dart';
import '../../onboarding/presentation/backup_password_dialog.dart';
import '../application/experimental_ratchet.dart';
import '../application/db_encryption.dart';

import 'package:loom_session_vodozemac_poc/loom_session_vodozemac_poc.dart';

import '../../onboarding/application/onboarding_controller.dart';
import '../../onboarding/application/committed_recovery_backup.dart';
import '../../onboarding/application/recovery_backup_reminder.dart';
import '../../onboarding/application/recovery_file_export.dart';
import '../application/security_controller.dart';

class SecurityScreen extends StatefulWidget {
  const SecurityScreen({super.key});

  @override
  State<SecurityScreen> createState() => _SecurityScreenState();
}

class _SecurityScreenState extends State<SecurityScreen> {
  late final LoomSecurityController controller;
  final _backupReminder = LoomRecoveryBackupReminderStore();
  final _identityCore = LoomIdentityCoreV1();
  LoomRecoveryBackupStatus? _backupStatus;
  String? _backupIdentityId;
  String? _backupMessage;
  bool _exporting = false;
  int _exportEpoch = 0;
  Uint8List? _exportBytes;

  @override
  void initState() {
    super.initState();
    controller = LoomSecurityController();
    LoomAppLock.instance.addListener(_onLockChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final onboarding = LoomOnboardingScope.of(context);
      unawaited(
        controller.load(
          deviceId: onboarding.receipt?.deviceId,
          sessionIdentity: onboarding.committedIdentity,
        ),
      );
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final identityId = LoomOnboardingScope.of(
      context,
    ).committedIdentity?.identityId;
    if (_backupIdentityId != identityId) {
      _exportEpoch++;
      _clearExportBytes();
      _backupIdentityId = identityId;
      _backupStatus = null;
      _backupMessage = null;
      unawaited(_loadBackupStatus(identityId));
    }
  }

  @override
  void dispose() {
    _exportEpoch++;
    LoomAppLock.instance.removeListener(_onLockChanged);
    _clearExportBytes();
    controller.dispose();
    super.dispose();
  }

  void _clearExportBytes() {
    final bytes = _exportBytes;
    if (bytes != null) bytes.fillRange(0, bytes.length, 0);
    _exportBytes = null;
  }

  void _onLockChanged() {
    if (LoomAppLock.instance.locked) {
      _exportEpoch++;
      _clearExportBytes();
    } else if (mounted) {
      unawaited(_loadBackupStatus(_backupIdentityId));
    }
  }

  bool _isCurrentExport(int epoch, String identityId) =>
      mounted &&
      epoch == _exportEpoch &&
      !LoomAppLock.instance.locked &&
      LoomOnboardingScope.of(context).committedIdentity?.identityId ==
          identityId;

  Future<void> _loadBackupStatus(String? identityId) async {
    if (identityId == null) return;
    final epoch = _exportEpoch;
    try {
      final status = await _backupReminder.load(identityId);
      if (_isCurrentExport(epoch, identityId)) {
        setState(() => _backupStatus = status);
      }
    } catch (_) {
      // Backup UI metadata must not interrupt the security diagnostics.
    }
  }

  Future<void> _exportRecovery(bool pdf) async {
    if (_exporting || LoomAppLock.instance.locked) return;
    final onboarding = LoomOnboardingScope.of(context);
    final identityId = onboarding.committedIdentity?.identityId;
    if (identityId == null) return;
    final epoch = ++_exportEpoch;
    setState(() {
      _exporting = true;
      _backupMessage = null;
    });
    try {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(
            tr(context, 'Keep this just for you', 'این فقط برای خودت است'),
          ),
          content: Text(
            tr(
              context,
              'This recovery file and its QR are not encrypted. Anyone with a copy can recover your identity. Save it privately and keep a copy away from this device. Your password and chats are not included.',
              'این فایل و QR رمزگذاری نشده‌اند. هرکس نسخه‌ای داشته باشد می‌تواند هویتت را بازیابی کند. خصوصی ذخیره‌اش کن و یک نسخه جدا از این دستگاه نگه دار. رمز حساب و گفتگوها داخل آن نیستند.',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr(context, 'Cancel', 'انصراف')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(
                tr(context, 'Choose save location', 'انتخاب محل ذخیره'),
              ),
            ),
          ],
        ),
      );
      if (accepted != true || !_isCurrentExport(epoch, identityId)) return;
      final backup = await readCommittedLoomRecoveryBackup(
        identityCore: _identityCore,
        expectedIdentityId: identityId,
      );
      if (!_isCurrentExport(epoch, identityId)) return;
      var payload = pdf ? backup.printablePdf() : backup.fileBytes;
      if (!pdf) {
        // Same encrypted-by-default file export as onboarding. The PDF stays
        // plaintext on purpose (it is printed and physically guarded).
        if (!mounted) return;
        final choice = await showLoomBackupExportPasswordDialog(context);
        if (!_isCurrentExport(epoch, identityId) || choice == null) return;
        if (choice.cancelled) return;
        if (choice.isProtected) {
          payload = await backup.encryptedFileBytes(choice.password!);
        }
      }
      _exportBytes = payload;
      final result = await saveLoomRecoveryFile(
        _exportBytes!,
        pdf: pdf,
        isCurrent: () => _isCurrentExport(epoch, identityId),
      );
      if (!_isCurrentExport(epoch, identityId)) return;
      final remembered = await _backupReminder.recordExport(identityId, result);
      if (!_isCurrentExport(epoch, identityId)) return;
      await _loadBackupStatus(identityId);
      if (!_isCurrentExport(epoch, identityId)) return;
      setState(() {
        _backupMessage = switch (result) {
          LoomRecoveryExportResult.saved => tr(
            context,
            'Saved. Keep a copy somewhere private and away from this device.',
            'ذخیره شد. یک نسخه در جای خصوصی و جدا از این دستگاه نگه دار.',
          ),
          LoomRecoveryExportResult.cancelled => tr(
            context,
            'Saving was cancelled. Your reminder remains unchanged.',
            'ذخیره لغو شد. وضعیت یادآور تغییری نکرد.',
          ),
          LoomRecoveryExportResult.downloadStarted => tr(
            context,
            'Download started. Check the saved file; this does not clear your reminder.',
            'دانلود شروع شد. ذخیرهٔ فایل را بررسی کن؛ این مرحله یادآور را پاک نمی‌کند.',
          ),
        };
        if (result == LoomRecoveryExportResult.saved && !remembered) {
          _backupMessage =
              '${_backupMessage!} ${tr(context, 'The reminder could not be updated.', 'یادآور به‌روز نشد.')}';
        }
      });
    } catch (_) {
      if (_isCurrentExport(epoch, identityId)) {
        setState(
          () => _backupMessage = tr(
            context,
            'Could not export the recovery backup. Unlock this device and try again. Your existing identity is unchanged.',
            'پشتیبان بازیابی صادر نشد. قفل دستگاه را باز کن و دوباره امتحان کن. هویت فعلی تغییری نکرده است.',
          ),
        );
      }
    } finally {
      _clearExportBytes();
      if (mounted) setState(() => _exporting = false);
    }
  }

  Widget _recoveryBackupSection(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        tr(context, 'Recovery backup', 'پشتیبان بازیابی'),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const SizedBox(height: LoomSpacing.xs),
      Text(switch (_backupStatus) {
        LoomRecoveryBackupStatus.deferred => tr(
          context,
          'You postponed your recovery backup. Keep one before losing access to this device.',
          'پشتیبان را به بعد موکول کرده‌ای. قبل از از دست دادن دسترسی به این دستگاه، نسخه‌ای نگه دار.',
        ),
        LoomRecoveryBackupStatus.saved => tr(
          context,
          'A recovery file was saved. Keep it safe; this app cannot check whether your copy still exists.',
          'فایل بازیابی ذخیره شده است. امن نگهش دار؛ برنامه نمی‌تواند بررسی کند نسخه‌ات هنوز وجود دارد یا نه.',
        ),
        LoomRecoveryBackupStatus.manuallyConfirmed => tr(
          context,
          'You confirmed keeping a manual backup. Keep all 24 words safe.',
          'نگهداری پشتیبان دستی را تأیید کرده‌ای. هر ۲۴ واژه را امن نگه دار.',
        ),
        null => tr(
          context,
          'Keep a recovery file or printable QR in a private place. Loom cannot recover a lost identity for you.',
          'فایل بازیابی یا QR چاپی را در جای خصوصی نگه دار. لوم نمی‌تواند هویت از دست رفته را برایت بازیابی کند.',
        ),
      }),
      const SizedBox(height: LoomSpacing.sm),
      OutlinedButton.icon(
        onPressed: _exporting ? null : () => _exportRecovery(false),
        icon: const Icon(LoomIcons.download_rounded),
        label: Text(tr(context, 'Save recovery file', 'ذخیرهٔ فایل پشتیبان')),
      ),
      OutlinedButton.icon(
        onPressed: _exporting ? null : () => _exportRecovery(true),
        icon: const Icon(LoomIcons.description_outlined),
        label: Text(
          tr(context, 'Save printable PDF + QR', 'ذخیرهٔ PDF چاپی + QR'),
        ),
      ),
      if (_exporting) const Center(child: LoomBusyIndicator()),
      if (_backupMessage != null)
        Semantics(liveRegion: true, child: Text(_backupMessage!)),
      const SizedBox(height: LoomSpacing.lg),
      const _RatchetV2Card(),
      const _DbEncryptionCard(),
      const SizedBox(height: LoomSpacing.lg),
    ],
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: controller,
    builder: (context, _) {
      final palette = context.loom;
      return Scaffold(
        appBar: LoomSettingsAppBar(
          title: Text(tr(context, 'Device fingerprint', 'اثر انگشت دستگاه')),
        ),
        body: controller.loading
            ? const Center(child: CircularProgressIndicator())
            : ListView(
                padding: const EdgeInsets.all(LoomSpacing.md),
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: palette.primary.withValues(alpha: .09),
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          LoomIcons.fingerprint_rounded,
                          size: 54,
                          color: palette.primaryStrong,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          tr(context, 'Trust state', 'وضعیت اعتماد'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        Text(switch (controller.localTrust?.name) {
                          'verified' => tr(
                            context,
                            'Verified device',
                            'دستگاه تأییدشده',
                          ),
                          'unknown' => tr(
                            context,
                            'Keys are valid. This device has not been independently verified.',
                            'کلیدها معتبرند. این دستگاه هنوز جداگانه تأیید نشده.',
                          ),
                          'changed' => tr(
                            context,
                            'Device key changed. Compare fingerprints again.',
                            'کلید دستگاه تغییر کرده. اثر انگشت‌ها را دوباره مقایسه کن.',
                          ),
                          'revoked' => tr(
                            context,
                            'Device access revoked',
                            'دسترسی دستگاه لغو شده',
                          ),
                          _ =>
                            controller.error != null
                                ? tr(
                                    context,
                                    'Could not verify local device keys.',
                                    'بررسی کلیدهای محلی دستگاه ممکن نشد.',
                                  )
                                : tr(
                                    context,
                                    'No local device session is available.',
                                    'نشست محلی دستگاه در دسترس نیست.',
                                  ),
                        }, textAlign: TextAlign.center),
                        TextButton.icon(
                          icon: const Icon(LoomIcons.refresh_rounded, size: 18),
                          label: Text(
                            tr(context, 'Check again', 'بررسی دوباره'),
                          ),
                          onPressed: () {
                            final account = LoomOnboardingScope.of(context);
                            unawaited(
                              controller.load(
                                deviceId: account.receipt?.deviceId,
                                sessionIdentity: account.committedIdentity,
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _SecurityValue(
                    label: tr(
                      context,
                      'Device fingerprint',
                      'اثر انگشت دستگاه',
                    ),
                    value: controller.localDevice?.fingerprint,
                  ),
                  _SecurityValue(
                    label: tr(
                      context,
                      'Identity fingerprint',
                      'اثر انگشت هویت',
                    ),
                    value: controller.identity?.fingerprint,
                  ),
                  const SizedBox(height: 12),
                  LoomSettingsCard(
                    child: Column(
                      children: [
                        _StatusRow(
                          label: tr(
                            context,
                            'Fingerprint integrity',
                            'یکپارچگی اثر انگشت',
                          ),
                          valid: controller.fingerprintValid,
                        ),
                        _StatusRow(
                          label: tr(
                            context,
                            'Device signature',
                            'امضای دستگاه',
                          ),
                          valid: controller.selfSignatureValid,
                        ),
                        _StatusRow(
                          label: tr(context, 'Identity binding', 'پیوند هویت'),
                          valid: controller.identityBindingValid,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  LoomSettingsGroup(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 36,
                              backgroundColor: palette.primary.withValues(
                                alpha: .14,
                              ),
                              child: Icon(
                                LoomIcons.devices_outlined,
                                color: palette.primary,
                                size: 38,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Text(
                              tr(
                                context,
                                'Sessions & devices',
                                'نشست‌ها و دستگاه‌ها',
                              ),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              tr(
                                context,
                                'Generate a short-lived QR for a password-authenticated new device',
                                'ساخت QR کوتاه‌عمر برای دستگاه جدیدی که با رمز عبور وارد شده',
                              ),
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: FilledButton.icon(
                                onPressed: () => Navigator.pushNamed(
                                  context,
                                  '/link-device',
                                ),
                                icon: const Icon(LoomIcons.qr_code_rounded),
                                label: Text(
                                  tr(
                                    context,
                                    'Link a new device',
                                    'اتصال دستگاه جدید',
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (LoomOnboardingScope.of(context).committedIdentity != null)
                    _recoveryBackupSection(context),
                  Text(
                    tr(context, 'Security events', 'رویدادهای امنیتی'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: LoomSpacing.xs),
                  if (controller.recentEvents.isEmpty)
                    Text(
                      tr(
                        context,
                        'No local security events recorded.',
                        'هیچ رویداد امنیتی محلی ثبت نشده است.',
                      ),
                    )
                  else
                    ...controller.recentEvents.map(
                      (event) => LoomSettingsRow(
                        icon: LoomIcons.key_rounded,
                        title: _eventLabel(context, event.kind.name),
                        subtitle: event.createdAt.toLocal().toString(),
                        trailing: const SizedBox.shrink(),
                      ),
                    ),
                  const SizedBox(height: LoomSpacing.xl),
                  Text(
                    tr(
                      context,
                      'MLS group encryption is not active in this build. The native RFC 9420 boundary is defined, but no unvalidated engine is presented as working security.',
                      'رمزنگاری گروهی MLS در این نسخه فعال نیست. مرز بومی RFC 9420 تعریف شده است، اما هیچ موتور تأییدنشده‌ای به‌عنوان امنیت فعال نمایش داده نمی‌شود.',
                    ),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: palette.textSecondary,
                    ),
                  ),
                ],
              ),
      );
    },
  );
}

String _eventLabel(BuildContext context, String kind) => switch (kind) {
  'deviceAdded' => tr(context, 'Device added', 'دستگاه افزوده شد'),
  'deviceVerified' => tr(context, 'Device verified', 'دستگاه تأیید شد'),
  'deviceKeyChanged' => tr(
    context,
    'Device key changed',
    'کلید دستگاه تغییر کرد',
  ),
  'deviceRevoked' => tr(context, 'Device revoked', 'دستگاه لغو شد'),
  'identityKeyChanged' => tr(
    context,
    'Identity key changed',
    'کلید هویت تغییر کرد',
  ),
  _ => tr(context, 'Security event', 'رویداد امنیتی'),
};

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.label, required this.valid});
  final String label;
  final bool? valid;

  @override
  Widget build(BuildContext context) {
    final palette = context.loom;
    final text = switch (valid) {
      true => tr(context, 'Valid', 'معتبر'),
      false => tr(context, 'Invalid', 'نامعتبر'),
      null => tr(context, 'Unavailable', 'در دسترس نیست'),
    };
    final color = switch (valid) {
      true => palette.connectivity,
      false => palette.critical,
      null => palette.textMuted,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: LoomSpacing.xs),
      child: Row(
        children: <Widget>[
          Expanded(child: Text(label)),
          Text(
            text,
            style: TextStyle(color: color, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }
}

class _SecurityValue extends StatelessWidget {
  const _SecurityValue({required this.label, required this.value});
  final String label;
  final String? value;
  @override
  Widget build(BuildContext context) {
    final fingerprint = value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: LoomSettingsCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                if (fingerprint != null)
                  IconButton(
                    icon: const Icon(LoomIcons.copy_outlined),
                    tooltip: MaterialLocalizations.of(context).copyButtonLabel,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: fingerprint));
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              tr(
                                context,
                                'Fingerprint copied',
                                'اثر انگشت کپی شد',
                              ),
                            ),
                          ),
                        );
                      }
                    },
                  ),
              ],
            ),
            if (fingerprint != null)
              Directionality(
                textDirection: TextDirection.ltr,
                child: SelectableText(
                  fingerprint,
                  style: const TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 15,
                    height: 1.55,
                  ),
                ),
              )
            else
              Text(tr(context, 'Unavailable', 'در دسترس نیست')),
          ],
        ),
      ),
    );
  }
}

/// Explicit opt-in for the dormant Double-Ratchet (Olm) provider described in
/// ADR-006. Default OFF. Turning it on only unlocks the architecture-v2 DTN
/// send path when the native `loom_vodozemac` library and the Android
/// Keystore state protector are both available; otherwise the gate stays
/// closed and this card says so.
class _RatchetV2Card extends StatefulWidget {
  const _RatchetV2Card();

  @override
  State<_RatchetV2Card> createState() => _RatchetV2CardState();
}

class _RatchetV2CardState extends State<_RatchetV2Card> {
  late bool _enabled = LoomExperimentalRatchet.ratchetV2Enabled;
  bool _working = false;
  bool? _libraryAvailable;

  @override
  void initState() {
    super.initState();
    _probeLibrary();
  }

  Future<void> _probeLibrary() async {
    bool available;
    try {
      LoomVodozemacPocFfiEngine.openFromEnvironment();
      available = true;
    } catch (_) {
      available = false;
    }
    if (mounted) setState(() => _libraryAvailable = available);
  }

  Future<void> _toggle(bool value) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await LoomExperimentalRatchet.setRatchetV2(value);
      if (mounted) setState(() => _enabled = value);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final available = _libraryAvailable;
    return Card(
      elevation: 0,
      color: Theme.of(context).cardColor,
      child: SwitchListTile.adaptive(
        secondary: Icon(
          LoomIcons.shield_outlined,
          color: _enabled ? Theme.of(context).colorScheme.primary : null,
        ),
        title: Text(
          tr(context, 'Ratchet v2 (experimental)', 'رچت نسخهٔ ۲ (آزمایشی)'),
        ),
        subtitle: Text(
          available == false
              ? tr(
                  context,
                  'The native ratchet library is not bundled with this build; the toggle stays inactive until it ships.',
                  'کتابخانهٔ بومی رچت در کتابخانهٔ بومی رچت در این ساخت وجود ندارد؛ تا افزودن آن، این گزینه بی‌اثر می‌ماند.',
                )
              : tr(
                  context,
                  'Turns on the Double-Ratchet direct-message path (ADR-006) on the next start. Reviewers have not signed it off yet; use at your own risk.',
                  'مسیر پیام مستقیم با رچت دوتایی (ADR-006) از اجرای بعدی فعال می‌شود. بازبینی امنیتی آن کامل نشده؛ با مسئولیت خودت فعال کن.',
                ),
        ),
        value: _enabled,
        onChanged: _working ? null : _toggle,
      ),
    );
  }
}

/// Opt-in SQLCipher-at-rest protection for the local messaging database.
/// The toggle only records consent + materializes the key; the one-time
/// migration runs at the next cold start so no live connection is present.
class _DbEncryptionCard extends StatefulWidget {
  const _DbEncryptionCard();

  @override
  State<_DbEncryptionCard> createState() => _DbEncryptionCardState();
}

class _DbEncryptionCardState extends State<_DbEncryptionCard> {
  bool? _enabled;
  bool _working = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final value = await LoomDbEncryption.preferenceEnabled();
    if (mounted) setState(() => _enabled = value);
  }

  Future<void> _toggle(bool value) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      final error = await LoomDbEncryption.setEnabled(value);
      final effectiveValue = error == null
          ? value
          : await LoomDbEncryption.preferenceEnabled();
      if (mounted) {
        setState(() {
          _enabled = effectiveValue;
          _message =
              error ??
              (value
                  ? tr(
                      context,
                      'Encryption is scheduled. It applies after the next app start.',
                      'رمزگذاری برنامه‌ریزی شد؛ پس از اجرای بعدی برنامه اعمال می‌شود.',
                    )
                  : null);
        });
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = _enabled ?? false;
    return Card(
      elevation: 0,
      color: Theme.of(context).cardColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SwitchListTile.adaptive(
            secondary: const Icon(LoomIcons.lock_outline_rounded),
            title: Text(
              tr(
                context,
                'Encrypt local database',
                'رمزگذاری پایگاه دادهٔ محلی',
              ),
            ),
            subtitle: Text(
              tr(
                context,
                'Encrypts the on-device message database with SQLCipher (AES-256). Keep the app updated; one-way opt-in.',
                'پایگاه دادهٔ پیام روی دستگاه با SQLCipher (AES-256) رمزگذاری می‌شود. فعال‌سازی یک‌طرفه است.',
              ),
            ),
            value: enabled,
            onChanged: _working ? null : _toggle,
          ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
              child: Text(
                _message!,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}

class LoomDevicesPage extends StatefulWidget {
  const LoomDevicesPage({super.key});
  @override
  State<LoomDevicesPage> createState() => _DevicesState();
}

class _DevicesState extends State<LoomDevicesPage> {
  late final model = Platform.isAndroid
      ? const MethodChannel('loom/releases').invokeMethod<String>('device')
      : Future<String?>.value(Platform.operatingSystem);
  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    return LoomSettingsPage(
      appBar: LoomSettingsAppBar(
        title: Text(tr(context, 'Devices', 'دستگاه‌ها')),
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 620),
          child: ListView(
            padding: LoomSettingsPage.inset(context, const EdgeInsets.all(14)),
            children: [
              LoomSettingsGroup(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 26, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              Container(
                                width: 148,
                                height: 98,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    colors: [
                                      p.primary.withValues(alpha: .28),
                                      p.secondary.withValues(alpha: .06),
                                    ],
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                  ),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(color: p.border),
                                ),
                              ),
                              Icon(
                                LoomIcons.devices_outlined,
                                size: 69,
                                color: p.primary,
                              ),
                              Positioned(
                                right: 6,
                                bottom: 3,
                                child: CircleAvatar(
                                  radius: 19,
                                  backgroundColor: p.primary,
                                  child: Icon(
                                    LoomIcons.qr_code_rounded,
                                    color: p.onPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          tr(
                            context,
                            'Use a temporary QR code to link a new device to Loom.',
                            'با یک کد QR موقت دستگاه تازه‌ای به لوم وصل کن.',
                          ),
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodyLarge,
                        ),
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 50),
                          ),
                          icon: const Icon(LoomIcons.qr_code_scanner_rounded),
                          onPressed: () =>
                              Navigator.pushNamed(context, '/link-device'),
                          label: Text(
                            tr(
                              context,
                              'Link a new device',
                              'اتصال دستگاه جدید',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              LoomSettingsGroup(
                children: [
                  ListTile(
                    title: Text(
                      tr(context, 'This device', 'این دستگاه'),
                      style: TextStyle(
                        color: p.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  FutureBuilder<String?>(
                    future: model,
                    builder: (c, s) => ListTile(
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xff279d76),
                        child: Icon(
                          LoomIcons.devices_outlined,
                          color: Colors.white,
                        ),
                      ),
                      title: Text(s.data ?? Platform.operatingSystem),
                      subtitle: Text(
                        'Loom $loomReleaseVersion · ${Platform.operatingSystem}',
                      ),
                    ),
                  ),
                  Divider(indent: 62, height: 1, color: p.border),
                  LoomSettingsRow(
                    icon: LoomIcons.shield_outlined,
                    title: tr(
                      context,
                      'Device fingerprint',
                      'اثر انگشت دستگاه',
                    ),
                    subtitle: tr(
                      context,
                      'Verify identity and review security events',
                      'بررسی هویت و رویدادهای امنیتی',
                    ),
                    onTap: () => Navigator.pushNamed(context, '/security'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
