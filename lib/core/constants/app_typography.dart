import 'package:flutter/material.dart';

/// 文字のスタイル。
///
/// フォントは端末のものを使う（実行時のダウンロードはしない）。
/// 本文は fontFamily 無指定（Android の日本語は Noto Sans CJK）、
/// 見出し・理念・ミニインサイトは `serif`（端末の明朝。無い端末は自動でゴシック）。
/// ラテン文字用の小さなフォントも同梱しない（Roboto で十分で、アプリを大きくしない）。
abstract final class AppTypography {
  static const String serifFamily = 'serif';

  /// 理念・問いかけ — 明朝 18sp, 行間1.8
  static TextStyle get philosophy => const TextStyle(
        fontFamily: serifFamily,
        fontWeight: FontWeight.w400,
        fontSize: 18,
        height: 1.8,
      );

  /// 見出し — 20sp, 行間1.5
  static TextStyle get heading => const TextStyle(
        fontWeight: FontWeight.w500,
        fontSize: 20,
        height: 1.5,
      );

  /// 本文 — 15sp, 行間1.6
  static TextStyle get body => const TextStyle(
        fontWeight: FontWeight.w400,
        fontSize: 15,
        height: 1.6,
      );

  /// 補助 — 13sp, 行間1.5
  static TextStyle get caption => const TextStyle(
        fontWeight: FontWeight.w400,
        fontSize: 13,
        height: 1.5,
      );

  /// 数値・データ — Light 28sp, 行間1.3
  static TextStyle get data => const TextStyle(
        fontWeight: FontWeight.w300,
        fontSize: 28,
        height: 1.3,
      );

  /// ミニインサイト — 明朝 16sp, 行間1.8
  static TextStyle get miniInsight => const TextStyle(
        fontFamily: serifFamily,
        fontWeight: FontWeight.w400,
        fontSize: 16,
        height: 1.8,
      );

  /// 画面の見出し（ホームの挨拶など） — 明朝 26sp
  static TextStyle get display => const TextStyle(
        fontFamily: serifFamily,
        fontWeight: FontWeight.w600,
        fontSize: 26,
        height: 1.35,
      );
}
