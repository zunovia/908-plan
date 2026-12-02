// 手放す画面の文字と色。Voxna のトークン（AppTypography / ColorScheme）をそのまま使う。

import 'package:flutter/material.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_typography.dart';

abstract final class RelStyles {
  /// 見出し 20sp。
  static TextStyle get heading => AppTypography.heading;

  /// 本文 15sp。
  static TextStyle get body => AppTypography.body;

  /// 補助 13sp。
  static TextStyle get caption => AppTypography.caption;

  /// 数値 28sp。
  static TextStyle get data => AppTypography.data;

  /// 考え方・語りかけ（明朝）18sp。
  static TextStyle get philosophy => AppTypography.philosophy;

  /// 短い一文（明朝）16sp。
  static TextStyle get line => AppTypography.miniInsight;
}

/// 画面の明暗に合わせた Voxna の色（ColorScheme から取る）。
class RelPalette {
  const RelPalette({
    required this.text,
    required this.subText,
    required this.muted,
    required this.accent,
    required this.ice,
    required this.iceText,
    required this.calm,
    required this.surface,
    required this.surfaceSecondary,
    required this.border,
  });

  factory RelPalette.of(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final dark = s.brightness == Brightness.dark;
    return RelPalette(
      text: s.onSurface,
      subText: s.onSurfaceVariant,
      muted: s.outline,
      accent: s.primary,
      ice: dark ? AppColors.darkChartClarity : AppColors.lightChartClarity,
      iceText: dark ? AppColors.darkChartClarity : AppColors.lightChartClarityText,
      calm: s.tertiary,
      surface: s.surface,
      surfaceSecondary: s.surfaceContainerLow,
      border: s.outlineVariant,
    );
  }

  final Color text;
  final Color subText;
  final Color muted;

  /// 主色。
  final Color accent;

  /// 氷の青（涼しいアクセント）。溶ける演出・呼吸リング。
  final Color ice;

  /// 氷の青の「文字用」。ice は図形・演出用で、文字には必ずこちらを使う（4.5:1）。
  final Color iceText;
  final Color calm;
  final Color surface;
  final Color surfaceSecondary;
  final Color border;
}
