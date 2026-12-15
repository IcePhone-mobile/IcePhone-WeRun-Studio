import 'dart:convert';

import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 本地偏好设置与持久化管理器
class AppPreferences {
  static const String _keyLastPhone = 'last_login_phone';
  static const String _keyCurrentUser = 'current_user_json';

  static AppPreferences? _instance;
  final SharedPreferences _prefs;

  AppPreferences._(this._prefs);

  /// 检查是否已完成初始化
  static bool get isInitialized => _instance != null;

  /// 初始化单例
  static Future<AppPreferences> init() async {
    if (_instance != null) return _instance!;
    final prefs = await SharedPreferences.getInstance();
    _instance = AppPreferences._(prefs);
    return _instance!;
  }

  /// 获取单例实例 (须先在 main() 中确保初始化)
  static AppPreferences get instance {
    if (_instance == null) {
      throw StateError(
        'AppPreferences 尚未初始化，请在 main() 中调用 AppPreferences.init()',
      );
    }
    return _instance!;
  }

  /// 安全获取单例实例（若未初始化返回 null）
  static AppPreferences? get instanceOrNull => _instance;

  /// 会话协议升级后，旧版明文令牌不再可用，也不迁入安全存储。
  Future<void> discardLegacyTokens() async {
    for (final key in [
      'auth_token',
      'auth_access_token',
      'auth_refresh_token',
    ]) {
      if (_prefs.containsKey(key)) await _prefs.remove(key);
    }
  }

  /// 获取上次成功登录的手机号
  String? getLastPhone() {
    return _prefs.getString(_keyLastPhone);
  }

  /// 持久化存储上次登录成功的手机号
  Future<bool> saveLastPhone(String phone) async {
    return await _prefs.setString(_keyLastPhone, phone.trim());
  }

  /// 清除保存的手机号
  Future<bool> clearLastPhone() async {
    return await _prefs.remove(_keyLastPhone);
  }

  /// 获取本地持久化缓存的当前登录用户模型
  UserModel? getCurrentUser() {
    final rawJson = _prefs.getString(_keyCurrentUser);
    if (rawJson == null || rawJson.isEmpty) return null;
    try {
      final map = jsonDecode(rawJson) as Map<String, dynamic>;
      return UserModel.fromJson(map);
    } catch (_) {
      return null;
    }
  }

  /// 持久化缓存当前登录用户信息
  Future<bool> saveCurrentUser(UserModel user) async {
    final rawJson = jsonEncode(user.toJson());
    return await _prefs.setString(_keyCurrentUser, rawJson);
  }

  /// 清除本地缓存的用户信息
  Future<bool> clearCurrentUser() async {
    return await _prefs.remove(_keyCurrentUser);
  }
}
