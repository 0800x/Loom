import 'package:flutter/services.dart';
import 'package:flutter/material.dart';

import 'loom_tokens.dart';
import 'loom_interactions.dart';

enum LoomThemeMode { light, dark, oled }

/// Delivery routes. Each route always pairs its color with a distinct
/// icon/shape so state never relies on color alone.
enum LoomRouteKind { homeNode, federation, lan, nearby }

/// A theme-aware modal scrim so barriers melt into both appearances.
///
/// White + emerald identity: white dominates light surfaces, one fresh
/// emerald green is the only brand color, dark/OLED use green-tinted
/// neutrals. Green means primary actions, selection, outgoing bubbles,
/// links, focus, active nav and read ticks — nothing else.
@immutable
class LoomPalette extends ThemeExtension<LoomPalette> {
  const LoomPalette({
    required this.background,
    required this.surface,
    required this.surfaceMuted,
    required this.surfaceElevated,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.border,
    required this.borderStrong,
    required this.primary,
    required this.secondary,
    required this.connectivity,
    required this.warning,
    required this.critical,
    required this.info,
    required this.onPrimary,
    required this.shadow,
    required this.primaryStrong,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.bubbleOutgoing,
    required this.onBubbleOutgoing,
    required this.bubbleIncoming,
    required this.onBubbleIncoming,
    required this.success,
    required this.routeNearby,
    required this.avatarBackgrounds,
    required this.avatarForegrounds,
    this.scrim = const Color(0x59000000),
  });

  final Color background;
  final Color surface;
  final Color surfaceMuted;
  final Color surfaceElevated;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color border;
  final Color borderStrong;
  final Color primary;
  final Color secondary;
  final Color connectivity;
  final Color warning;
  final Color critical;
  final Color info;
  final Color onPrimary;
  final Color shadow;

  /// Barrier colour for modal routes, menus and popups.
  final Color scrim;

  /// Green text on tinted green surfaces; links on outgoing bubbles.
  final Color primaryStrong;

  /// Tonal green container: tonal buttons, selected rail/tab, chips,
  /// unread divider, focus/selection surfaces.
  final Color primaryContainer;
  final Color onPrimaryContainer;

  /// Outgoing message bubble fill and its text color.
  final Color bubbleOutgoing;
  final Color onBubbleOutgoing;

  /// Incoming message bubble fill and its text color.
  final Color bubbleIncoming;
  final Color onBubbleIncoming;

  /// Status-healthy only; always paired with a check icon.
  /// Call-accept uses success, decline uses critical.
  final Color success;

  /// Nearby (store-carry-forward) route color.
  final Color routeNearby;

  /// Deterministic avatar palette (8 entries, no blue default, no warm
  /// tones). Index 0 is the profile default avatar.
  final List<Color> avatarBackgrounds;
  final List<Color> avatarForegrounds;

  /// Read receipts are brand green (was Telegram blue).
  Color get readReceipt => primary;

  /// Presence/connectivity is teal, deliberately not green.
  Color get online => connectivity;

  /// Route color for [kind]; always paired with a distinct icon/shape.
  Color routeColor(LoomRouteKind kind) => switch (kind) {
        LoomRouteKind.homeNode => primary,
        LoomRouteKind.federation => info,
        LoomRouteKind.lan => connectivity,
        LoomRouteKind.nearby => routeNearby,
      };

  /// Deterministic avatar colors from a user id (stable across themes).
  (Color, Color) avatarColorsFor(String userId) {
    var hash = 0;
    for (final unit in userId.codeUnits) {
      hash = (hash * 31 + unit) & 0x7fffffff;
    }
    final index = hash % avatarBackgrounds.length;
    return (avatarBackgrounds[index], avatarForegrounds[index]);
  }

