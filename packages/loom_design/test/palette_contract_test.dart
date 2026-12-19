import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loom_design/loom_design.dart';

double _luminance(Color color) {
  double channel(double c) =>
      c <= 0.03928 ? c / 12.92 : math.pow((c + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * channel(color.r) +
      0.7152 * channel(color.g) +
      0.0722 * channel(color.b);
}

/// WCAG 2.x contrast ratio; translucent foregrounds are composited over [bg].
double _contrast(Color fg, Color bg) {
  final composed = Color.alphaBlend(fg, bg);
  final a = _luminance(composed);
  final b = _luminance(bg);
  final hi = a > b ? a : b;
  final lo = a > b ? b : a;
  return (hi + .05) / (lo + .05);
}

const _themes = <String, LoomPalette Function()>{
  'light': _light,
  'dark': _dark,
  'oled': _oled,
};

LoomPalette _light() => LoomTheme.lightPalette;
LoomPalette _dark() => LoomTheme.darkPalette;
LoomPalette _oled() => LoomTheme.oledPalette;

void main() {
  test('palette fields hold the spec values in every theme', () {
    final light = LoomTheme.lightPalette;
    expect(light.background, const Color(0xFFF4F7FA));
    expect(light.primary, const Color(0xFF007482));
    expect(light.connectivity, const Color(0xFF0E7C95));
    expect(light.critical, const Color(0xFFC2413B));
    expect(light.primaryStrong, const Color(0xFF005965));
    expect(light.primaryContainer, const Color(0xFFD6F3F4));
    expect(light.bubbleOutgoing, const Color(0xFFCEF3ED));
    expect(light.readReceipt, light.primary);
    expect(light.online, light.connectivity);

    final dark = LoomTheme.darkPalette;
    expect(dark.background, const Color(0xFF091222));
    expect(dark.primary, const Color(0xFF52E3D0));
    expect(dark.onPrimary, const Color(0xFF04221A));
    expect(dark.bubbleOutgoing, const Color(0xFF124D59));

    final oled = LoomTheme.oledPalette;
    expect(oled.background, const Color(0xFF000000));
    expect(oled.surface, const Color(0xFF070D13));
    expect(oled.primary, const Color(0xFF52E3D0));
  });

  test('every theme provides a complete avatar palette without blue default',
      () {
    for (final entry in _themes.entries) {
      final p = entry.value();
      expect(p.avatarBackgrounds, hasLength(8), reason: entry.key);
      expect(p.avatarForegrounds, hasLength(8), reason: entry.key);
      for (var i = 0; i < 8; i++) {
        expect(
          _contrast(p.avatarForegrounds[i], p.avatarBackgrounds[i]),
          greaterThanOrEqualTo(4.5),
          reason: '${entry.key} avatar $i',
        );
      }
    }
    final light = LoomTheme.lightPalette;
    final first = light.avatarColorsFor('someone');
    expect(first, light.avatarColorsFor('someone'));
    expect(light.avatarBackgrounds, contains(first.$1));
  });

  test('WCAG: body text is 4.5:1 and meaningful graphics are 3:1', () {
    for (final entry in _themes.entries) {
      final p = entry.value();
      final name = entry.key;
      void body(Color fg, Color bg, String label) => expect(
            _contrast(fg, bg),
            greaterThanOrEqualTo(4.5),
            reason: '$name $label',
          );
      void graphic(Color fg, Color bg, String label) => expect(
            _contrast(fg, bg),
            greaterThanOrEqualTo(3),
            reason: '$name $label',
          );
      body(p.textPrimary, p.background, 'textPrimary/background');
      body(p.textSecondary, p.surface, 'textSecondary/surface');
      body(p.textMuted, p.surfaceMuted, 'textMuted/surfaceMuted');
      body(p.onPrimary, p.primary, 'onPrimary/primary');
      body(p.primaryStrong, p.primaryContainer, 'primaryStrong/container');
      body(p.onPrimaryContainer, p.primaryContainer, 'onContainer/container');
      body(p.onBubbleOutgoing, p.bubbleOutgoing, 'bubble text (mine)');
      body(p.onBubbleIncoming, p.bubbleIncoming, 'bubble text (theirs)');
      body(p.primaryStrong, p.bubbleOutgoing, 'links on outgoing bubble');
      graphic(p.primary, p.surface, 'primary/surface');
      graphic(p.critical, p.surface, 'critical/surface');
      graphic(p.warning, p.surface, 'warning/surface');
      graphic(p.info, p.surface, 'info/surface');
      graphic(p.connectivity, p.surface, 'connectivity/surface');
      graphic(p.success, p.surface, 'success/surface');
    }
  });

  test('copyWith and lerp cover every field', () {
    final light = LoomTheme.lightPalette;
    final dark = LoomTheme.darkPalette;
    expect(light.copyWith().primary, light.primary);
    expect(light.copyWith(primary: dark.primary).primary, dark.primary);
    expect(light.copyWith(primaryStrong: dark.primaryStrong).primaryStrong,
        dark.primaryStrong);
    expect(light.copyWith(bubbleOutgoing: dark.bubbleOutgoing).bubbleOutgoing,
        dark.bubbleOutgoing);
    expect(light.lerp(dark, 0).primary, light.primary);
    expect(light.lerp(dark, 1).primary, dark.primary);
    expect(light.lerp(dark, 1).routeNearby, dark.routeNearby);
    expect(light.lerp(dark, 1).avatarBackgrounds, dark.avatarBackgrounds);
    expect(light.lerp(null, .5), same(light));
  });

  test('route and delivery colors are defined for every route kind', () {
    for (final entry in _themes.entries) {
      final p = entry.value();
      for (final kind in LoomRouteKind.values) {
        expect(p.routeColor(kind), isNotNull, reason: entry.key);
      }
      expect(p.routeColor(LoomRouteKind.homeNode), p.primary);
    }
  });

  test(
      'forbidden legacy colors never ship in app, package, tool or service sources',
      () {
    final root = _repoRoot();
    // Stored reversed so this repository never contains the literal values.
    final forbidden = [
      'CE1F6F',
      'ED5EDE',
      '4F8FCF',
      '5F8FAF',
      '0F3F7F',
      '4E7E4F',
      '7DCDDE',
      '82D30A',
      'C2248A',
      '980A5F',
      'C82A4F',
      'F6285C',
      '2576D7',
      'E97B8D',
      '74A5C7',
      '6A4B9C',
      '01A1A2',
      'F051E1',
      '0404C4',
      '7262E2',
      'CE0933',
    ].map((e) => e.split('').reversed.join()).toList();
    final pattern = RegExp(
      '(${forbidden.join('|')})',
      caseSensitive: false,
    );
    const scanned = [
      'apps',
      'packages',
      'tools',
      'services',
      'assets',
      'scripts'
    ];
    const extensions = [
      '.dart',
      '.go',
      '.ts',
      '.js',
      '.cjs',
      '.mjs',
      '.css',
      '.html',
      '.svg',
      '.xml',
      '.json',
      '.kt',
      '.swift',
      '.plist',
      '.yaml',
      '.yml',
      '.py',
    ];
    final offenders = <String>[];
    for (final dir in scanned) {
      final base = Directory('${root.path}/$dir');
      if (!base.existsSync()) continue;
      for (final file in base.listSync(recursive: true)) {
        if (file is! File) continue;
        final path = file.path;
        if (path.contains('/build/') ||
            path.contains('/.dart_tool/') ||
            path.contains('/node_modules/') ||
            path.contains('/goldens/') ||
            path.contains('/Pods/') ||
            path.endsWith('palette_contract_test.dart') ||
            !extensions.any(path.endsWith)) {
          continue;
        }
        final text = file.readAsStringSync();
        if (pattern.hasMatch(text)) {
          offenders.add(path.substring(root.path.length + 1));
        }
      }
    }
    expect(offenders, isEmpty, reason: 'forbidden legacy colors found');
  });
}

Directory _repoRoot() {
  var dir = Directory.current.absolute;
  while (!Directory('${dir.path}/apps').existsSync()) {
    final parent = dir.parent;
    if (parent.path == dir.path) {
      throw StateError('repository root not found from ${Directory.current}');
    }
    dir = parent;
  }
  return dir;
}
