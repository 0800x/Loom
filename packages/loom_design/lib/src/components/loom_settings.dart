import 'package:flutter/material.dart';

import '../loom_glass.dart';
import '../loom_icons.dart';
import '../loom_interactions.dart';
import '../loom_theme.dart';
import '../loom_tokens.dart';

class LoomSettingsGroup extends StatelessWidget {
  const LoomSettingsGroup({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LoomGlassSurface(
        strength: LoomGlassStrength.strong,
        radius: LoomRadii.surface,
        child: Material(
          type: MaterialType.transparency,
          clipBehavior: Clip.antiAlias,
          borderRadius: BorderRadius.circular(LoomRadii.surface),
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      );
}

class LoomSettingsRow extends StatelessWidget {
  const LoomSettingsRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.iconColor,
    this.trailing,
    this.showDivider = true,
    this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color? iconColor;
  final Widget? trailing;
  final bool showDivider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final accent = iconColor ?? _settingsIconColor(icon);
    return Semantics(
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 60),
          padding: const EdgeInsets.symmetric(
            horizontal: LoomSpacing.md,
            vertical: LoomSpacing.sm,
          ),
          decoration: BoxDecoration(
            border: showDivider
                ? Border(bottom: BorderSide(color: p.border))
                : null,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) => Row(
              children: [
                Container(
                  width: LoomSizing.settingsIconSlot,
                  height: LoomSizing.settingsIconSlot,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(LoomRadii.compact),
                  ),
                  child: Icon(
                    icon,
                    size: LoomIconSize.standard,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(width: LoomSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        title,
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(fontWeight: FontWeight.w500),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: LoomSpacing.xxs),
                        Text(
                          subtitle!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: LoomSpacing.xs),
                if (trailing != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth * .38,
                    ),
                    child: trailing!,
                  )
                else if (onTap != null)
                  LoomDirectionalIcon(
                    LoomIcons.chevron_right_rounded,
                    size: LoomIconSize.standard,
                    color: p.textMuted,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class LoomGlassSheet extends StatelessWidget {
  const LoomGlassSheet({required this.child, super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => LoomGlassSurface(
        strength: LoomGlassStrength.standard,
        radius: LoomRadii.sheet,
        padding: const EdgeInsets.all(LoomSpacing.md),
        child: child,
      );
}

Color _settingsIconColor(IconData icon) {
  // Telegram-inspired settings chrome: every row gets a confident, colored
  // tile with a white glyph. A stable icon-to-color mapping keeps the palette
  // lively without changing as the user switches themes or accent colors.
  const colors = <Color>[
    Color(0xFF3390EC), // Telegram blue
    Color(0xFF24A89A), // teal
    Color(0xFF8B70D6), // violet
    Color(0xFFD9871C), // amber
    Color(0xFF49A35A), // green
    Color(0xFFD85B67), // coral
    Color(0xFF238DA6), // cyan
    Color(0xFF5577CC), // indigo
    Color(0xFFC6538C), // rose
  ];
  if (icon == LoomIcons.logout_rounded ||
      icon == LoomIcons.cleaning_services_outlined) {
    return colors[5];
  }
  if (icon == LoomIcons.lock_outline_rounded ||
      icon == LoomIcons.fingerprint_rounded ||
      icon == LoomIcons.shield_outlined) {
    return colors[0];
  }
  if (icon == LoomIcons.devices_outlined ||
      icon == LoomIcons.near_me_outlined ||
      icon == LoomIcons.bluetooth_disabled ||
      icon == LoomIcons.hub_outlined) {
    return colors[1];
  }
  if (icon == LoomIcons.storage_outlined ||
      icon == LoomIcons.folder_outlined ||
      icon == LoomIcons.dns_outlined) {
    return colors[6];
  }
  if (icon == LoomIcons.language_rounded ||
      icon == LoomIcons.translate_rounded ||
      icon == LoomIcons.settings_outlined) {
    return colors[3];
  }
  if (icon == LoomIcons.palette_outlined ||
      icon == LoomIcons.wallpaper_rounded ||
      icon == LoomIcons.science_outlined) {
    return colors[2];
  }
  if (icon == LoomIcons.info_outline_rounded ||
      icon == LoomIcons.analytics_outlined ||
      icon == LoomIcons.copy_outlined) {
    return colors[7];
  }
  if (icon == LoomIcons.notifications_none_rounded ||
      icon == LoomIcons.notifications_off_outlined ||
      icon == LoomIcons.ad_units_outlined) {
    return colors[4];
  }
  if (icon == LoomIcons.call_outlined ||
      icon == LoomIcons.sync_rounded ||
      icon == LoomIcons.send_rounded) {
    return colors[8];
  }
  // Stable fallback for less common rows, rather than tinting those rows with
  // the current app accent and making the settings palette feel inconsistent.
  return colors[icon.codePoint % colors.length];
}

/// A calm opaque surface for settings; navigation retains the glass treatment.
class LoomSettingsCard extends StatelessWidget {
  const LoomSettingsCard({
    required this.child,
    this.padding = const EdgeInsets.all(LoomSpacing.md),
    super.key,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Material(
        color: context.loom.surface,
        borderRadius: BorderRadius.circular(LoomRadii.surface),
        clipBehavior: Clip.antiAlias,
        child: Padding(padding: padding, child: child),
      );
}