  @override
  LoomPalette copyWith({
    Color? background,
    Color? surface,
    Color? surfaceMuted,
    Color? surfaceElevated,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? border,
    Color? borderStrong,
    Color? primary,
    Color? secondary,
    Color? connectivity,
    Color? warning,
    Color? critical,
    Color? info,
    Color? onPrimary,
    Color? shadow,
    Color? primaryStrong,
    Color? primaryContainer,
    Color? onPrimaryContainer,
    Color? bubbleOutgoing,
    Color? onBubbleOutgoing,
    Color? bubbleIncoming,
    Color? onBubbleIncoming,
    Color? success,
    Color? routeNearby,
    List<Color>? avatarBackgrounds,
    List<Color>? avatarForegrounds,
    Color? scrim,
  }) =>
      LoomPalette(
        background: background ?? this.background,
        surface: surface ?? this.surface,
        surfaceMuted: surfaceMuted ?? this.surfaceMuted,
        surfaceElevated: surfaceElevated ?? this.surfaceElevated,
        textPrimary: textPrimary ?? this.textPrimary,
        textSecondary: textSecondary ?? this.textSecondary,
        textMuted: textMuted ?? this.textMuted,
        border: border ?? this.border,
        borderStrong: borderStrong ?? this.borderStrong,
        primary: primary ?? this.primary,
        secondary: secondary ?? this.secondary,
        connectivity: connectivity ?? this.connectivity,
        warning: warning ?? this.warning,
        critical: critical ?? this.critical,
        info: info ?? this.info,
        onPrimary: onPrimary ?? this.onPrimary,
        shadow: shadow ?? this.shadow,
        primaryStrong: primaryStrong ?? this.primaryStrong,
        primaryContainer: primaryContainer ?? this.primaryContainer,
        onPrimaryContainer: onPrimaryContainer ?? this.onPrimaryContainer,
        bubbleOutgoing: bubbleOutgoing ?? this.bubbleOutgoing,
        onBubbleOutgoing: onBubbleOutgoing ?? this.onBubbleOutgoing,
        bubbleIncoming: bubbleIncoming ?? this.bubbleIncoming,
        onBubbleIncoming: onBubbleIncoming ?? this.onBubbleIncoming,
        success: success ?? this.success,
        routeNearby: routeNearby ?? this.routeNearby,
        avatarBackgrounds: avatarBackgrounds ?? this.avatarBackgrounds,
        avatarForegrounds: avatarForegrounds ?? this.avatarForegrounds,
        scrim: scrim ?? this.scrim,
      );

  @override
  LoomPalette lerp(covariant LoomPalette? other, double t) {
    if (other == null) {
      return this;
    }
    Color c(Color a, Color b) => Color.lerp(a, b, t)!;
    List<Color> lerpList(List<Color> a, List<Color> b) => [
          for (var i = 0; i < a.length; i++) c(a[i], b[i]),
        ];
    return LoomPalette(
      background: c(background, other.background),
      surface: c(surface, other.surface),
      surfaceMuted: c(surfaceMuted, other.surfaceMuted),
      surfaceElevated: c(surfaceElevated, other.surfaceElevated),
      textPrimary: c(textPrimary, other.textPrimary),
      textSecondary: c(textSecondary, other.textSecondary),
      textMuted: c(textMuted, other.textMuted),
      border: c(border, other.border),
      borderStrong: c(borderStrong, other.borderStrong),
      primary: c(primary, other.primary),
      secondary: c(secondary, other.secondary),
      connectivity: c(connectivity, other.connectivity),
      warning: c(warning, other.warning),
      critical: c(critical, other.critical),
      info: c(info, other.info),
      onPrimary: c(onPrimary, other.onPrimary),
      shadow: c(shadow, other.shadow),
      primaryStrong: c(primaryStrong, other.primaryStrong),
      primaryContainer: c(primaryContainer, other.primaryContainer),
      onPrimaryContainer: c(onPrimaryContainer, other.onPrimaryContainer),
      bubbleOutgoing: c(bubbleOutgoing, other.bubbleOutgoing),
      onBubbleOutgoing: c(onBubbleOutgoing, other.onBubbleOutgoing),
      bubbleIncoming: c(bubbleIncoming, other.bubbleIncoming),
      onBubbleIncoming: c(onBubbleIncoming, other.onBubbleIncoming),
      success: c(success, other.success),
      routeNearby: c(routeNearby, other.routeNearby),
      avatarBackgrounds:
          lerpList(avatarBackgrounds, other.avatarBackgrounds),
      avatarForegrounds:
          lerpList(avatarForegrounds, other.avatarForegrounds),
      scrim: c(scrim, other.scrim),
    );
  }
}

