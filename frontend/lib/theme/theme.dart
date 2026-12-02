import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_icons.dart';

/// Theme của SOS Care. Mọi màu lấy từ [AppColors]; màn hình/widget nên đọc màu từ
/// `Theme.of(context).colorScheme` hoặc [AppColors] thay vì khai báo màu riêng.
class AppTheme {
  AppTheme._();

  static const Color _textDark = AppColors.ink800;
  static const Color _textMutedDark = AppColors.ink500;
  static const Color _textLight = AppColors.ink50;
  static const Color _textMutedLight = AppColors.ink400;

  /// Nút/icon quay lại, đóng... mặc định của Material cũng dùng Font Awesome cho đồng bộ.
  static final ActionIconThemeData _actionIcons = ActionIconThemeData(
    backButtonIconBuilder: (_) => const FaIcon(AppIcons.back),
    closeButtonIconBuilder: (_) => const FaIcon(AppIcons.close),
    drawerButtonIconBuilder: (_) => const FaIcon(AppIcons.menu),
    endDrawerButtonIconBuilder: (_) => const FaIcon(AppIcons.menu),
  );

  /// Cấu hình Light Theme
  static ThemeData get lightTheme {
    const scheme = ColorScheme(
      brightness: Brightness.light,
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      primaryContainer: AppColors.primarySoft,
      onPrimaryContainer: AppColors.primaryDeep,
      secondary: AppColors.secondary,
      onSecondary: AppColors.onSecondary,
      secondaryContainer: AppColors.secondarySoft,
      onSecondaryContainer: AppColors.secondaryDeep,
      tertiary: AppColors.success,
      onTertiary: AppColors.onSuccess,
      tertiaryContainer: AppColors.successSoft,
      onTertiaryContainer: AppColors.successDeep,
      error: AppColors.danger,
      onError: AppColors.onDanger,
      errorContainer: AppColors.dangerSoft,
      onErrorContainer: AppColors.dangerDeep,
      surface: AppColors.white,
      onSurface: _textDark,
      onSurfaceVariant: _textMutedDark,
      outline: AppColors.ink300,
      outlineVariant: AppColors.ink200,
      surfaceContainerHighest: AppColors.ink100,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      primaryColor: AppColors.primaryDeep,
      scaffoldBackgroundColor: AppColors.ink50,
      actionIconTheme: _actionIcons,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.white,
        foregroundColor: _textDark,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: _textDark,
        ),
        iconTheme: IconThemeData(color: _textDark),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          disabledBackgroundColor: AppColors.ink200,
          disabledForegroundColor: AppColors.ink500,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          disabledBackgroundColor: AppColors.ink200,
          disabledForegroundColor: AppColors.ink500,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primaryDeep,
          disabledForegroundColor: AppColors.ink400,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primaryDeep,
          side: const BorderSide(color: AppColors.primaryDeep),
          disabledForegroundColor: AppColors.ink400,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.white
              : AppColors.ink400,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.primaryDeep
              : AppColors.ink200,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.primaryDeep
              : AppColors.ink300,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primaryDeep,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.white,
        selectedItemColor: AppColors.primaryDeep,
        unselectedItemColor: AppColors.ink500,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.ink800,
        contentTextStyle: TextStyle(color: Colors.white, fontSize: 14),
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: _textDark,
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: _textDark,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: _textDark,
        ),
        bodyLarge: TextStyle(fontSize: 18, color: _textDark, height: 1.4),
        bodyMedium: TextStyle(fontSize: 16, color: _textMutedDark, height: 1.4),
        labelLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: AppColors.primaryDeep,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.white,
        prefixIconColor: AppColors.ink500,
        suffixIconColor: AppColors.ink500,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.ink300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.ink300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primaryDeep, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.danger, width: 2),
        ),
        labelStyle: const TextStyle(fontSize: 16, color: _textMutedDark),
      ),
    );
  }

  /// Cấu hình Dark Theme
  static ThemeData get darkTheme {
    const scheme = ColorScheme(
      brightness: Brightness.dark,
      primary: AppColors.primary,
      onPrimary: AppColors.onPrimary,
      primaryContainer: AppColors.primaryDeep,
      onPrimaryContainer: AppColors.white,
      secondary: AppColors.secondary,
      onSecondary: AppColors.onSecondary,
      secondaryContainer: AppColors.secondaryDeep,
      onSecondaryContainer: AppColors.white,
      tertiary: AppColors.success,
      onTertiary: AppColors.onSuccess,
      error: AppColors.dangerOnDark,
      onError: AppColors.ink900,
      errorContainer: AppColors.dangerDeep,
      onErrorContainer: AppColors.white,
      surface: AppColors.ink800,
      onSurface: _textLight,
      onSurfaceVariant: _textMutedLight,
      outline: AppColors.ink600,
      outlineVariant: AppColors.ink700,
      surfaceContainerHighest: AppColors.ink700,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      primaryColor: AppColors.primary,
      scaffoldBackgroundColor: AppColors.ink900,
      actionIconTheme: _actionIcons,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.ink900,
        foregroundColor: _textLight,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.bold,
          color: _textLight,
        ),
        iconTheme: IconThemeData(color: _textLight),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          disabledBackgroundColor: AppColors.ink700,
          disabledForegroundColor: AppColors.ink400,
          padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 24),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: AppColors.onPrimary,
          disabledBackgroundColor: AppColors.ink700,
          disabledForegroundColor: AppColors.ink400,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: AppColors.primary,
          disabledForegroundColor: AppColors.ink500,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.primary,
          side: const BorderSide(color: AppColors.primary),
          disabledForegroundColor: AppColors.ink500,
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.ink900
              : AppColors.ink400,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.ink700,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? AppColors.primary
              : AppColors.ink600,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.ink900,
        selectedItemColor: AppColors.primary,
        unselectedItemColor: AppColors.ink400,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: AppColors.ink700,
        contentTextStyle: TextStyle(color: Colors.white, fontSize: 14),
      ),
      textTheme: const TextTheme(
        displayLarge: TextStyle(
          fontSize: 32,
          fontWeight: FontWeight.bold,
          color: _textLight,
        ),
        headlineMedium: TextStyle(
          fontSize: 24,
          fontWeight: FontWeight.bold,
          color: _textLight,
        ),
        titleLarge: TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.bold,
          color: _textLight,
        ),
        bodyLarge: TextStyle(fontSize: 18, color: _textLight, height: 1.4),
        bodyMedium: TextStyle(
          fontSize: 16,
          color: _textMutedLight,
          height: 1.4,
        ),
        labelLarge: TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.bold,
          color: AppColors.primary,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: AppColors.ink800,
        prefixIconColor: AppColors.ink400,
        suffixIconColor: AppColors.ink400,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.ink600),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.ink600),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.dangerOnDark),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.dangerOnDark, width: 2),
        ),
        labelStyle: const TextStyle(fontSize: 16, color: _textMutedLight),
      ),
    );
  }
}
