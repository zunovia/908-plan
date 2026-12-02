import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_app/core/constants/app_colors.dart';
import 'package:zero_app/core/theme/app_theme.dart';
import 'package:zero_app/features/release/presentation/widgets/rel_styles.dart';

/// WCAG の相対輝度。
double lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final l1 = lum(a), l2 = lum(b);
  return (math.max(l1, l2) + 0.05) / (math.min(l1, l2) + 0.05);
}

/// 本文の下限。24px 以上の大きい文字だけ [largeTextMin] を許す。
const double normalTextMin = 4.5;
const double largeTextMin = 3.0;

void main() {
  test('contrast helper matches known values', () {
    expect(contrast(Colors.black, Colors.white), closeTo(21, 0.01));
    expect(contrast(Colors.white, Colors.white), closeTo(1, 0.001));
  });

  for (final entry in {
    'light': AppTheme.lightColorScheme,
    'dark': AppTheme.darkColorScheme,
  }.entries) {
    final s = entry.value;
    final name = entry.key;

    // 文字（4.5:1 以上）。card = 面 surfaceContainerLow。
    final pairs = <String, (Color, Color)>{
      'primary button (onPrimary on primary)': (s.onPrimary, s.primary),
      'tonal (onPrimaryContainer on primaryContainer)': (s.onPrimaryContainer, s.primaryContainer),
      'body on surface': (s.onSurface, s.surface),
      'body on card': (s.onSurface, s.surfaceContainerLow),
      'body on elevated surface': (s.onSurface, s.surfaceContainerHigh),
      'secondary text on surface': (s.onSurfaceVariant, s.surface),
      'secondary text on card': (s.onSurfaceVariant, s.surfaceContainerLow),
      'secondary text on tonal surface': (s.onSurfaceVariant, s.surfaceContainerHighest),
      'muted (outline) on surface': (s.outline, s.surface),
      'muted (outline) on card': (s.outline, s.surfaceContainerLow),
      'primary text on surface': (s.primary, s.surface),
      'primary text on card': (s.primary, s.surfaceContainerLow),
      'error button (onError on error)': (s.onError, s.error),
      'error text on surface': (s.error, s.surface),
      'error text on card': (s.error, s.surfaceContainerLow),
      'success text on surface': (s.tertiary, s.surface),
      'success text on card': (s.tertiary, s.surfaceContainerLow),
      'onTertiaryContainer on tertiaryContainer': (s.onTertiaryContainer, s.tertiaryContainer),
      'onErrorContainer on errorContainer': (s.onErrorContainer, s.errorContainer),
      'snackbar text': (s.onInverseSurface, s.inverseSurface),
      'selected tab label on surface': (s.onSurface, s.surfaceContainerLow),
    };
    for (final p in pairs.entries) {
      test('$name: ${p.key} >= $normalTextMin:1', () {
        final r = contrast(p.value.$1, p.value.$2);
        expect(r, greaterThanOrEqualTo(normalTextMin), reason: '${p.key} = ${r.toStringAsFixed(2)}');
      });
    }

    test('$name: chart series are visible on the card (>= 3:1, graphics)', () {
      final dark = s.brightness == Brightness.dark;
      for (final c in [
        AppColors.chartEnergy(dark),
        AppColors.chartClarity(dark),
        AppColors.chartExpression(dark),
        AppColors.chartTempo(dark),
      ]) {
        expect(contrast(c, s.surfaceContainerLow), greaterThanOrEqualTo(largeTextMin));
      }
    });

    // 手放す画面の文字色（RelPalette.of を実際に呼ぶ）× 実際の背景（面・カード・薄色チップ/帯を合成した色）。
    testWidgets('$name: RelPalette text colours >= $normalTextMin:1 on every real background', (tester) async {
      late RelPalette p;
      await tester.pumpWidget(MaterialApp(
        theme: name == 'light' ? AppTheme.light : AppTheme.dark,
        home: Builder(builder: (context) {
          p = RelPalette.of(context);
          return const SizedBox();
        }),
      ));
      final backgrounds = <String, Color>{
        'surface': p.surface,
        'card': s.surfaceContainerLow,
        'elevated': s.surfaceContainerHigh,
        'tonal': s.surfaceContainerHighest,
        for (final a in [0.06, 0.08, 0.10, 0.12, 0.16, 0.2]) ...{
          'ice@$a on surface': Color.alphaBlend(p.ice.withValues(alpha: a), p.surface),
          'ice@$a on card': Color.alphaBlend(p.ice.withValues(alpha: a), s.surfaceContainerLow),
        },
        'accent@0.12 on surface': Color.alphaBlend(p.accent.withValues(alpha: 0.12), p.surface),
        'accent@0.12 on card': Color.alphaBlend(p.accent.withValues(alpha: 0.12), s.surfaceContainerLow),
      };
      final texts = <String, Color>{
        'text': p.text,
        'subText': p.subText,
        'accent': p.accent,
        'iceText': p.iceText,
      };
      for (final t in texts.entries) {
        for (final b in backgrounds.entries) {
          final r = contrast(t.value, b.value);
          expect(r, greaterThanOrEqualTo(normalTextMin), reason: '${t.key} on ${b.key} = ${r.toStringAsFixed(2)}');
        }
      }
      // 罫線・リング・点など文字でないもの（3:1）。
      expect(contrast(p.muted, p.surface), greaterThanOrEqualTo(largeTextMin));
      expect(contrast(p.ice, s.surfaceContainerLow), greaterThanOrEqualTo(largeTextMin));
    });

    testWidgets('$name: FilledButton label colour differs from background and is readable', (tester) async {
      await tester.pumpWidget(MaterialApp(
        theme: name == 'light' ? AppTheme.light : AppTheme.dark,
        home: Scaffold(
          body: FilledButton(onPressed: () {}, child: const Text('done')),
        ),
      ));
      final material = tester.widget<Material>(
        find.descendant(of: find.byType(FilledButton), matching: find.byType(Material)).first,
      );
      final fg = material.textStyle!.color!;
      final bg = material.color!;
      expect(fg, isNot(equals(bg)));
      expect(contrast(fg, bg), greaterThanOrEqualTo(normalTextMin));
    });
  }
}