abstract final class LoomTheme {
  // White + emerald. White dominates light surfaces; emerald is the only
  // brand color. Dark/OLED use green-tinted neutrals.
  static const LoomPalette _light = LoomPalette(
    background: Color(0xFFFFFFFF),
    surface: Color(0xFFFFFFFF),
    surfaceMuted: Color(0xFFF3F6F4),
    surfaceElevated: Color(0xFFFFFFFF),
    textPrimary: Color(0xFF101814),
    textSecondary: Color(0xFF4A5A52),
    textMuted: Color(0xFF5F6F67),
    border: Color(0x1A101814),
    borderStrong: Color(0x33101814),
    primary: Color(0xFF0B7D57),
    secondary: Color(0xFF1F5C45),
    connectivity: Color(0xFF0E7C95),
    warning: Color(0xFF9A5B00),
    critical: Color(0xFFC2413B),
    info: Color(0xFF2F5F9E),
    onPrimary: Color(0xFFFFFFFF),
    shadow: Color(0xFF0E1A14),
    scrim: Color(0x520A1410),
    primaryStrong: Color(0xFF086646),
    primaryContainer: Color(0xFFDDF3E8),
    onPrimaryContainer: Color(0xFF06402B),
    bubbleOutgoing: Color(0xFFD9F2E6),
    onBubbleOutgoing: Color(0xFF0F1F18),
    bubbleIncoming: Color(0xFFFFFFFF),
    onBubbleIncoming: Color(0xFF101814),
    success: Color(0xFF2E7D4F),
    routeNearby: Color(0xFF7A5AB8),
    avatarBackgrounds: [
      Color(0xFFDDF3E8),
      Color(0xFFD6EFEF),
      Color(0xFFE4F1D8),
      Color(0xFFE6EEF7),
      Color(0xFFEDE9F6),
      Color(0xFFF3EFD5),
      Color(0xFFDFEDE6),
      Color(0xFFE3F0F3),
    ],
    avatarForegrounds: [
      Color(0xFF086646),
      Color(0xFF0B6B78),
      Color(0xFF4B6B1F),
      Color(0xFF2F5F9E),
      Color(0xFF5B4A8A),
      Color(0xFF7A6416),
      Color(0xFF2F5F4C),
      Color(0xFF1F5E70),
    ],
  );

  // Green-tinted charcoal. Glass surfaces gain their depth from the
  // low-luminance background underneath.
  static const LoomPalette _dark = LoomPalette(
    background: Color(0xFF0D1512),
    surface: Color(0xFF131C18),
    surfaceMuted: Color(0xFF1A2420),
    surfaceElevated: Color(0xFF212D28),
    textPrimary: Color(0xFFEDF4F0),
    textSecondary: Color(0xFFA6B8AF),
    textMuted: Color(0xFF81958B),
    border: Color(0x18FFFFFF),
    borderStrong: Color(0x2EFFFFFF),
    primary: Color(0xFF3FCB8E),
    secondary: Color(0xFF8FD9B8),
    connectivity: Color(0xFF4FD1E8),
    warning: Color(0xFFE5AE4E),
    critical: Color(0xFFF2736B),
    info: Color(0xFF8DB4E8),
    onPrimary: Color(0xFF04221A),
    shadow: Color(0xFF000000),
    scrim: Color(0x8C040A07),
    primaryStrong: Color(0xFF7FE3B5),
    primaryContainer: Color(0xFF14382B),
    onPrimaryContainer: Color(0xFFC9F2DF),
    bubbleOutgoing: Color(0xFF1C5A43),
    onBubbleOutgoing: Color(0xFFF0FAF5),
    bubbleIncoming: Color(0xFF1A2420),
    onBubbleIncoming: Color(0xFFEDF4F0),
    success: Color(0xFF6FD39A),
    routeNearby: Color(0xFFBCA6F0),
    avatarBackgrounds: [
      Color(0xFF14382B),
      Color(0xFF123A40),
      Color(0xFF2B3A14),
      Color(0xFF1B2E4A),
      Color(0xFF2E2650),
      Color(0xFF3A3412),
      Color(0xFF1E3A30),
      Color(0xFF153640),
    ],
    avatarForegrounds: [
      Color(0xFF7FE3B5),
      Color(0xFF7FDCE8),
      Color(0xFFBFE37F),
      Color(0xFFA9C8F2),
      Color(0xFFC9BDF0),
      Color(0xFFEBD680),
      Color(0xFFA9DEC6),
      Color(0xFF8FD3E6),
    ],
  );

