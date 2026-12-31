import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/user_model.dart';

/// 全局视觉主题配置
/// 严格遵循设计禁令：无刺眼撞色、无硬编码色值、提供典雅沉稳的学术组织质感
class AppTheme {
  AppTheme._();

  // 主色调：深靛蓝（学术沉稳）与 墨石灰
  static const Color _primary = Color(0xFF1E3A8A); // Deep Indigo
  static const Color _primaryContainer = Color(0xFFDBEAFE);
  static const Color _secondary = Color(0xFF334155); // Slate
  static const Color _secondaryContainer = Color(0xFFE2E8F0);
  
  // 背景与表面
  static const Color _surface = Color(0xFFF8FAFC); // Slate-50 (柔和微灰白)
  static const Color _surfaceContainer = Color(0xFFFFFFFF); // Card pure white
  static const Color _surfaceContainerHigh = Color(0xFFF1F5F9); // Light pill container
  
  // 边框与辅助色
  static const Color _outline = Color(0xFFCBD5E1); // Slate-300
  static const Color _outlineVariant = Color(0xFFE2E8F0); // Slate-200
  static const Color _error = Color(0xFFDC2626);

  // 性别专属头像背景与文字配色 (柔和淡雅、无刺眼撞色、高对比可读性)
  // 男：浅蓝色背景
  static const Color maleAvatarBg = Color(0xFFE0F2FE); // 柔和浅天蓝
  static const Color maleAvatarText = Color(0xFF0369A1); // 沉稳天蓝
  // 女：浅红色背景
  static const Color femaleAvatarBg = Color(0xFFFFE4E6); // 柔和浅粉红
  static const Color femaleAvatarText = Color(0xFFBE123C); // 沉稳玫瑰红
  // 深色模式 - 性别头像配色
  static const Color darkMaleAvatarBg = Color(0xFF0F3460);//暗靛蓝
  static const Color darkMaleAvatarText = Color(0xFFBAE6FD);//浅天蓝
  static const Color darkFemaleAvatarBg = Color(0xFF6B1026);//暗玫瑰红
  static const Color darkFemaleAvatarText = Color(0xFFFFC7D2);//浅粉

  // 语义化警示色调（琥珀暖棕，适配浅色/深色模式）
  static const Color warningBgLight = Color(0xFFFFF2E5);
  static const Color warningTextLight = Color(0xFF925221);
  static const Color warningBgDark = Color(0xFF452A11);
  static const Color warningTextDark = Color(0xFFFDBA74);

  static Color getWarningBgColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? warningBgDark
          : warningBgLight;

  static Color getWarningTextColor(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? warningTextDark
          : warningTextLight;

  static Color getAvatarBgColor(BuildContext context, UserGender? gender) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    if (gender == UserGender.female) {
      return isDark ? darkFemaleAvatarBg : femaleAvatarBg;
    }
    return isDark ? darkMaleAvatarBg : maleAvatarBg;
  }

  static Color getAvatarTextColor(BuildContext context, UserGender? gender) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    if (gender == UserGender.female) {
      return isDark ? darkFemaleAvatarText : femaleAvatarText;
    }
    return isDark ? darkMaleAvatarText : maleAvatarText;
  }

  static ThemeData get lightTheme {
    final colorScheme = ColorScheme(
      brightness: Brightness.light,
      primary: _primary,
      onPrimary: Colors.white,
      primaryContainer: _primaryContainer,
      onPrimaryContainer: const Color(0xFF1E3A8A),
      secondary: _secondary,
      onSecondary: Colors.white,
      secondaryContainer: _secondaryContainer,
      onSecondaryContainer: const Color(0xFF0F172A),
      surface: _surface,
      onSurface: const Color(0xFF0F172A),
      surfaceContainer: _surfaceContainer,
      surfaceContainerHigh: _surfaceContainerHigh,
      error: _error,
      onError: Colors.white,
      outline: _outline,
      outlineVariant: _outlineVariant,
      tertiary: const Color(0xFF0D9488),
      onTertiary: Colors.white,
      tertiaryContainer: const Color(0xFFCCFBF1),
      onTertiaryContainer: const Color(0xFF115E59),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: ZoomPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surfaceContainer,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainer,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: const Color(0xFFE2E8F0).withValues(alpha: 0.8), width: 0.6),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFFE2E8F0),
        thickness: 0.5,
        space: 1,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: Colors.white.withValues(alpha: 0.96),
        selectedItemColor: colorScheme.primary,
        unselectedItemColor: const Color(0xFF94A3B8),
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: -0.2),
        unselectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.normal),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant, width: 0.8),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant, width: 0.8),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.4),
        ),
        hintStyle: const TextStyle(color: Color(0xFF94A3B8), fontSize: 14),
      ),
    );
  }
  static ThemeData get darkTheme {
    final colorScheme = ColorScheme(
      brightness: Brightness.dark,
      primary: const Color(0xFF60A5FA),
      onPrimary: const Color(0xFF081A36),
      primaryContainer: const Color(0xFF1E3A8A),
      onPrimaryContainer: const Color(0xFFDBEAFE),
      secondary: const Color(0xFF94A3B8),
      onSecondary: const Color(0xFF0F172A),
      secondaryContainer: const Color(0xFF334155),
      onSecondaryContainer: const Color(0xFFE2E8F0),
      surface: const Color(0xFF0F172A),
      onSurface: const Color(0xFFF1F5F9),
      surfaceContainer: const Color(0xFF1E293B),
      surfaceContainerHigh: const Color(0xFF334155),
      error: const Color(0xFFF87171),
      onError: const Color(0xFF450A0A),
      outline: const Color(0xFF475569),
      outlineVariant: const Color(0xFF334155),
      tertiary: const Color(0xFF2DD4BF),
      onTertiary: const Color(0xFF022C27),
      tertiaryContainer: const Color(0xFF0F766E),
      onTertiaryContainer: const Color(0xFFCCFBF1),
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colorScheme.surface,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: CupertinoPageTransitionsBuilder(),
          TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
          TargetPlatform.windows: ZoomPageTransitionsBuilder(),
          TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
        },
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: colorScheme.surfaceContainer,
        foregroundColor: colorScheme.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: colorScheme.onSurface,
          fontSize: 18,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      cardTheme: CardThemeData(
        color: colorScheme.surfaceContainer,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: const Color(0xFF475569).withValues(alpha: 0.8), width: 0.6),
        ),
        margin: EdgeInsets.zero,
      ),
      dividerTheme: const DividerThemeData(
        color: Color(0xFF334155),
        thickness: 0.5,
        space: 1,
      ),
      bottomNavigationBarTheme: BottomNavigationBarThemeData(
        backgroundColor: const Color(0xFF1E293B).withValues(alpha: 0.96),
        selectedItemColor: colorScheme.primary,
        unselectedItemColor: const Color(0xFF64748B),
        type: BottomNavigationBarType.fixed,
        elevation: 0,
        selectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: -0.2),
        unselectedLabelStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.normal),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colorScheme.primary,
        foregroundColor: const Color(0xFF081A36),
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: colorScheme.primary,
          foregroundColor: const Color(0xFF081A36),
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colorScheme.surfaceContainerHigh,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant, width: 0.8),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.outlineVariant, width: 0.8),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: colorScheme.primary, width: 1.4),
        ),
        hintStyle: const TextStyle(color: Color(0xFF64748B), fontSize: 14),
      ),
    );
  }
}
