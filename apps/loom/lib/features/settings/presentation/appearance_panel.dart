import 'package:loom_design/loom_design.dart';
import 'package:flutter/material.dart';

import '../../../app/appearance_preferences.dart';
import '../../../app/chat_wallpaper.dart';
import '../../../app/loom_strings.dart';
import 'chat_wallpaper_editor.dart';
import '../../media/presentation/compact_playback_bar.dart';

class LoomAppearancePanel extends StatefulWidget {
  const LoomAppearancePanel({
    required this.mode,
    required this.quality,
    required this.onThemeChanged,
    required this.onQualityChanged,
    super.key,
  });
  final LoomThemeMode mode;
  final LoomGlassQuality quality;
  final ValueChanged<LoomThemeMode> onThemeChanged;
  final ValueChanged<LoomGlassQuality> onQualityChanged;

  @override
  State<LoomAppearancePanel> createState() => _LoomAppearancePanelState();
}

class _LoomAppearancePanelState extends State<LoomAppearancePanel> {
  Widget _category(BuildContext context, String title) => Padding(
    padding: const EdgeInsetsDirectional.only(start: 12, top: 6),
    child: Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: context.loom.primary,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: context.loom.primary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    ),
  );
  Widget _section(
    BuildContext context,
    String title,
    Widget child, {
    String? detail,
  }) => LoomSettingsGroup(
    children: [
      Padding(
        padding: const EdgeInsets.all(LoomSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            if (detail != null) ...[
              const SizedBox(height: 4),
              Text(
                detail,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: context.loom.textSecondary,
                ),
              ),
            ],
            const SizedBox(height: LoomSpacing.sm),
            child,
          ],
        ),
      ),
    ],
  );

  Widget _previewColumn(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const RepaintBoundary(child: _PreviewCard()),
      const SizedBox(height: LoomSpacing.xs),
      Text(
        tr(
          context,
          'Changes apply immediately. Text size follows your device.',
          'تغییرات فوراً اعمال می‌شوند. اندازهٔ متن طبق تنظیمات دستگاه است.',
        ),
        style: Theme.of(context).textTheme.bodySmall,
      ),
    ],
  );

  Widget _themeCards(BuildContext context) {
    const modes = LoomThemeMode.values;
    return Row(
      children: [
        for (var i = 0; i < modes.length; i++) ...[
          if (i > 0) const SizedBox(width: LoomSpacing.xs),
          Expanded(
            child: _ThemeModeCard(
              key: ValueKey('appearance-theme-${modes[i].name}'),
              mode: modes[i],
              selected: widget.mode == modes[i],
              onTap: () => widget.onThemeChanged(modes[i]),
            ),
          ),
        ],
      ],
    );
  }

  Widget _accentSwatches(
    BuildContext context,
    LoomAppearanceScope? appearance,
  ) {
    final p = context.loom;
    return Wrap(
      spacing: LoomSpacing.xs,
      runSpacing: LoomSpacing.xs,
      children: [
        for (final option in <(int?, String)>[
          (null, tr(context, 'Default', 'پیش‌فرض')),
          (0xFF3B82F6, tr(context, 'Blue', 'آبی')),
          (0xFF8B5CF6, tr(context, 'Purple', 'بنفش')),
          (0xFF14B8A6, tr(context, 'Teal', 'سبزآبی')),
          (0xFFEC4899, tr(context, 'Pink', 'صورتی')),
          (0xFFF59E0B, tr(context, 'Amber', 'کهربایی')),
          (0xFF0066FF, tr(context, 'Azure', 'لاجوردی')),
          (0xFF0284C7, tr(context, 'Sky', 'آسمانی')),
          (0xFF0891B2, tr(context, 'Cyan', 'فیروزه‌ای')),
          (0xFF4F46E5, tr(context, 'Indigo', 'نیلی')),
          (0xFF6D28D9, tr(context, 'Iris', 'زنبقی')),
          (0xFFA855F7, tr(context, 'Orchid', 'ارغوانی')),
          (0xFFC026D3, tr(context, 'Magenta', 'سرخابی')),
          (0xFFE11D48, tr(context, 'Rose', 'گل‌سرخی')),
          (0xFFDC2626, tr(context, 'Ruby', 'یاقوتی')),
          (0xFFF97316, tr(context, 'Orange', 'نارنجی')),
          (0xFFD97706, tr(context, 'Copper', 'مسی')),
          (0xFFA16207, tr(context, 'Gold', 'طلایی')),
          (0xFF65A30D, tr(context, 'Lime', 'لیمویی')),
          (0xFF16A34A, tr(context, 'Leaf', 'سبز')),
          (0xFF059669, tr(context, 'Emerald', 'زمردی')),
          (0xFF0F766E, tr(context, 'Jade', 'یشمی')),
          (0xFF64748B, tr(context, 'Slate', 'سربی')),
          (0xFF78716C, tr(context, 'Stone', 'سنگی')),
        ])
          _AccentSwatch(
            label: option.$2,
            color: option.$1 == null ? p.primary : Color(option.$1!),
            selected: appearance?.accent == option.$1,
            onTap: appearance?.onAccentChanged == null
                ? null
                : () => appearance!.onAccentChanged!(option.$1),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final appearance = LoomAppearanceScope.maybeOf(context);
    final sections = <Widget>[
      _previewColumn(context),
      _section(context, tr(context, 'Theme', 'تم'), _themeCards(context)),
      _section(
        context,
        tr(context, 'Colour themes', 'تم‌های رنگی'),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final preset in [
                (tr(context, 'Iris', 'زنبق'), LoomThemeMode.light, 0xFF7351C9),
                (tr(context, 'Tide', 'موج'), LoomThemeMode.dark, 0xFF46D7CB),
                (
                  tr(context, 'Cherry', 'گیلاس'),
                  LoomThemeMode.light,
                  0xFFB32A58,
                ),
                (tr(context, 'Ember', 'اخگر'), LoomThemeMode.oled, 0xFFFFA369),
                (tr(context, 'Moss', 'خزه'), LoomThemeMode.light, 0xFF367A48),
                (tr(context, 'Polar', 'قطبی'), LoomThemeMode.oled, 0xFF82BAFF),
                (tr(context, 'Plum', 'آلو'), LoomThemeMode.dark, 0xFFE6A5FF),
                (tr(context, 'Honey', 'عسل'), LoomThemeMode.dark, 0xFFEAC064),
              ])
                Padding(
                  padding: EdgeInsets.zero,
                  child: ChoiceChip(
                    showCheckmark: false,
                    selectedColor: Color(preset.$3).withValues(alpha: .18),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    side: BorderSide(
                      color:
                          appearance?.accent == preset.$3 &&
                              widget.mode == preset.$2
                          ? Color(preset.$3)
                          : context.loom.border,
                    ),
                    label: Text(preset.$1),
                    avatar: CircleAvatar(
                      backgroundColor: Color(preset.$3),
                      child: Icon(
                        preset.$2 == LoomThemeMode.light
                            ? LoomIcons.light_mode_outlined
                            : LoomIcons.dark_mode_outlined,
                        size: 14,
                        color: preset.$2 == LoomThemeMode.light
                            ? Colors.white
                            : Colors.black,
                      ),
                    ),
                    selected:
                        widget.mode == preset.$2 &&
                        appearance?.accent == preset.$3,
                    onSelected: appearance?.onAccentChanged == null
                        ? null
                        : (_) {
                            widget.onThemeChanged(preset.$2);
                            appearance!.onAccentChanged!(preset.$3);
                          },
                  ),
                ),
            ],
          ),
        ),
        detail: tr(
          context,
          'Sets the display mode and accent. Keeps your wallpaper.',
          'حالت نمایش و رنگ اصلی عوض می‌شوند و پس‌زمینه حفظ می‌شود.',
        ),
      ),
      _section(
        context,
        tr(context, 'Music player', 'پخش‌کنندهٔ موسیقی'),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AnimatedBuilder(
              animation: Listenable.merge([loomMusicAtTop, loomMusicCompact]),
              builder: (context, _) {
                final mini = loomMusicCompact.value;
                final p = context.loom;
                return ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: SizedBox(
                    height: 136,
                    child: LoomWallpaperBackdrop(
                      child: Stack(
                        children: [
                          Center(
                            child: Icon(
                              LoomIcons.music_note_rounded,
                              color: p.primary.withValues(alpha: .5),
                              size: 52,
                            ),
                          ),
                          AnimatedAlign(
                            duration:
                                LoomAccessibility.fromContext(
                                  context,
                                ).reduceMotion
                                ? Duration.zero
                                : LoomMotion.base,
                            curve: Curves.easeOutCubic,
                            alignment: loomMusicAtTop.value
                                ? Alignment.topCenter
                                : Alignment.bottomCenter,
                            child: Padding(
                              padding: const EdgeInsets.all(8),
                              child: FractionallySizedBox(
                                widthFactor: 1,
                                child: LoomGlassSurface(
                                  radius: mini ? 28 : 16,
                                  liveBackdrop: true,
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: mini ? 3 : 12,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        LoomIcons.music_note_rounded,
                                        color: p.primary,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'Loom',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(
                                            context,
                                          ).textTheme.labelLarge,
                                        ),
                                      ),
                                      const Icon(LoomIcons.pause_rounded),
                                      if (!mini)
                                        const Icon(LoomIcons.close_rounded),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<bool>(
              valueListenable: loomMusicAtTop,
              builder: (context, top, _) => SizedBox(
                width: double.infinity,
                child: SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(
                      value: true,
                      label: Text(tr(context, 'Top', 'بالا')),
                    ),
                    ButtonSegment(
                      value: false,
                      label: Text(tr(context, 'Bottom', 'پایین')),
                    ),
                  ],
                  selected: {top},
                  onSelectionChanged: (v) => loomMusicAtTop.select(v.single),
                ),
              ),
            ),
            ValueListenableBuilder<bool>(
              valueListenable: loomMusicCompact,
              builder: (context, small, _) => SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  tr(context, 'Compact player', 'پخش‌کنندهٔ جمع‌وجور'),
                ),
                value: small,
                onChanged: loomMusicCompact.select,
              ),
            ),
          ],
        ),
      ),
      _section(
        context,
        tr(context, 'Accent color', 'رنگ اصلی'),
        _accentSwatches(context, appearance),
      ),
      LoomSettingsGroup(
        children: [
          LoomSettingsRow(
            icon: LoomIcons.wallpaper_rounded,
            title: tr(context, 'Chat wallpaper', 'پس‌زمینهٔ گفتگوها'),
            subtitle: tr(
              context,
              'Photo, presets, dimming and blur',
              'عکس، الگو، تیرگی و تاری',
            ),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const LoomWallpaperEditor()),
            ),
          ),
        ],
      ),
      _section(
        context,
        tr(context, 'Chat layout', 'چیدمان گفتگو'),
        _LoomSegmented<LoomChatDensity>(
          segments: [
            (
              LoomChatDensity.comfortable,
              LoomIcons.chat_bubble_outline_rounded,
              tr(context, 'Comfortable', 'راحت'),
            ),
            (
              LoomChatDensity.compact,
              LoomIcons.chat_bubble_rounded,
              tr(context, 'Compact', 'فشرده'),
            ),
          ],
          value: appearance?.chatDensity ?? LoomChatDensity.comfortable,
          onChanged: appearance?.onChatDensityChanged,
        ),
      ),
      _section(
        context,
        tr(context, 'Motion', 'حرکت'),
        _LoomSegmented<LoomMotionPreference>(
          segments: [
            (
              LoomMotionPreference.system,
              LoomIcons.devices_outlined,
              tr(context, 'Follow system', 'طبق سیستم'),
            ),
            (
              LoomMotionPreference.full,
              LoomIcons.shuffle_rounded,
              tr(context, 'Full motion', 'انیمیشن کامل'),
            ),
            (
              LoomMotionPreference.reduced,
              LoomIcons.pause,
              tr(context, 'Reduced motion', 'حرکت کمتر'),
            ),
          ],
          value: appearance?.motion ?? LoomMotionPreference.system,
          onChanged: appearance?.onMotionChanged,
        ),
        detail: tr(
          context,
          'System reduced motion is always respected.',
          'حرکت کمتر در تنظیمات سیستم همیشه رعایت می‌شود.',
        ),
      ),
      _section(
        context,
        tr(context, 'Glass effects', 'جلوه‌های شیشه‌ای'),
        _LoomSegmented<LoomGlassQuality>(
          segments: [
            (
              LoomGlassQuality.high,
              LoomIcons.chat_bubble_outline_rounded,
              tr(context, 'Full', 'کامل'),
            ),
            (
              LoomGlassQuality.reduced,
              LoomIcons.contrast_rounded,
              tr(context, 'Reduced', 'کمتر'),
            ),
            (
              LoomGlassQuality.disabled,
              LoomIcons.visibility_off_outlined,
              tr(context, 'Off', 'خاموش'),
            ),
          ],
          value: widget.quality,
          onChanged: widget.onQualityChanged,
        ),
        detail: tr(
          context,
          'Use reduced effects for smoother scrolling. Accessibility settings still apply.',
          'برای پیمایش روان‌تر، جلوه‌ها را کمتر کنید. تنظیمات دسترس‌پذیری همچنان رعایت می‌شوند.',
        ),
      ),
    ];
    final preview = sections.first;
    final groups = <Widget>[
      sections[1],
      _category(context, tr(context, "Colours", "رنگ‌ها")),
      sections[2],
      sections[4],
      _category(
        context,
        tr(context, 'Chats & backgrounds', 'گفتگو و پس‌زمینه'),
      ),
      sections[5],
      sections[6],
      _category(context, tr(context, 'Motion & transparency', 'حرکت و شفافیت')),
      sections[7],
      sections[8],
      _category(context, tr(context, 'Media & playback', 'رسانه و پخش')),
      sections[3],
    ];
    final compact = MediaQuery.sizeOf(context).height < 680;
    final controls = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in groups.skip(compact ? 1 : 0)) ...[
          section,
          const SizedBox(height: LoomSpacing.md),
        ],
      ],
    );
    return LayoutBuilder(
      builder: (context, constraints) => !compact && constraints.maxWidth >= 680
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 2, child: preview),
                const SizedBox(width: LoomSpacing.lg),
                Expanded(flex: 3, child: controls),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (compact) ...[
                  groups.first,
                  const SizedBox(height: LoomSpacing.md),
                ],
                preview,
                const SizedBox(height: LoomSpacing.lg),
                controls,
              ],
            ),
    );
  }
}

