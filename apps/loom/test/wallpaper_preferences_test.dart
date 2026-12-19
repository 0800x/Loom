import 'package:flutter_test/flutter_test.dart';
import 'package:loom_next/app/wallpaper_preferences.dart';

void main() {
  test(
    'legacy blur switch migrates without changing dim or enabling motion',
    () {
      final value = LoomWallpaper.fromJson({
        'style': 'photo',
        'image': '${'a' * 32}.jpg',
        'dim': .3,
        'blur': true,
      });
      expect(value.blurAmount, 6);
      expect(value.parallax, false);
      expect(value.dim, .3);
      final changed = value.copyWith(blurAmount: 18, parallax: true);
      final restored = LoomWallpaper.fromJson(changed.toJson());
      expect(restored.blurAmount, 18);
      expect(restored.parallax, true);
      expect(restored.dim, .3);
      expect(restored.image, value.image);
      expect(restored.copyWith(blurAmount: 0).blur, false);
    },
  );
  test('wallpaper import rejects invalid intensity and motion values', () {
    for (final amount in [-1, 25, double.nan, double.infinity, '6']) {
      expect(
        () => LoomWallpaper.fromJson({
          ...const LoomWallpaper().toJson(),
          'blurAmount': amount,
        }),
        throwsFormatException,
      );
    }
    expect(
      () => LoomWallpaper.fromJson({
        ...const LoomWallpaper().toJson(),
        'parallax': 'true',
      }),
      throwsFormatException,
    );
    for (final style in LoomWallpaper.styles.where((v) => v != 'photo')) {
      expect(
        LoomWallpaper.fromJson(LoomWallpaper(style: style).toJson()).style,
        style,
      );
    }
  });
  test('legacy wallpaper ids migrate to the Weave redesign', () {
    const legacy = {
      'pattern': 'weave',
      'plain': 'solid',
      'ocean': 'gradient',
      'forest': 'gradient',
      'ember': 'gradient',
    };
    legacy.forEach((from, to) {
      final value = LoomWallpaper.fromJson({
        'style': from,
        'dim': .1,
        'blur': false,
      });
      expect(value.style, to);
    });
    expect(LoomWallpaper.defaultStyle, 'weave');
    expect(const LoomWallpaper().style, 'weave');
    expect(
      LoomWallpaper.styles,
      containsAll(['weave', 'warp', 'knots', 'solid', 'gradient', 'photo']),
    );
    for (final gone in LoomWallpaper.legacyStyles.keys) {
      expect(LoomWallpaper.styles, isNot(contains(gone)));
    }
  });
}
