import 'package:flutter/material.dart';

/// Voxna の色のトークン。ロゴの青紫に合わせる。
///
/// 画面からは基本 `Theme.of(context).colorScheme` を使い、ここの値は
/// ColorScheme の定義（app_theme.dart）とグラフの系列色だけが参照する。
/// 文字・アイコンはすべて背景に対して 4.5:1 以上（test/button_contrast_test.dart で検査）。
abstract final class AppColors {
  // ---- Light ----
  static const lightBackground = Color(0xFFF6F5FB);
  static const lightCard = Color(0xFFFFFFFF);
  static const lightText = Color(0xFF1E1B2E);
  static const lightTextSecondary = Color(0xFF5E5A72);

  /// 控えめな文字（それでも 4.5:1 以上）。
  static const lightTextMuted = Color(0xFF6B6780);
  static const lightPrimary = Color(0xFF4F46B8);
  static const lightOnPrimary = Color(0xFFFFFFFF);
  static const lightPrimaryDark = Color(0xFF3A3290);

  /// 薄い面（選択中のタブ・バッジ・録音ボタンの輪）。
  static const lightPrimaryContainer = Color(0xFFE4E1F8);
  static const lightPrimarySoft = Color(0xFFECEAFB);
  static const lightBorder = Color(0xFFD9D6EA);
  static const lightSuccess = Color(0xFF2D7B72);
  static const lightSuccessContainer = Color(0xFFD5EDE9);
  static const lightOnSuccessContainer = Color(0xFF14423C);
  static const lightDanger = Color(0xFFB3261E);
  static const lightDangerContainer = Color(0xFFF9DEDC);
  static const lightOnDangerContainer = Color(0xFF410E0B);

  // ---- Dark（同じ色相の夜向け）----
  static const darkBackground = Color(0xFF0E0D16);
  static const darkCard = Color(0xFF181628);
  static const darkSurfaceHigh = Color(0xFF211E35);
  static const darkText = Color(0xFFECEAF6);
  static const darkTextSecondary = Color(0xFFB4AFCB);
  static const darkTextMuted = Color(0xFF9893B0);
  static const darkPrimary = Color(0xFFA9A0F5);
  static const darkOnPrimary = Color(0xFF1B1640);
  static const darkPrimaryContainer = Color(0xFF2E2A52);
  static const darkOnPrimaryContainer = Color(0xFFE4E1F8);
  static const darkBorder = Color(0xFF3A3656);
  static const darkSuccess = Color(0xFF7FCDBF);
  static const darkOnSuccess = Color(0xFF0B3B35);
  static const darkSuccessContainer = Color(0xFF1C4A43);
  static const darkOnSuccessContainer = Color(0xFFC4EDE5);
  static const darkDanger = Color(0xFFF2B8B5);
  static const darkOnDanger = Color(0xFF601410);
  static const darkDangerContainer = Color(0xFF8C1D18);
  static const darkOnDangerContainer = Color(0xFFF9DEDC);

  // ---- グラフ・リングの系列色（固定が要るもの）----
  static const lightChartEnergy = lightPrimary;
  static const lightChartClarity = Color(0xFF2A84B8);

  /// 氷の青を「文字」に使うときの濃い版（白・背景・薄い青の面の上で 4.5:1 以上）。
  static const lightChartClarityText = Color(0xFF1B6490);
  static const lightChartExpression = lightSuccess;
  static const lightChartTempo = Color(0xFFC0508A);
  static const darkChartEnergy = darkPrimary;
  static const darkChartClarity = Color(0xFF7FC0EA);
  static const darkChartExpression = darkSuccess;
  static const darkChartTempo = Color(0xFFF0A6C8);

  // ---- 気持ちの色（感情の輪の点・選択枠。装飾なので 3:1 以上。文字には使わない）----
  /// 順に: 悲しい・怒り・こわい・不安・自分を責める・疲れた・穏やか。
  static const lightEmotion = <String, Color>{
    'sad': Color(0xFF4F73AE),
    'angry': Color(0xFFC0573E),
    'scared': Color(0xFF7A5BB0),
    'anxious': Color(0xFFA9741A),
    'guilty': Color(0xFFA0577A),
    'tired': Color(0xFF6E7480),
    'calm': Color(0xFF2D7B72),
  };
  static const darkEmotion = <String, Color>{
    'sad': Color(0xFF8FAEDD),
    'angry': Color(0xFFE58A72),
    'scared': Color(0xFFB79BE0),
    'anxious': Color(0xFFE0B25A),
    'guilty': Color(0xFFD88BB0),
    'tired': Color(0xFFA3A9B5),
    'calm': Color(0xFF6FC5B8),
  };

  /// 感情の輪の核の色（未知の id は主色）。
  static Color emotion(String coreId, {required bool dark, required Color fallback}) =>
      (dark ? darkEmotion : lightEmotion)[coreId] ?? fallback;

  // ---- 明暗で選ぶ入口（ColorScheme を持たない場所・Painter 用）----
  static Color chartEnergy(bool dark) => dark ? darkChartEnergy : lightChartEnergy;
  static Color chartClarity(bool dark) => dark ? darkChartClarity : lightChartClarity;
  static Color chartExpression(bool dark) => dark ? darkChartExpression : lightChartExpression;
  static Color chartTempo(bool dark) => dark ? darkChartTempo : lightChartTempo;
  static Color textSecondary(bool dark) => dark ? darkTextSecondary : lightTextSecondary;
  static Color textMuted(bool dark) => dark ? darkTextMuted : lightTextMuted;
}
