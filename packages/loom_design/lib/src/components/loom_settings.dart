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
        strength: LoomGlassStrength.standard,
        blur: false,
        tint: context.loom.surface,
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
    final isDestructive = icon == LoomIcons.logout_rounded ||
        icon == LoomIcons.cleaning_services_outlined ||
        iconColor == p.critical;
    final tileColor = isDestructive ? p.critical : (iconColor ?? p.primary);
    final glyphColor =
        tileColor.computeLuminance() > .55 ? Colors.black87 : Colors.white;
    return Semantics(
      button: onTap != null,
      child: InkWell(
        onTap: onTap,
        child: Container(
          constraints: BoxConstraints(minHeight: subtitle == null ? 54 : 64),
          padding: const EdgeInsets.symmetric(
            horizontal: LoomSpacing.md,
            vertical: 9,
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
                    shape: BoxShape.circle,
                    color: tileColor,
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
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(color: p.textSecondary),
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

/// A shared, accent-aware background. No additional image decoding on scroll.
class LoomSettingsBackdrop extends StatelessWidget {
  const LoomSettingsBackdrop({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final enabled =
        LoomGlassScope.qualityOf(context) != LoomGlassQuality.disabled &&
            !MediaQuery.highContrastOf(context);
    return DecoratedBox(
        decoration: BoxDecoration(
            color: p.background,
            gradient: enabled
                ? RadialGradient(
                    center: Alignment(rtl ? -.72 : .72, -.93),
                    radius: 1.55,
                    colors: [
                        Color.alphaBlend(
                            p.primary.withAlphaFraction(.105), p.background),
                        Color.alphaBlend(
                            p.secondary.withAlphaFraction(.035), p.background),
                        p.background
                      ],
                    stops: const [
                        0,
                        .48,
                        1
                      ])
                : null),
        child: child);
  }
}

/// One backdrop spans both the safe area and the content. The header has
/// no rectangular Material of its own. Only individual capsules apply blur.
class LoomSettingsPage extends StatelessWidget {
  const LoomSettingsPage(
      {required this.appBar,
      required this.body,
      this.bottomNavigationBar,
      super.key});
  static EdgeInsets inset(BuildContext context, EdgeInsets base) =>
      base.copyWith(
          top: base.top +
              MediaQuery.viewPaddingOf(context).top +
              LoomSettingsAppBar.height);

  final Widget? bottomNavigationBar;
  final PreferredSizeWidget appBar;
  final Widget body;
  @override
  Widget build(BuildContext context) => LoomSettingsBackdrop(
      child: Scaffold(
          backgroundColor: Colors.transparent,
          extendBodyBehindAppBar: true,
          appBar: appBar,
          bottomNavigationBar: bottomNavigationBar,
          body: body));
}
