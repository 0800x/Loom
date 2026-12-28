import 'package:loom_design/loom_design.dart';
import 'package:flutter/material.dart';

import '../../../app/loom_strings.dart';
import 'loom_envelope.dart';

/// Shared, scrollable setup chrome; forms remain reachable with a keyboard or
/// large text, and navigation is locked only while credentials are committed.
class LoomSetupScaffold extends StatelessWidget {
  const LoomSetupScaffold({
    required this.title,
    required this.subtitle,
    required this.children,
    this.actions,
    this.step,
    this.canPop = true,
    this.error,
    super.key,
  });
  final String title, subtitle;
  final List<Widget> children;
  final Widget? actions;
  final int? step;
  final bool canPop;

  /// Persistent inline error rendered above the form card, so screens stop
  /// improvising their own error rows.
  final String? error;

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    return PopScope(
      canPop: canPop,
      child: Scaffold(
        body: LoomSetupBackdrop(
          child: SafeArea(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final compact = constraints.maxHeight < 680;
                    final hideSubtitle =
                        keyboardOpen && constraints.maxHeight < 610;
                    final reduceMotion = LoomAccessibility.fromContext(
                      context,
                    ).reduceMotion;
                    final motionDuration = reduceMotion
                        ? Duration.zero
                        : LoomMotion.component;
                    return Padding(
                      padding: EdgeInsets.all(
                        compact ? LoomSpacing.md : LoomSpacing.lg,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          LoomSetupHeader(step: step, canPop: canPop),
                          SizedBox(
                            height: compact ? LoomSpacing.sm : LoomSpacing.ml,
                          ),
                          AnimatedSwitcher(
                            duration: motionDuration,
                            child: Text(
                              title,
                              key: ValueKey(title),
                              style: Theme.of(context).textTheme.headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          if (!hideSubtitle) ...[
                            const SizedBox(height: 6),
                            AnimatedSwitcher(
                              duration: motionDuration,
                              child: Text(
                                subtitle,
                                key: ValueKey(subtitle),
                                style: Theme.of(context).textTheme.bodyMedium
                                    ?.copyWith(
                                      color: context.loom.textSecondary,
                                    ),
                              ),
                            ),
                            const SizedBox(height: LoomSpacing.md),
                          ],
                          if (error != null) ...[
                            AnimatedSize(
                              duration: motionDuration,
                              curve: LoomMotion.standard,
                              alignment: Alignment.topCenter,
                              child: LoomGlassSurface(
                                blur: false,
                                radius: LoomRadii.control,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: LoomSpacing.md,
                                  vertical: LoomSpacing.sm,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      LoomIcons.error_outline_rounded,
                                      size: LoomIconSize.compact,
                                      color: context.loom.critical,
                                    ),
                                    const SizedBox(width: LoomSpacing.sm),
                                    Expanded(
                                      child: Text(
                                        error!,
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: context.loom.critical,
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: LoomSpacing.sm),
                          ],
                          Expanded(
                            child: SingleChildScrollView(
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              child: LoomGlassSurface(
                                blur: false,
                                radius: LoomRadii.surface,
                                padding: EdgeInsets.all(
                                  compact ? LoomSpacing.sm : LoomSpacing.ml,
                                ),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: children,
                                ),
                              ),
                            ),
                          ),
                          if (actions != null) ...[
                            const SizedBox(height: LoomSpacing.sm),
                            SizedBox(width: double.infinity, child: actions!),
                          ],
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class LoomSetupHeader extends StatelessWidget {
  const LoomSetupHeader({
    this.step,
    this.canPop = true,
    this.trailing,
    super.key,
  });
  final int? step;
  final bool canPop;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final current = step;
    final reduceMotion = LoomAccessibility.fromContext(context).reduceMotion;
    final motionDuration = reduceMotion ? Duration.zero : LoomMotion.component;
    final labels = [
      tr(context, 'Home server', 'سرور میزبان'),
      tr(context, 'You', 'تو'),
      tr(context, 'Your backup', 'پشتیبان تو'),
      tr(context, 'Ready', 'آماده'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            if (Navigator.of(context).canPop()) ...[
              LoomGlassSurface(
                radius: LoomRadii.sheet,
                blur: false,
                child: SizedBox.square(
                  dimension: 48,
                  child: IconButton(
                    onPressed: canPop
                        ? () => Navigator.maybePop(context)
                        : null,
                    tooltip: MaterialLocalizations.of(
                      context,
                    ).backButtonTooltip,
                    icon: const LoomDirectionalIcon(
                      LoomIcons.arrow_back_rounded,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            const LoomEnvelope(size: 36, bare: true),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                LoomStrings.of(context).appName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ),
            if (trailing != null) trailing!,
            if (current != null)
              AnimatedSwitcher(
                duration: motionDuration,
                child: Text(
                  '$current / 4',
                  key: ValueKey('setup-step-count-$current'),
                  textDirection: TextDirection.ltr,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
          ],
        ),
        if (current != null) ...[
          const SizedBox(height: 8),
          Semantics(
            label: tr(
              context,
              'Step $current of 4: ${labels[current - 1]}',
              'مرحلهٔ $current از ۴: ${labels[current - 1]}',
            ),
            child: ExcludeSemantics(
              child: Row(
                children: [
                  for (var index = 0; index < 4; index++)
                    Expanded(
                      child: AnimatedContainer(
                        duration: motionDuration,
                        height: index + 1 == current ? 6 : 4,
                        curve: LoomMotion.standard,
                        margin: EdgeInsetsDirectional.only(
                          end: index == 3 ? 0 : 6,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: index + 1 == current
                              ? context.loom.primary
                              : index < current
                              ? context.loom.primary.withValues(alpha: .55)
                              : context.loom.borderStrong,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          AnimatedSwitcher(
            duration: motionDuration,
            child: Text(
              labels[current - 1],
              key: ValueKey('setup-step-label-$current'),
              style: Theme.of(context).textTheme.labelSmall,
            ),
          ),
        ],
      ],
    );
  }
}

/// A quiet setup canvas instead of a pretend conversation wallpaper.
class LoomSetupBackdrop extends StatelessWidget {
  const LoomSetupBackdrop({required this.child, super.key});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final outline = OutlineInputBorder(
      borderRadius: BorderRadius.circular(16),
      borderSide: BorderSide(color: context.loom.borderStrong),
    );
    return Material(
      color: dark ? context.loom.background : Colors.white,
      child: Theme(
        data: theme.copyWith(
          inputDecorationTheme: theme.inputDecorationTheme.copyWith(
            filled: true,
            fillColor: dark
                ? context.loom.surfaceElevated
                : const Color(0xfff7f9fa),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 18,
            ),
            enabledBorder: outline,
            focusedBorder: outline.copyWith(
              borderSide: BorderSide(
                width: 1.8,
                color: dark ? const Color(0xff56e3ef) : const Color(0xff00869b),
              ),
            ),
          ),
        ),
        child: child,
      ),
    );
  }
}

class LoomSetupEmblem extends StatelessWidget {
  const LoomSetupEmblem({required this.icon, this.size = 72, super.key});
  final IconData icon;
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: LoomGlassSurface(
      radius: size * .35,
      blur: false,
      child: SizedBox.square(
        dimension: size,
        child: Icon(icon, color: context.loom.primary, size: size * .42),
      ),
    ),
  );
}
