import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/core/network/api_exception.dart';
import 'package:icephone_mobile/core/storage/app_preferences.dart';
import 'package:icephone_mobile/core/storage/session_token_store.dart';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/auth_repository.dart';

/// 基于真实 HTTP 后端服务的认证与用户资料仓储实现
class HttpAuthRepository implements IAuthRepository {
  final ApiClient _client;

  HttpAuthRepository({ApiClient? apiClient})
    : _client = apiClient ?? ApiClient.instance;

  @override
  Future<UserModel?> getCurrentUser() async {
    if (_client.token == null) return null;
    final generation = _client.sessionGeneration;
    try {
      final data = await _client.get('/api/user/me');
      return data is Map<String, dynamic> ? UserModel.fromJson(data) : null;
    } on ApiException catch (error) {
      if (generation != _client.sessionGeneration || error.code < 500) {
        return null;
      }
      return AppPreferences.instanceOrNull?.getCurrentUser();
    }
  }

  Future<UserModel> _acceptSession(Object? data, int generation) async {
    if (data is! Map<String, dynamic> ||
        data['user'] is! Map<String, dynamic>) {
      throw const ApiException(502, '认证响应数据异常');
    }
    final tokens = SessionTokens.fromResponse(data);
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    if (generation != _client.sessionGeneration) {
      throw const ApiException(409, '登录会话已切换');
    }
    await AppPreferences.instanceOrNull?.clearCurrentUser();
    await _client.startSession(tokens, generation);
    return user;
  }

  @override
  Future<UserModel> login({
    required String phone,
    required String password,
  }) async {
    final generation = _client.sessionGeneration;
    final data = await _client.post(
      '/api/auth/login',
      body: {'phone': phone.trim(), 'password': password},
    );
    return _acceptSession(data, generation);
  }

  @override
  Future<UserModel> register({
    required String phone,
    required String password,
    required String name,
    required UserGender gender,
    String? email,
    required UserRole role,
    String? organization,
    String? subDepartment,
    String? number,
  }) async {
    final body = {
      'phone': phone.trim(),
      'password': password,
      'name': name.trim(),
      'gender': gender == UserGender.male ? 1 : 2,
      'role': role == UserRole.teacher ? 'TEACHER' : 'STUDENT',
      'organization': role == UserRole.student ? organization : null,
      'subDepartment': role == UserRole.student
          ? (subDepartment ?? '前端')
          : '教师',
      'studentOrTeacherId': (number != null && number.trim().isNotEmpty)
          ? number.trim()
          : null,
      'email': (email != null && email.trim().isNotEmpty) ? email.trim() : null,
    };

    final generation = _client.sessionGeneration;
    final data = await _client.post('/api/auth/register', body: body);
    return _acceptSession(data, generation);
  }

  @override
  Future<void> logout() async {
    await Future.wait([
      _client.logout(),
      if (AppPreferences.isInitialized)
        AppPreferences.instance.clearCurrentUser(),
    ]);
  }

  @override
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    await _client.put(
      '/api/user/password',
      body: {'currentPassword': currentPassword, 'newPassword': newPassword},
    );
    try {
      await Future.wait([
        _client.clearLocalSession(),
        if (AppPreferences.isInitialized)
          AppPreferences.instance.clearCurrentUser(),
      ]);
      return true;
    } catch (_) {
      // The server has already changed the password and revoked the session.
      return false;
    }
  }

  @override
  Future<UserModel> updateProfile({
    required String userId,
    String? name,
    String? bio,
    bool clearBio = false,
    String? email,
    bool clearEmail = false,
    UserGender? gender,
    String? organization,
    String? subDepartment,
    String? phone,
  }) async {
    final body = <String, dynamic>{};
    if (name != null) body['name'] = name.trim();
    if (phone != null) body['phone'] = phone.trim();
    if (gender != null) body['gender'] = gender == UserGender.male ? 1 : 2;
    if (organization != null) body['organization'] = organization;
    if (subDepartment != null) body['subDepartment'] = subDepartment;
    if (clearBio) {
      body['bio'] = '';
    } else if (bio != null) {
      body['bio'] = bio.trim();
    }
    if (clearEmail) {
      body['email'] = '';
    } else if (email != null) {
      body['email'] = email.trim();
    }

    final data = await _client.put('/api/user/profile', body: body);
    if (data is Map<String, dynamic>) {
      return UserModel.fromJson(data);
    }
    throw Exception('个人资料更新失败');
  }

  @override
  Future<List<UserModel>> getAvailableUsers() async {
    try {
      final data = await _client.get('/api/user/contacts');
      if (data is List) {
        return data
            .map((item) => UserModel.fromJson(item as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      // 若尚未登录或网络异常，回退使用预置演示成员
    }
    return MockData.users;
  }

  @override
  Future<UserModel> switchUser(String userId) async {
    // 寻找对应用户的手机号，使用真实接口登录
    final available = await getAvailableUsers();
    final target = available.firstWhere(
      (u) => u.id == userId,
      orElse: () => MockData.users.firstWhere((u) => u.id == userId),
    );

    // 默认初始密码统一为 123456
    return await login(phone: target.phone, password: '123456');
  }
}
