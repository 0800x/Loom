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
    // One unified tile style: primaryContainer tile, primaryStrong icon.
    // Destructive rows use a critical container instead. No rainbow.
    // An explicit iconColor is honored: critical callers stay destructive,
    // other overrides tint the glyph but keep the calm tile.
    final isDestructive = icon == LoomIcons.logout_rounded ||
        icon == LoomIcons.cleaning_services_outlined ||
        iconColor == p.critical;
    final tileColor = isDestructive
        ? p.critical.withAlphaFraction(.12)
        : p.primaryContainer;
    final glyphColor =
        isDestructive ? p.critical : (iconColor ?? p.primaryStrong);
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
                    color: tileColor,
                    borderRadius: BorderRadius.circular(LoomRadii.compact),
                  ),
                  child: Icon(
                    icon,
                    size: LoomIconSize.standard,
                    color: glyphColor,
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
