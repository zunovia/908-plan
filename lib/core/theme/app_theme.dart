import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/app_spacing.dart';
import '../constants/app_typography.dart';

/// Voxna のテーマ。色は ColorScheme の役割で持ち、画面は scheme から取る。
///
/// 面の階段: surface=背景、surfaceContainerLow=カード面、surfaceContainerHigh=一段上の面、
/// surfaceContainerHighest=選択中・薄い面。補助文字は onSurfaceVariant。
abstract final class AppTheme {
  static const lightColorScheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.lightPrimary,
    onPrimary: AppColors.lightOnPrimary,
    primaryContainer: AppColors.lightPrimaryContainer,
    onPrimaryContainer: AppColors.lightPrimaryDark,
    secondary: AppColors.lightPrimaryDark,
    onSecondary: AppColors.lightOnPrimary,
    secondaryContainer: AppColors.lightPrimarySoft,
    onSecondaryContainer: AppColors.lightPrimaryDark,
    tertiary: AppColors.lightSuccess,
    onTertiary: AppColors.lightOnPrimary,
    tertiaryContainer: AppColors.lightSuccessContainer,
    onTertiaryContainer: AppColors.lightOnSuccessContainer,
    error: AppColors.lightDanger,
    onError: AppColors.lightOnPrimary,
    errorContainer: AppColors.lightDangerContainer,
    onErrorContainer: AppColors.lightOnDangerContainer,
    surface: AppColors.lightBackground,
    onSurface: AppColors.lightText,
    onSurfaceVariant: AppColors.lightTextSecondary,
    surfaceDim: AppColors.lightBackground,
    surfaceBright: AppColors.lightCard,
    surfaceContainerLowest: AppColors.lightCard,
    surfaceContainerLow: AppColors.lightCard,
    surfaceContainer: Color(0xFFF1EFF9),
    surfaceContainerHigh: AppColors.lightPrimarySoft,
    surfaceContainerHighest: AppColors.lightPrimaryContainer,
    outline: AppColors.lightTextMuted,
    outlineVariant: AppColors.lightBorder,
    shadow: Color(0xFF281E6E),
    scrim: Color(0xFF000000),
    inverseSurface: AppColors.lightText,
    onInverseSurface: AppColors.lightBackground,
    inversePrimary: AppColors.darkPrimary,
    surfaceTint: AppColors.lightPrimary,
  );

  static const darkColorScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: AppColors.darkPrimary,
    onPrimary: AppColors.darkOnPrimary,
    primaryContainer: AppColors.darkPrimaryContainer,
    onPrimaryContainer: AppColors.darkOnPrimaryContainer,
    secondary: AppColors.darkOnPrimaryContainer,
    onSecondary: AppColors.darkOnPrimary,
    secondaryContainer: AppColors.darkSurfaceHigh,
    onSecondaryContainer: AppColors.darkOnPrimaryContainer,
    tertiary: AppColors.darkSuccess,
    onTertiary: AppColors.darkOnSuccess,
    tertiaryContainer: AppColors.darkSuccessContainer,
    onTertiaryContainer: AppColors.darkOnSuccessContainer,
    error: AppColors.darkDanger,
    onError: AppColors.darkOnDanger,
    errorContainer: AppColors.darkDangerContainer,
    onErrorContainer: AppColors.darkOnDangerContainer,
    surface: AppColors.darkBackground,
    onSurface: AppColors.darkText,
    onSurfaceVariant: AppColors.darkTextSecondary,
    surfaceDim: AppColors.darkBackground,
    surfaceBright: AppColors.darkSurfaceHigh,
    surfaceContainerLowest: AppColors.darkBackground,
    surfaceContainerLow: AppColors.darkCard,
    surfaceContainer: Color(0xFF1D1A30),
    surfaceContainerHigh: AppColors.darkSurfaceHigh,
    surfaceContainerHighest: AppColors.darkPrimaryContainer,
    outline: AppColors.darkTextMuted,
    outlineVariant: AppColors.darkBorder,
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: AppColors.darkText,
    onInverseSurface: AppColors.darkBackground,
    inversePrimary: AppColors.lightPrimary,
    surfaceTint: AppColors.darkPrimary,
  );

  static ThemeData get dark => _build(darkColorScheme);
  static ThemeData get light => _build(lightColorScheme);

  static ThemeData _build(ColorScheme s) {
    const pill = StadiumBorder();
    final isLight = s.brightness == Brightness.light;
    final buttonText = AppTypography.body.copyWith(fontWeight: FontWeight.w700);
    const buttonSize = Size.fromHeight(AppSpacing.buttonHeight);

    return ThemeData(
      useMaterial3: true,
      brightness: s.brightness,
      colorScheme: s,
      scaffoldBackgroundColor: s.surface,
      canvasColor: s.surface,
      dividerColor: s.outlineVariant,
      dividerTheme: DividerThemeData(color: s.outlineVariant, space: 1),
      textTheme: TextTheme(
        headlineMedium: AppTypography.heading.copyWith(color: s.onSurface),
        bodyLarge: AppTypography.body.copyWith(color: s.onSurface),
        bodyMedium: AppTypography.caption.copyWith(color: s.onSurfaceVariant),
        displaySmall: AppTypography.data.copyWith(color: s.onSurface),
      ),
      cardTheme: CardTheme(
        color: s.surfaceContainerLow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusCard),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          shape: pill,
          minimumSize: buttonSize,
          textStyle: buttonText,
          elevation: 0,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          shape: pill,
          minimumSize: buttonSize,
          textStyle: buttonText,
          elevation: 0,
          backgroundColor: s.primary,
          foregroundColor: s.onPrimary,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          shape: pill,
          minimumSize: buttonSize,
          textStyle: buttonText,
          foregroundColor: s.primary,
          side: BorderSide(color: s.outlineVariant),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: pill,
          minimumSize: const Size(64, 44),
          textStyle: buttonText,
          foregroundColor: s.primary,
        ),
      ),
      chipTheme: ChipThemeData(
        shape: pill,
        side: BorderSide(color: s.outlineVariant),
        backgroundColor: s.surfaceContainerLow,
        selectedColor: s.primaryContainer,
        labelStyle: AppTypography.caption.copyWith(color: s.onSurface),
        secondaryLabelStyle:
            AppTypography.caption.copyWith(color: s.onPrimaryContainer),
        checkmarkColor: s.onPrimaryContainer,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: s.surfaceContainerLow,
        modalBackgroundColor: s.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(AppSpacing.radiusSheet),
          ),
        ),
      ),
      dialogTheme: DialogTheme(
        backgroundColor: s.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusSheet),
        ),
        titleTextStyle: AppTypography.heading.copyWith(color: s.onSurface),
        contentTextStyle: AppTypography.body.copyWith(color: s.onSurfaceVariant),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: s.inverseSurface,
        contentTextStyle:
            AppTypography.body.copyWith(color: s.onInverseSurface),
        actionTextColor: s.inversePrimary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd + 4),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        height: 84,
        backgroundColor: s.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shadowColor: Colors.transparent,
        indicatorColor: s.primaryContainer,
        indicatorShape: pill,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            size: 22,
            color: selected ? s.onPrimaryContainer : s.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return AppTypography.caption.copyWith(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: selected ? s.onSurface : s.onSurfaceVariant,
          );
        }),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: s.surfaceContainerLow,
        hintStyle: AppTypography.body.copyWith(color: s.onSurfaceVariant),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd + 4),
          borderSide: BorderSide(color: s.outlineVariant),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd + 4),
          borderSide: BorderSide(color: s.outlineVariant),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppSpacing.radiusMd + 4),
          borderSide: BorderSide(color: s.primary, width: 2),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: s.surface,
        foregroundColor: s.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: true,
        titleTextStyle: AppTypography.heading.copyWith(color: s.onSurface),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: s.onSurfaceVariant,
        textColor: s.onSurface,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected) ? s.onPrimary : s.outline,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (st) => st.contains(WidgetState.selected)
              ? s.primary
              : (isLight ? s.surfaceContainerHighest : s.surfaceContainerHigh),
        ),
      ),
    );
  }
}
