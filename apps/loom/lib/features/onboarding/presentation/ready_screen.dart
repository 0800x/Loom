import 'package:loom_design/loom_design.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../app/loom_strings.dart';
import '../application/onboarding_controller.dart';
import '../application/recovery_backup_reminder.dart';
import 'onboarding_chrome.dart';

class ReadyScreen extends StatefulWidget {
  const ReadyScreen({this.reminderStore, super.key});

  /// Optional reminder-store override for widget tests; the real store's
  /// file IO never completes inside a test's fake-async zone.
  final LoomRecoveryBackupReminderStore? reminderStore;
  @override
  State<ReadyScreen> createState() => _ReadyScreenState();
}

class _ReadyScreenState extends State<ReadyScreen> {
  Future<LoomRecoveryBackupStatus?>? _backupStatus;
  bool _statusStarted = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_statusStarted) return;
    _statusStarted = true;
    final identityId = LoomOnboardingScope.of(
      context,
    ).committedIdentity?.identityId;
    // A missing or unreadable reminder must never block setup; unknown is
    // reported honestly instead of pretending a backup exists.
    _backupStatus = identityId == null || identityId.isEmpty
        ? Future<LoomRecoveryBackupStatus?>.value(null)
        : (widget.reminderStore ?? LoomRecoveryBackupReminderStore())
              .load(identityId)
              .catchError((_) => null);
  }

  @override
  Widget build(BuildContext context) {
    final controller = LoomOnboardingScope.of(context);
    final receipt = controller.receipt;
    final identity = controller.committedIdentity;
    return LoomOnboardingShell(
      step: receipt == null ? null : 4,
      title: receipt == null
          ? tr(context, 'One more step', 'یک قدم دیگر مانده')
          : tr(context, 'You’re right at home.', 'به خانهٔ خودت خوش آمدی.'),
      subtitle: receipt == null
          ? tr(
              context,
              'Finish setup to start chatting.',
              'برای شروع گفتگو، راه‌اندازی را کامل کنید.',
            )
          : tr(
              context,
              'Share your address with a friend or find someone to start your first conversation.',
              'نشانی‌تان را به یک دوست بدهید یا او را پیدا کنید و اولین گفتگو را شروع کنید.',
            ),
      ctaLabel: receipt == null
          ? tr(context, 'Return to start', 'بازگشت به شروع')
          : tr(context, 'Start chatting', 'شروع گفتگو'),
      onCta: receipt == null
          ? () => Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false)
          : () => Navigator.pushNamedAndRemoveUntil(
              context,
              '/messenger',
              (_) => false,
            ),
      child: receipt == null
          ? const SizedBox.shrink()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 88,
                    height: 88,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: context.loom.connectivity.withAlphaFraction(.12),
                    ),
                    child: Icon(
                      LoomIcons.check_rounded,
                      color: context.loom.connectivity,
                      size: 44,
                    ),
                  ),
                ),
                const SizedBox(height: LoomSpacing.lg),
                LoomGlassSurface(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        tr(context, 'Your Loom address', 'نشانی شما در لوم'),
                        style: Theme.of(context).textTheme.labelMedium,
                      ),
                      const SizedBox(height: 10),
                      SelectableText(
                        receipt.address,
                        textDirection: TextDirection.ltr,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 12),
                      TextButton.icon(
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: receipt.address),
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                  tr(context, 'Address copied', 'نشانی کپی شد'),
                                ),
                              ),
                            );
                          }
                        },
                        icon: const Icon(LoomIcons.copy_rounded),
                        label: Text(tr(context, 'Copy address', 'کپی نشانی')),
                      ),
                      const SizedBox(height: LoomSpacing.md),
                      _ReadyRow(
                        label: tr(context, 'Home server', 'سرور میزبان'),
                        value: receipt.homeNode,
                      ),
                      const SizedBox(height: LoomSpacing.sm),
                      _BackupSummaryRow(status: _backupStatus),
                    ],
                  ),
                ),
                const SizedBox(height: LoomSpacing.xl),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                    tr(context, 'Account details', 'جزئیات حساب'),
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  children: [
                    _ReadyRow(
                      label: tr(context, 'Identity ID', 'شناسه هویت'),
                      value: identity?.identityId ?? '—',
                    ),
                    _ReadyRow(
                      label: tr(context, 'Fingerprint', 'اثر انگشت'),
                      value: identity?.fingerprint ?? '—',
                    ),
                  ],
                ),
              ],
            ),
    );
  }
}

/// Short, honest recovery-backup status for the setup summary: saved,
/// manually confirmed, postponed or unknown — never a false "all done".
class _BackupSummaryRow extends StatelessWidget {
  const _BackupSummaryRow({required this.status});
  final Future<LoomRecoveryBackupStatus?>? status;

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final future = status;
    if (future == null) return const SizedBox.shrink();
    return FutureBuilder<LoomRecoveryBackupStatus?>(
      future: future,
      builder: (context, snapshot) {
        final IconData icon;
        final Color color;
        final String label;
        if (snapshot.connectionState != ConnectionState.done) {
          icon = LoomIcons.info_outline_rounded;
          color = p.textMuted;
          label = tr(
            context,
            'Checking backup status…',
            'در حال بررسی وضعیت پشتیبان…',
          );
        } else {
          final (stateIcon, stateColor, stateLabel) = switch (snapshot.hasError
              ? null
              : snapshot.data) {
            LoomRecoveryBackupStatus.saved => (
              LoomIcons.check_rounded,
              p.connectivity,
              tr(context, 'Recovery backup saved', 'پشتیبان بازیابی ذخیره شد'),
            ),
            LoomRecoveryBackupStatus.manuallyConfirmed => (
              LoomIcons.check_rounded,
              p.info,
              tr(context, 'Manual backup confirmed', 'پشتیبان دستی تأیید شد'),
            ),
            LoomRecoveryBackupStatus.deferred => (
              LoomIcons.error_outline_rounded,
              p.warning,
              tr(
                context,
                'No backup yet — save one from Settings',
                'فعلاً پشتیبانی نیست — از تنظیمات ذخیره کن',
              ),
            ),
            null => (
              LoomIcons.info_outline_rounded,
              p.textSecondary,
              tr(context, 'Backup not confirmed', 'پشتیبان تأیید نشده'),
            ),
          };
          icon = stateIcon;
          color = stateColor;
          label = stateLabel;
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              tr(context, 'Recovery backup', 'پشتیبان بازیابی'),
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Icon(icon, size: LoomIconSize.compact, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    label,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: color),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _ReadyRow extends StatelessWidget {
  const _ReadyRow({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: Theme.of(context).textTheme.labelMedium),
        const SizedBox(height: 4),
        SelectableText(
          value,
          textDirection: TextDirection.ltr,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    ),
  );
}
