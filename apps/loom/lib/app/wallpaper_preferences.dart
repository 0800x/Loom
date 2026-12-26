class LoomWallpaper {
  const LoomWallpaper({
    this.style = defaultStyle,
    this.image,
    this.dim = .15,
    this.blur = false,
    this.blurAmount = 6,
    this.parallax = false,
  });
  final String style;
  final String? image;
  final double dim;
  final bool blur;
  final double blurAmount;
  final bool parallax;
  LoomWallpaper copyWith({double? dim, double? blurAmount, bool? parallax}) =>
      LoomWallpaper(
        style: style,
        image: image,
        dim: dim ?? this.dim,
        blur: blurAmount == null ? blur : blurAmount > 0,
        blurAmount: blurAmount ?? this.blurAmount,
        parallax: parallax ?? this.parallax,
      );

  /// Light default: the faint Weave. OLED resolves Weave to Solid at paint
  /// time (see chat_wallpaper.dart); the stored id stays `weave`.
  static const defaultStyle = 'weave';

  static const styles = [
    'weave',
    'warp',
    'knots',
    'solid',
    'gradient',
    'lagoon',
    'sakura',
    'citrus',
    'lilac',
    'jade',
    'twilight',
    'clay',
    'glacier',
    'photo',
  ];

  /// Legacy wallpaper ids from before the Weave redesign. Stored preferences
  /// keep working: pattern → weave, plain → solid, the colored gradients →
  /// the new soft green gradient. Photo and unknown ids are untouched.
  static const legacyStyles = <String, String>{
    'pattern': 'weave',
    'plain': 'solid',
    'ocean': 'gradient',
    'sage': 'gradient',
    'dusk': 'gradient',
    'sand': 'gradient',
    'aurora': 'gradient',
    'rose': 'gradient',
    'midnight': 'gradient',
    'lavender': 'gradient',
    'ice': 'gradient',
    'ember': 'gradient',
    'forest': 'gradient',
  };

  static String migrateStyle(Object? style) {
    if (style is String && legacyStyles.containsKey(style)) {
      return legacyStyles[style]!;
    }
    return style is String ? style : defaultStyle;
  }

  Map<String, Object?> toJson() => {
    'style': style,
    'image': image,
    'dim': dim,
    'blur': blur,
    'blurAmount': blurAmount,
    'parallax': parallax,
  };
  factory LoomWallpaper.fromJson(Map<String, dynamic> json) {
    final style = json['style'] is String
        ? migrateStyle(json['style'])
        : json['style'];
    final image = json['image'];
    final dim = json['dim'];
    final amount = json['blurAmount'] ?? 6;
    final motion = json['parallax'] ?? false;
    if (amount is! num ||
        !amount.isFinite ||
        amount < 0 ||
        amount > 24 ||
        motion is! bool) {
      throw const FormatException('Invalid wallpaper effects');
    }
    if (!styles.contains(style) ||
        dim is! num ||
        !dim.isFinite ||
        dim < 0 ||
        dim > .8 ||
        json['blur'] is! bool ||
        (style == 'photo' &&
            (image is! String ||
                !RegExp(r'^[a-f0-9]{32}\.jpg$').hasMatch(image)))) {
      throw const FormatException('Invalid wallpaper');
    }
    return LoomWallpaper(
      style: style as String,
      image: style == 'photo' ? image as String : null,
      dim: dim.toDouble(),
      blur: json['blur'] as bool,
      blurAmount: amount.toDouble(),
      parallax: motion,
    );
  }
}
