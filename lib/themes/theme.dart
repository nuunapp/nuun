import 'package:flutter/material.dart';

import '../constants/colors.dart';
import '../constants/fonts.dart';

/// Dark Theme
final ThemeData darkTheme = _buildTheme(isDark: true);

/// Warm Parchment Beige Light Theme (Nextayah-inspired)
final ThemeData lightTheme = _buildTheme(isDark: false);

/// Backwards-compatible default alias
final ThemeData theme = lightTheme;

ThemeData _buildTheme({required bool isDark}) {
  final bg = isDark ? AppColors.black1 : AppColors.beigeBg;
  final appBarBg = bg;
  final cardBg = isDark ? AppColors.black2 : AppColors.beigeSurface;
  final surfaceAlt = isDark ? AppColors.black4 : AppColors.beigeSurfaceAlt;
  final ink = isDark ? AppColors.white : AppColors.beigeInk;
  final mutedInk = isDark ? AppColors.grey : AppColors.beigeInkMuted;

  return ThemeData(
    brightness: isDark ? Brightness.dark : Brightness.light,
    colorScheme: isDark
        ? const ColorScheme.dark(
            surface: AppColors.black2,
            onSurface: AppColors.white,
            primary: AppColors.white,
            secondary: AppColors.grey,
          )
        : const ColorScheme.light(
            surface: AppColors.beigeSurface,
            onSurface: AppColors.beigeInk,
            primary: AppColors.beigeInk,
            secondary: AppColors.beigeInkMuted,
          ),
    appBarTheme: AppBarTheme(
      backgroundColor: appBarBg,
      foregroundColor: ink,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: TextStyle(
        color: ink,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
      iconTheme: IconThemeData(color: ink),
      elevation: 0,
    ),
    bottomNavigationBarTheme: BottomNavigationBarThemeData(
      backgroundColor: Colors.transparent,
      selectedItemColor: ink,
      unselectedItemColor: mutedInk,
      elevation: 0,
    ),
    tabBarTheme: TabBarThemeData(
      labelStyle: TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        color: ink,
      ),
    ),
    cardColor: cardBg,
    cardTheme: CardThemeData(color: cardBg),
    sliderTheme: SliderThemeData(
      trackHeight: 2,
      thumbColor: ink,
      activeTrackColor: ink,
      inactiveTrackColor: isDark ? AppColors.black6 : AppColors.beigeBorder,
      thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 16),
      overlayShape: const RoundSliderOverlayShape(overlayRadius: 0),
    ),
    toggleButtonsTheme: ToggleButtonsThemeData(
      textStyle: TextStyle(
        color: mutedInk,
        fontSize: 15,
        fontWeight: FontWeight.w500,
      ),
      color: appBarBg,
      selectedColor: surfaceAlt,
      disabledColor: appBarBg,
    ),
    drawerTheme: DrawerThemeData(
      backgroundColor: surfaceAlt,
      scrimColor: Colors.transparent,
      elevation: 0,
    ),
    primaryColor: bg,
    splashColor: Colors.transparent,
    highlightColor: Colors.transparent,
    scaffoldBackgroundColor: bg,
    fontFamily: Fonts.nunito,
    textTheme: TextTheme(
      displayLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w400, color: ink),
      displayMedium: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: ink),
      displaySmall: TextStyle(fontSize: 18, fontWeight: FontWeight.w600, color: ink),
      headlineLarge: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: ink),
      headlineMedium: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: ink),
      headlineSmall: TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: ink),
      titleLarge: TextStyle(fontSize: 15, fontWeight: FontWeight.w400, color: ink),
      titleMedium: TextStyle(fontSize: 13, fontWeight: FontWeight.w400, color: ink),
      titleSmall: TextStyle(fontSize: 13, fontWeight: FontWeight.w300, color: mutedInk),
      bodyLarge: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ink),
      bodyMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: ink),
      bodySmall: TextStyle(fontSize: 12, fontWeight: FontWeight.w400, color: mutedInk),
      labelSmall: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: ink),
      labelMedium: TextStyle(fontSize: 10, fontWeight: FontWeight.w500, color: mutedInk),
      labelLarge: TextStyle(fontSize: 10, fontWeight: FontWeight.w300, color: mutedInk),
    ),
  );
}
