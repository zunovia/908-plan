import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zero_app/app.dart';
import 'package:zero_app/core/theme/app_theme.dart';

void main() {
  test('暗いテーマでは上下のバーの文字とボタンを明るくする', () {
    final style = systemBarsStyleFor(AppTheme.dark);
    expect(style.statusBarIconBrightness, Brightness.light);
    expect(style.systemNavigationBarIconBrightness, Brightness.light);
    expect(style.statusBarColor, Colors.transparent);
    expect(style.systemNavigationBarColor, AppTheme.dark.navigationBarTheme.backgroundColor);
  });

  test('明るいテーマでは上下のバーの文字とボタンを暗くする', () {
    final style = systemBarsStyleFor(AppTheme.light);
    expect(style.statusBarIconBrightness, Brightness.dark);
    expect(style.systemNavigationBarIconBrightness, Brightness.dark);
    expect(style.systemNavigationBarColor, AppTheme.light.navigationBarTheme.backgroundColor);
  });
}