  // True black for OLED panels; surfaces stay hairline-separated.
  static const LoomPalette _oled = LoomPalette(
    background: Color(0xFF000000),
    surface: Color(0xFF070A09),
    surfaceMuted: Color(0xFF0E1311),
    surfaceElevated: Color(0xFF151B18),
    textPrimary: Color(0xFFF1F7F3),
    textSecondary: Color(0xFFA9BAB1),
    textMuted: Color(0xFF84988E),
    border: Color(0x1AFFFFFF),
    borderStrong: Color(0x32FFFFFF),
    primary: Color(0xFF3FCB8E),
    secondary: Color(0xFF8FD9B8),
    connectivity: Color(0xFF4FD1E8),
    warning: Color(0xFFE5AE4E),
    critical: Color(0xFFF2736B),
    info: Color(0xFF8DB4E8),
    onPrimary: Color(0xFF04221A),
    shadow: Color(0xFF000000),
    scrim: Color(0x9E000000),
    primaryStrong: Color(0xFF7FE3B5),
    primaryContainer: Color(0xFF0F2E23),
    onPrimaryContainer: Color(0xFFC9F2DF),
    bubbleOutgoing: Color(0xFF174D39),
    onBubbleOutgoing: Color(0xFFF0FAF5),
    bubbleIncoming: Color(0xFF111614),
    onBubbleIncoming: Color(0xFFF1F7F3),
    success: Color(0xFF6FD39A),
    routeNearby: Color(0xFFBCA6F0),
    avatarBackgrounds: [
      Color(0xFF14382B),
      Color(0xFF123A40),
      Color(0xFF2B3A14),
      Color(0xFF1B2E4A),
      Color(0xFF2E2650),
      Color(0xFF3A3412),
      Color(0xFF1E3A30),
      Color(0xFF153640),
    ],
    avatarForegrounds: [
      Color(0xFF7FE3B5),
      Color(0xFF7FDCE8),
      Color(0xFFBFE37F),
      Color(0xFFA9C8F2),
      Color(0xFFC9BDF0),
      Color(0xFFEBD680),
      Color(0xFFA9DEC6),
      Color(0xFF8FD3E6),
    ],
  );

  /// The midnight palette as data, for surfaces that stay intentionally dark
  /// regardless of the active theme (active call stage, media viewers).
  static LoomPalette get darkPalette => _dark;
  static LoomPalette get lightPalette => _light;
  static LoomPalette get oledPalette => _oled;

  static ThemeData light({String? fontFamily, Color? accent}) => _build(
        _accent(_light, accent),
        Brightness.light,
        fontFamily: fontFamily,
      );

  static ThemeData dark({String? fontFamily, Color? accent}) => _build(
        _accent(_dark, accent),
        Brightness.dark,
        fontFamily: fontFamily,
      );
  static ThemeData oled({String? fontFamily, Color? accent}) => _build(
        _accent(_oled, accent),
        Brightness.dark,
        fontFamily: fontFamily,
      );

