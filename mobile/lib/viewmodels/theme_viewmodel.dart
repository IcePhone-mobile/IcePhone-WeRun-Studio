import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 全局主题模式状态：负责切换、通知刷新与本地持久化
class ThemeViewModel extends ChangeNotifier {
  ThemeViewModel({ThemeMode initialMode = ThemeMode.system})
    : _themeMode = initialMode;

  static const String _key = 'theme_mode';

  ThemeMode _themeMode;

  ThemeMode get themeMode => _themeMode;

  /// 在 runApp 之前读取本地保存的模式，避免首帧闪烁
  static Future<ThemeMode> loadSavedMode() async {
    final prefs = await SharedPreferences.getInstance();
    switch (prefs.getString(_key)) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  /// 按当前实际生效的亮度切到相反模式（system 模式下也能正确取反）
  Future<void> toggleDarkMode(Brightness currentBrightness) {
    return setThemeMode(
      currentBrightness == Brightness.dark ? ThemeMode.light : ThemeMode.dark,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    if (_themeMode == mode) return;
    _themeMode = mode;
    // 先刷新 UI，再落盘，避免切换时出现可感知的延迟
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    });
  }
}
