import 'dart:convert';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 本地偏好设置与持久化管理器
class AppPreferences {
  static const String _keyToken = 'auth_token';
  static const String _keyAccessToken = 'auth_access_token';
  static const String _keyRefreshToken = 'auth_refresh_token';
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
      throw StateError('AppPreferences 尚未初始化，请在 main() 中调用 AppPreferences.init()');
    }
    return _instance!;
  }

  /// 安全获取单例实例（若未初始化返回 null）
  static AppPreferences? get instanceOrNull => _instance;

  /// 获取已存储的 JWT 短效访问令牌 (Access Token)
  String? getAccessToken() {
    return _prefs.getString(_keyAccessToken) ?? _prefs.getString(_keyToken);
  }

  /// 获取已存储的 JWT 长效刷新令牌 (Refresh Token)
  String? getRefreshToken() {
    return _prefs.getString(_keyRefreshToken);
  }

  /// 持久化存储双 Token (短效 Access Token + 长效 Refresh Token)
  Future<bool> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    final r1 = await _prefs.setString(_keyAccessToken, accessToken.trim());
    final r2 = await _prefs.setString(_keyRefreshToken, refreshToken.trim());
    await _prefs.setString(_keyToken, accessToken.trim());
    return r1 && r2;
  }

  /// 单独更新持久化 Access Token
  Future<bool> saveAccessToken(String token) async {
    await _prefs.setString(_keyToken, token.trim());
    return await _prefs.setString(_keyAccessToken, token.trim());
  }

  /// 单独更新持久化 Refresh Token
  Future<bool> saveRefreshToken(String token) async {
    return await _prefs.setString(_keyRefreshToken, token.trim());
  }

  /// 兼容旧方法：获取 Token
  String? getToken() => getAccessToken();

  /// 兼容旧方法：持久化存储单 Token
  Future<bool> saveToken(String token) async {
    return await saveAccessToken(token);
  }

  /// 清除所有 Token (Access Token, Refresh Token, Legacy Token)
  Future<bool> clearTokens() async {
    final r1 = await _prefs.remove(_keyAccessToken);
    final r2 = await _prefs.remove(_keyRefreshToken);
    final r3 = await _prefs.remove(_keyToken);
    return r1 && r2 && r3;
  }

  /// 兼容旧方法：清除已持久化的 Token
  Future<bool> clearToken() async {
    return await clearTokens();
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

