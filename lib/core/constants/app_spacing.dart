import 'package:flutter/material.dart';

abstract final class AppSpacing {
  /// 4dp — アイコンとテキスト間
  static const double xs = 4;

  /// 8dp — リスト項目間
  static const double sm = 8;

  /// 16dp — セクション内部
  static const double md = 16;

  /// 24dp — セクション間
  static const double lg = 24;

  /// 40dp — 画面上下マージン
  static const double xl = 40;

  /// 64dp — 理念テキスト前後
  static const double xxl = 64;

  /// 8dp — 小さな部品
  static const double radiusSm = 8;

  /// 12dp — 入力欄など
  static const double radiusMd = 12;

  /// 20dp — ダイアログ
  static const double radiusLg = 20;

  /// 22dp — カード
  static const double radiusCard = 22;

  /// 28dp — モーダル（ボトムシート）の上辺
  static const double radiusSheet = 28;

  /// 999dp — ボタン・チップ（ピル型）
  static const double radiusFull = 999;

  /// ボタンの高さ
  static const double buttonHeight = 52;

  /// カードのごく薄い影（ライト）。ダークでは [cardShadows] が空になる。
  static const List<BoxShadow> _lightShadow = [
    BoxShadow(
      offset: Offset(0, 6),
      blurRadius: 24,
      color: Color(0x12281E6E), // rgba(40,30,110,0.07)
    ),
  ];

  static List<BoxShadow> cardShadows(Brightness brightness) =>
      brightness == Brightness.light ? _lightShadow : const [];
}
