import 'package:loom_design/loom_design.dart';
import 'package:flutter/material.dart';

import '../../../app/appearance_preferences.dart';
import '../../../app/dev_surface_policy.dart';
import '../../../app/loom_strings.dart';
import 'onboarding_chrome.dart';
import 'onboarding_flow.dart';

class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({
    required this.onThemeChanged,
    required this.onLocaleChanged,
    super.key,
  });

  final ValueChanged<LoomThemeMode> onThemeChanged;
  final ValueChanged<Locale> onLocaleChanged;

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen> {
  @override
  Widget build(BuildContext context) {
    final appearance = LoomAppearanceScope.maybeOf(context);
    final activeTheme =
        appearance?.mode ??
        (Theme.of(context).brightness == Brightness.light
            ? LoomThemeMode.light
            : LoomThemeMode.dark);
    final activeLocale = Localizations.localeOf(context).languageCode == 'fa'
        ? const Locale('fa')
        : const Locale('en');

    return LoomOnboardingShell(
      title: tr(context, 'Welcome to Loom', 'به لوم خوش اومدی'),
      subtitle: tr(
        context,
        'New here? Start below. Already have an account? Sign in or restore it.',
        'اولین بارته؟ بزن بریم. قبلاً حساب داشتی؟ وارد شو یا حسابت رو بازیابی کن.',
      ),
      headerTrailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _WelcomeChoiceControl<LoomThemeMode>(
            key: const ValueKey('welcome-theme-control'),
            identifier: 'theme',
            icon: LoomIcons.contrast_rounded,
            label: tr(context, 'Theme', 'پوسته'),
            selectedLabel: _themeLabel(context, activeTheme),
            compactLabel: switch (activeTheme) {
              LoomThemeMode.light => tr(context, 'Light', 'روشن'),
              LoomThemeMode.dark => tr(context, 'Dark', 'تیره'),
              LoomThemeMode.oled => tr(context, 'OLED', 'OLED'),
            },
            selected: activeTheme,
            onSelected: widget.onThemeChanged,
            choices: [
              _WelcomeChoice(LoomThemeMode.light, tr(context, 'Light', 'روشن')),
              _WelcomeChoice(LoomThemeMode.dark, tr(context, 'Dark', 'تیره')),
              _WelcomeChoice(LoomThemeMode.oled, tr(context, 'OLED', 'OLED')),
            ],
          ),
          _WelcomeChoiceControl<Locale>(
            key: const ValueKey('welcome-language-control'),
            identifier: 'language',
            icon: LoomIcons.language_rounded,
            label: tr(context, 'Language', 'زبان'),
            selectedLabel: activeLocale.languageCode == 'fa'
                ? tr(context, 'Persian', 'فارسی')
                : tr(context, 'English', 'انگلیسی'),
            compactLabel: activeLocale.languageCode == 'fa'
                ? tr(context, 'FA', 'فا')
                : tr(context, 'EN', 'EN'),
            selected: activeLocale,
            onSelected: widget.onLocaleChanged,
            choices: [
              _WelcomeChoice(
                const Locale('en'),
                tr(context, 'English', 'انگلیسی'),
              ),
              _WelcomeChoice(
                const Locale('fa'),
                tr(context, 'Persian', 'فارسی'),
              ),
            ],
          ),
        ],
      ),
      actions: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LoomOnboardingCta(
            key: const ValueKey('welcome-start-cta'),
            label: tr(context, 'Let’s get started', 'بزن بریم'),
            onPressed: () => Navigator.pushNamed(
              context,
              '/nodes',
              arguments: LoomNodeSelectionPurpose.register,
            ),
          ),
          const SizedBox(height: LoomSpacing.xxs),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: LoomSpacing.xs,
            runSpacing: 0,
            children: [
              TextButton.icon(
                key: const ValueKey('welcome-sign-in'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, LoomSizing.minTouch),
                ),
                onPressed: () => Navigator.pushNamed(context, '/sign-in'),
                icon: const Icon(LoomIcons.person_outline_rounded),
                label: Text(tr(context, 'Sign in', 'ورود')),
              ),
              TextButton.icon(
                key: const ValueKey('welcome-recovery'),
                style: TextButton.styleFrom(
                  minimumSize: const Size(48, LoomSizing.minTouch),
                ),
                onPressed: () => Navigator.pushNamed(context, '/restore'),
                icon: const Icon(LoomIcons.key_rounded),
                label: Text(tr(context, 'Use recovery kit', 'بازیابی حساب')),
              ),
            ],
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Center(child: _WelcomeBrand()),
          const SizedBox(height: LoomSpacing.md),
          LoomGlassSurface(
            blur: false,
            radius: LoomRadii.surface,
            padding: const EdgeInsets.all(LoomSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  tr(context, 'Three quick steps', 'سه قدم کوتاه'),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: LoomSpacing.md),
                _WelcomeStep(
                  number: 1,
                  icon: LoomIcons.hub_outlined,
                  title: tr(
                    context,
                    'Choose a home server',
                    'سرور میزبان را انتخاب کن',
                  ),
                  detail: tr(
                    context,
                    'Scan a server QR, enter its address, or choose from the verified list.',
                    'QR سرور را اسکن کن، نشانی‌اش را وارد کن یا از فهرست تأییدشده انتخاب کن.',
                  ),
                ),
                const SizedBox(height: LoomSpacing.md),
                _WelcomeStep(
                  number: 2,
                  icon: LoomIcons.person_outline_rounded,
                  title: tr(context, 'Make your profile', 'پروفایلت را بساز'),
                  detail: tr(
                    context,
                    'Choose a name your friends will recognize.',
                    'نامی انتخاب کن که دوستانت با آن بشناسندت.',
                  ),
                ),
                const SizedBox(height: LoomSpacing.md),
                _WelcomeStep(
                  number: 3,
                  icon: LoomIcons.key_rounded,
                  title: tr(context, 'Keep a way back', 'راه برگشت را نگه دار'),
                  detail: tr(
                    context,
                    'Save your recovery kit before you start chatting.',
                    'پیش از شروع گفتگو، نسخهٔ بازیابی‌ات را ذخیره کن.',
                  ),
                ),
              ],
            ),
          ),
          if (loomDevelopmentSurfacesEnabled) ...[
            const SizedBox(height: LoomSpacing.md),
            TextButton(
              onPressed: () => Navigator.pushNamed(context, '/design-lab'),
              child: Text(
                tr(context, 'Design Lab · debug only', 'آزمایش طراحی · توسعه'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _themeLabel(BuildContext context, LoomThemeMode mode) => switch (mode) {
  LoomThemeMode.light => tr(context, 'Light', 'روشن'),
  LoomThemeMode.dark => tr(context, 'Dark', 'تیره'),
  LoomThemeMode.oled => tr(context, 'OLED', 'OLED'),
};

class _WelcomeChoice<T> {
  const _WelcomeChoice(this.value, this.label);
  final T value;
  final String label;
}

class _WelcomeChoiceControl<T> extends StatelessWidget {
  const _WelcomeChoiceControl({
    required this.identifier,
    required this.icon,
    required this.label,
    required this.selectedLabel,
    required this.compactLabel,
    required this.selected,
    required this.onSelected,
    required this.choices,
    super.key,
  });

  final String identifier;
  final IconData icon;
  final String label;
  final String selectedLabel;
  final String compactLabel;
  final T selected;
  final ValueChanged<T> onSelected;
  final List<_WelcomeChoice<T>> choices;

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        elevation: const WidgetStatePropertyAll(0),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
        minimumSize: const WidgetStatePropertyAll(Size(196, 0)),
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LoomRadii.control),
          ),
        ),
      ),
      menuChildren: [
        LoomGlassSurface(
          blur: false,
          radius: LoomRadii.control,
          padding: const EdgeInsets.all(LoomSpacing.xxs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final choice in choices)
                Semantics(
                  selected: choice.value == selected,
                  child: MenuItemButton(
                    key: ValueKey('welcome-$identifier-${choice.label}'),
                    onPressed: () => onSelected(choice.value),
                    style: const ButtonStyle(
                      minimumSize: WidgetStatePropertyAll(
                        Size(0, LoomSizing.minTouch),
                      ),
                    ),
                    leadingIcon: choice.value == selected
                        ? const Icon(LoomIcons.check_rounded)
                        : const SizedBox.square(dimension: 20),
                    child: Text(choice.label),
                  ),
                ),
            ],
          ),
        ),
      ],
      builder: (context, controller, _) => Tooltip(
        message: '$label: $selectedLabel',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: ValueKey('welcome-$identifier-anchor'),
            onTap: () =>
                controller.isOpen ? controller.close() : controller.open(),
            borderRadius: BorderRadius.circular(LoomRadii.pill),
            child: Container(
              constraints: const BoxConstraints(
                minWidth: LoomSizing.minTouch,
                minHeight: LoomSizing.minTouch,
              ),
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: p.surfaceElevated.withAlphaFraction(.72),
                borderRadius: BorderRadius.circular(LoomRadii.pill),
                border: Border.all(color: p.borderStrong),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    icon,
                    size: LoomIconSize.compact,
                    color: p.textSecondary,
                  ),
                  const SizedBox(width: LoomSpacing.xxs),
                  Text(
                    compactLabel,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WelcomeBrand extends StatelessWidget {
  const _WelcomeBrand();

  @override
  Widget build(BuildContext context) {
    final reduce = LoomAccessibility.fromContext(context).reduceMotion;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduce ? 1 : 0, end: 1),
      duration: reduce ? Duration.zero : const Duration(milliseconds: 520),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => SizedBox(
        width: 264,
        height: 116,
        child: Stack(
          alignment: Alignment.center,
          children: [
            for (final sign in [-1, 1])
              Transform.translate(
                offset: Offset(sign * 84.0 * t, sign * 14.0 * t),
                child: Transform.rotate(
                  angle: sign * t * .17,
                  child: CircleAvatar(
                    radius: 22,
                    backgroundColor: context.loom.primaryContainer,
                    child: Icon(
                      sign == 1
                          ? LoomIcons.send_rounded
                          : LoomIcons.key_rounded,
                      color: context.loom.primaryStrong,
                      size: 20,
                    ),
                  ),
                ),
              ),
            Transform.scale(scale: .75 + .25 * t, child: child),
          ],
        ),
      ),
      child: const LoomBrandMark(size: 88, glow: false),
    );
  }
}

class _WelcomeStep extends StatelessWidget {
  const _WelcomeStep({
    required this.number,
    required this.icon,
    required this.title,
    required this.detail,
  });

  final int number;
  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: p.primary.withAlphaFraction(.10),
            borderRadius: BorderRadius.circular(LoomRadii.compact),
          ),
          child: Icon(icon, color: p.primary, size: 19),
        ),
        const SizedBox(width: LoomSpacing.sm),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    '$number',
                    textDirection: TextDirection.ltr,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: p.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: LoomSpacing.xxs),
                  Expanded(
                    child: Text(
                      title,
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                detail,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: p.textSecondary,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