/// Header + framed live wallpaper preview with rounded 20 corners.
class _PreviewCard extends StatelessWidget {
  const _PreviewCard();

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    return LoomGlassSurface(
      radius: 24,
      liveBackdrop: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              LoomSpacing.md,
              LoomSpacing.sm,
              LoomSpacing.md,
              LoomSpacing.xs,
            ),
            child: Row(
              children: [
                Icon(
                  LoomIcons.auto_awesome_rounded,
                  size: LoomIconSize.compact,
                  color: p.primary,
                ),
                const SizedBox(width: LoomSpacing.xs),
                Expanded(
                  child: Text(
                    tr(context, 'Preview', 'پیش‌نمایش'),
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
              ],
            ),
          ),
          Container(height: 1, color: p.border),
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              bottom: Radius.circular(24),
            ),
            child: LoomWallpaperBackdrop(
              child: Column(
                children: [
                  const LoomAppearancePreviewMessages(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                    child: LoomGlassSurface(
                      radius: 26,
                      liveBackdrop: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            LoomIcons.attach_file_rounded,
                            color: p.textSecondary,
                            size: 20,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              tr(context, 'Message', 'پیام'),
                              style: TextStyle(color: p.textSecondary),
                            ),
                          ),
                          Icon(
                            LoomIcons.mic_none_rounded,
                            color: p.primary,
                            size: 22,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ThemeModeCard extends StatelessWidget {
  const _ThemeModeCard({
    required this.mode,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final LoomThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  LoomPalette get _previewPalette => switch (mode) {
    LoomThemeMode.light => LoomTheme.lightPalette,
    LoomThemeMode.dark => LoomTheme.darkPalette,
    LoomThemeMode.oled => LoomTheme.oledPalette,
  };

  Widget _bubble({
    required Color fill,
    required Color ink,
    required List<double> widths,
  }) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
    decoration: BoxDecoration(
      color: fill,
      borderRadius: BorderRadius.circular(9),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < widths.length; i++) ...[
          if (i > 0) const SizedBox(height: 3),
          Container(
            width: widths[i],
            height: 4,
            decoration: BoxDecoration(
              color: ink,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _mock(LoomPalette palette) => ClipRRect(
    borderRadius: BorderRadius.circular(LoomRadii.compact),
    child: ColoredBox(
      color: palette.background,
      child: Padding(
        padding: const EdgeInsets.all(7),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 14,
              alignment: AlignmentDirectional.centerStart,
              padding: const EdgeInsetsDirectional.only(start: 5),
              decoration: BoxDecoration(
                color: palette.surfaceElevated,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: palette.bubbleOutgoing,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 24,
                    height: 3,
                    decoration: BoxDecoration(
                      color: palette.borderStrong,
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 7),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _bubble(
                fill: palette.surfaceElevated,
                ink: palette.borderStrong,
                widths: const [34, 22],
              ),
            ),
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: _bubble(
                fill: palette.bubbleOutgoing,
                ink: palette.onBubbleOutgoing,
                widths: const [28],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    const radius = BorderRadius.all(Radius.circular(16));
    return Semantics(
      selected: selected,
      button: true,
      child: AnimatedContainer(
        duration: LoomMotion.component,
        curve: LoomMotion.standard,
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: radius,
          border: Border.all(
            color: selected ? p.primary : p.border,
            width: selected ? 2 : 1,
          ),
          // Subtle lift for the selected card only.
          boxShadow: [
            BoxShadow(
              color: p.shadow.withAlphaFraction(selected ? .12 : .05),
              blurRadius: selected ? 12 : 6,
              offset: Offset(0, selected ? 4 : 2),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(7),
              child: Column(
                children: [
                  Stack(
                    children: [
                      _mock(_previewPalette),
                      PositionedDirectional(
                        top: 12,
                        end: 12,
                        child: AnimatedContainer(
                          duration: LoomMotion.component,
                          curve: LoomMotion.standard,
                          width: 18,
                          height: 18,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: selected ? p.primary : p.surface,
                            border: Border.all(
                              color: selected ? p.primary : p.textMuted,
                              width: selected ? 2 : 1,
                            ),
                          ),
                          child: selected
                              ? Icon(
                                  LoomIcons.check,
                                  size: 12,
                                  color: p.onPrimary,
                                )
                              : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Text(
                    switch (mode) {
                      LoomThemeMode.light => tr(context, 'Light', 'روشن'),
                      LoomThemeMode.dark => tr(context, 'Dark', 'تاریک'),
                      LoomThemeMode.oled => 'OLED',
                    },
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: selected ? p.primary : p.textSecondary,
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

/// 40 px colour dot with a 2 px offset ring and a white check when selected.
class _AccentSwatch extends StatelessWidget {
  const _AccentSwatch({
    required this.label,
    required this.color,
    required this.selected,
    this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      selected: selected,
      label: label,
      child: AnimatedContainer(
        duration: LoomMotion.component,
        curve: LoomMotion.standard,
        width: 48,
        height: 48,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? color : Colors.transparent,
            width: 2,
          ),
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: AnimatedContainer(
              duration: LoomMotion.component,
              curve: LoomMotion.standard,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              alignment: Alignment.center,
              child: selected
                  ? const Icon(LoomIcons.check, size: 18, color: Colors.white)
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}

/// Segmented control with an icon + label per segment; the active segment
/// lifts onto the surface colour with a soft shadow.
class _LoomSegmented<T> extends StatelessWidget {
  const _LoomSegmented({
    required this.segments,
    required this.value,
    this.onChanged,
  });

  final List<(T, IconData, String)> segments;
  final T value;
  final ValueChanged<T>? onChanged;

  Widget _segment(BuildContext context, (T, IconData, String) segment) {
    final p = context.loom;
    final selected = segment.$1 == value;
    return Semantics(
      button: onChanged != null,
      selected: selected,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(LoomRadii.control - 3),
          onTap: onChanged == null ? null : () => onChanged!(segment.$1),
          child: AnimatedContainer(
            duration: LoomMotion.component,
            curve: LoomMotion.standard,
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 6),
            decoration: BoxDecoration(
              color: selected ? p.surface : Colors.transparent,
              borderRadius: BorderRadius.circular(LoomRadii.control - 3),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: p.shadow.withAlphaFraction(.08),
                        blurRadius: 5,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : const <BoxShadow>[],
            ),
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      segment.$2,
                      size: 15,
                      color: selected ? p.primary : p.textMuted,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      segment.$3,
                      maxLines: 1,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: selected ? p.textPrimary : p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.loom;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.surfaceMuted,
        borderRadius: BorderRadius.circular(LoomRadii.control),
      ),
      child: Row(
        children: [
          for (var i = 0; i < segments.length; i++) ...[
            if (i > 0) const SizedBox(width: 3),
            Expanded(child: _segment(context, segments[i])),
          ],
        ],
      ),
    );
  }
}