  /// User accent overrides the primary directly (no fromSeed drift).
  /// Derived containers keep their palette values so contrast stays
  /// predictable; only the primary itself follows the accent.
  static LoomPalette _accent(LoomPalette palette, Color? accent) {
    if (accent == null) {
      return palette;
    }
    return palette.copyWith(primary: accent);
  }

  static ThemeData _build(
    LoomPalette p,
    Brightness brightness, {
    String? fontFamily,
  }) {
    final base = ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: fontFamily,
      scaffoldBackgroundColor: p.background,
      // Explicit ColorScheme from the palette — no fromSeed drift.
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: p.primary,
        onPrimary: p.onPrimary,
        primaryContainer: p.primaryContainer,
        onPrimaryContainer: p.onPrimaryContainer,
        secondary: p.secondary,
        onSecondary: p.onPrimary,
        secondaryContainer: p.secondary.withAlphaFraction(.18),
        onSecondaryContainer: p.textPrimary,
        tertiary: p.info,
        onTertiary: p.onPrimary,
        error: p.critical,
        onError: brightness == Brightness.dark
            ? const Color(0xFF3A0A10)
            : Colors.white,
        surface: p.surface,
        onSurface: p.textPrimary,
        surfaceContainerHighest: p.surfaceMuted,
        surfaceContainerHigh: p.surfaceMuted,
        surfaceContainer: p.surfaceMuted,
        surfaceContainerLow: p.surface,
        surfaceContainerLowest: p.surface,
        onSurfaceVariant: p.textSecondary,
        outline: p.borderStrong,
        outlineVariant: p.border,
        shadow: p.shadow,
        scrim: p.scrim,
        inverseSurface: p.textPrimary,
        onInverseSurface: p.background,
        inversePrimary: p.primary,
        surfaceTint: Colors.transparent,
      ),
    );
    // Persian text frequently appears inside English-mode strings (contact
    // names, message snippets). The platform default family has no
    // Arabic-script coverage, so Vazirmatn rides along as the first
    // fallback for every style; the explicit fa family keeps its own chain.
    final fallback = <String>[if (fontFamily != null) fontFamily, 'Vazirmatn'];
    TextStyle fb(TextStyle? style) =>
        style?.copyWith(fontFamilyFallback: fallback) ?? const TextStyle();
    final themed = base.copyWith(
      extensions: <ThemeExtension<dynamic>>[p],
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: LoomPageTransitionsBuilder(),
          TargetPlatform.iOS: LoomPageTransitionsBuilder(),
          TargetPlatform.macOS: LoomPageTransitionsBuilder(),
          TargetPlatform.windows: LoomPageTransitionsBuilder(),
          TargetPlatform.linux: LoomPageTransitionsBuilder(),
          TargetPlatform.fuchsia: LoomPageTransitionsBuilder(),
        },
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          disabledBackgroundColor: p.surfaceMuted,
          disabledForegroundColor: p.textMuted,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LoomRadii.control),
          ),
          textStyle: TextStyle(
            fontFamily: fontFamily,
            fontSize: 15,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          minimumSize: const Size(48, 52),
          backgroundColor: p.primary,
          foregroundColor: p.onPrimary,
          disabledBackgroundColor: p.surfaceMuted,
          disabledForegroundColor: p.textMuted,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LoomRadii.control),
          ),
        ),
      ),
      filledTonalButtonTheme: FilledTonalButtonThemeData(
        style: FilledTonalButton.styleFrom(
          minimumSize: const Size(48, 52),
          backgroundColor: p.primaryContainer,
          foregroundColor: p.onPrimaryContainer,
          disabledBackgroundColor: p.surfaceMuted,
          disabledForegroundColor: p.textMuted,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LoomRadii.control),
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 50),
          foregroundColor: p.primaryStrong,
          side: BorderSide(color: p.borderStrong),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LoomRadii.control),
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(LoomSizing.minTouch, LoomSizing.minTouch),
          foregroundColor: p.primaryStrong,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LoomRadii.control),
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          minimumSize: const Size.square(LoomSizing.minTouch),
          foregroundColor: p.textSecondary,
          shape: const CircleBorder(),
        ),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: p.primary,
        selectionColor: p.primaryContainer,
        selectionHandleColor: p.primary,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.surfaceElevated,
        contentTextStyle: TextStyle(color: p.textPrimary),
        actionTextColor: p.primaryStrong,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LoomRadii.control),
          side: BorderSide(color: p.borderStrong),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LoomRadii.sheet),
          side: BorderSide(color: p.borderStrong),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        titleTextStyle: base.textTheme.titleLarge?.copyWith(
          color: p.textPrimary,
          fontSize: LoomTypeScale.title,
          fontWeight: FontWeight.w600,
        ),
        contentTextStyle: base.textTheme.bodyMedium?.copyWith(
          color: p.textPrimary,
          fontSize: LoomTypeScale.body,
          height: LoomTypeScale.bodyHeight,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(LoomRadii.sheet),
          ),
        ),
        clipBehavior: Clip.antiAlias,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? p.onPrimary
              : p.surfaceElevated,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? p.primary
              : p.borderStrong,
        ),
        trackOutlineColor: WidgetStatePropertyAll(p.border),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? p.primary
              : Colors.transparent,
        ),
        checkColor: p.onPrimary,
        side: BorderSide(color: p.borderStrong),
      ),
      radioTheme: RadioThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? p.primary
              : p.textSecondary,
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surfaceMuted,
        selectedColor: p.primaryContainer,
        checkmarkColor: p.primaryStrong,
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LoomRadii.control),
        ),
        labelStyle: base.textTheme.labelMedium?.copyWith(color: p.textPrimary),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: p.primary,
        inactiveTrackColor: p.borderStrong,
        thumbColor: p.primary,
        overlayColor: p.primary.withAlphaFraction(.12),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.primary,
        linearTrackColor: p.borderStrong,
        circularTrackColor: p.border,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(LoomRadii.control),
          side: BorderSide(color: p.borderStrong),
        ),
        textStyle: base.textTheme.bodyMedium?.copyWith(color: p.textPrimary),
      ),
      dividerColor: p.border,
      dividerTheme: DividerThemeData(
        color: p.border,
        thickness: LoomBorders.hairline,
      ),
      splashFactory: InkRipple.splashFactory,
      iconTheme: IconThemeData(
        color: p.textSecondary,
        size: LoomIconSize.standard,
      ),
      appBarTheme: AppBarTheme(
        systemOverlayStyle: (base.brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          systemNavigationBarDividerColor: Colors.transparent,
          systemStatusBarContrastEnforced: false,
          systemNavigationBarContrastEnforced: false,
        ),
        backgroundColor: p.surface,
        foregroundColor: p.textPrimary,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.primaryContainer,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? p.primaryStrong
                : p.textSecondary,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            color: states.contains(WidgetState.selected)
                ? p.primaryStrong
                : p.textSecondary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.primaryContainer,
        selectedIconTheme: IconThemeData(color: p.primaryStrong),
        unselectedIconTheme: IconThemeData(color: p.textSecondary),
        selectedLabelTextStyle: TextStyle(color: p.primaryStrong),
        unselectedLabelTextStyle: TextStyle(color: p.textSecondary),
      ),
      textTheme: base.textTheme.copyWith(
        headlineSmall: base.textTheme.headlineSmall?.copyWith(
          fontSize: 24,
          height: 1.18,
          fontWeight: FontWeight.w700,
          color: p.textPrimary,
        ),
        headlineMedium: base.textTheme.headlineMedium?.copyWith(
          fontSize: LoomTypeScale.headline,
          height: LoomTypeScale.headlineHeight,
          fontWeight: FontWeight.w700,
          color: p.textPrimary,
        ),
        titleLarge: base.textTheme.titleLarge?.copyWith(
          fontSize: LoomTypeScale.titleLarge,
          height: LoomTypeScale.titleLargeHeight,
          fontWeight: FontWeight.w700,
          color: p.textPrimary,
        ),
        titleMedium: base.textTheme.titleMedium?.copyWith(
          fontSize: LoomTypeScale.title,
          height: LoomTypeScale.titleHeight,
          fontWeight: FontWeight.w600,
          color: p.textPrimary,
        ),
        titleSmall: base.textTheme.titleSmall?.copyWith(
          fontSize: 15,
          height: 1.30,
          fontWeight: FontWeight.w600,
          color: p.textPrimary,
        ),
        labelLarge: base.textTheme.labelLarge?.copyWith(
          fontSize: 13,
          height: LoomTypeScale.labelHeight,
          fontWeight: FontWeight.w700,
          color: p.textPrimary,
        ),
        bodyLarge: base.textTheme.bodyLarge?.copyWith(
          fontSize: LoomTypeScale.bodyLarge,
          height: LoomTypeScale.bodyLargeHeight,
          color: p.textPrimary,
        ),
        bodyMedium: base.textTheme.bodyMedium?.copyWith(
          fontSize: LoomTypeScale.body,
          height: LoomTypeScale.bodyHeight,
          color: p.textPrimary,
        ),
        bodySmall: base.textTheme.bodySmall?.copyWith(
          fontSize: LoomTypeScale.bodySmall,
          height: LoomTypeScale.bodySmallHeight,
          color: p.textSecondary,
        ),
        labelMedium: base.textTheme.labelMedium?.copyWith(
          fontSize: LoomTypeScale.label,
          height: LoomTypeScale.labelHeight,
          fontWeight: FontWeight.w600,
          color: p.textSecondary,
        ),
        labelSmall: base.textTheme.labelSmall?.copyWith(
          fontSize: LoomTypeScale.labelSmall,
          height: LoomTypeScale.labelHeight,
          fontWeight: FontWeight.w500,
          color: p.textSecondary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        helperMaxLines: 3,
        errorMaxLines: 3,
        filled: true,
        fillColor: p.surfaceMuted,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: LoomSpacing.sm,
          vertical: LoomSpacing.sm,
        ),
        hintStyle: TextStyle(color: p.textMuted),
        prefixIconColor: p.textMuted,
        suffixIconColor: p.textMuted,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LoomRadii.control),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LoomRadii.control),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LoomRadii.control),
          borderSide: BorderSide(color: p.primary, width: LoomBorders.standard),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(LoomRadii.control),
          borderSide: BorderSide(color: p.critical),
        ),
      ),
    );
    // The large copyWith above rebuilds its own textTheme; layer the
    // fallback chain on the finished result so every customized style
    // (sizes, colors, weights) keeps its overrides AND gains the fallback.
    final finished = themed.textTheme;
    return themed.copyWith(
      textTheme: finished.copyWith(
        displayLarge: fb(finished.displayLarge),
        displayMedium: fb(finished.displayMedium),
        displaySmall: fb(finished.displaySmall),
        headlineLarge: fb(finished.headlineLarge),
        headlineMedium: fb(finished.headlineMedium),
        headlineSmall: fb(finished.headlineSmall),
        titleLarge: fb(finished.titleLarge),
        titleMedium: fb(finished.titleMedium),
        titleSmall: fb(finished.titleSmall),
        bodyLarge: fb(finished.bodyLarge),
        bodyMedium: fb(finished.bodyMedium),
        bodySmall: fb(finished.bodySmall),
        labelLarge: fb(finished.labelLarge),
        labelMedium: fb(finished.labelMedium),
        labelSmall: fb(finished.labelSmall),
      ),
    );
  }
}

extension LoomThemeContext on BuildContext {
  LoomPalette get loom =>
      Theme.of(this).extension<LoomPalette>() ??
      LoomTheme.light().extension<LoomPalette>()!;
}
