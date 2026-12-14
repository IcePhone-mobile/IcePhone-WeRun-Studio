import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/core/network/api_exception.dart';
import 'package:icephone_mobile/core/storage/app_preferences.dart';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/auth_repository.dart';

/// 基于真实 HTTP 后端服务的认证与用户资料仓储实现
class HttpAuthRepository implements IAuthRepository {
  final ApiClient _client;
  UserModel? _currentUser;

  HttpAuthRepository({ApiClient? apiClient})
      : _client = apiClient ?? ApiClient.instance;

  @override
  Future<UserModel?> getCurrentUser() async {
    if (_client.token == null && AppPreferences.isInitialized) {
      final token = AppPreferences.instance.getToken();
      if (token != null && token.isNotEmpty) {
        _client.setToken(token);
      }
    }
    if (_client.token == null) {
      return null;
    }
    try {
      final data = await _client.get('/api/user/me');
      if (data is Map<String, dynamic>) {
        _currentUser = UserModel.fromJson(data);
        if (AppPreferences.isInitialized) {
          await AppPreferences.instance.saveCurrentUser(_currentUser!);
        }
        return _currentUser;
      }
    } on ApiException catch (e) {
      // 仅当收到明确的 401 Unauthorized 响应时，判定 Token 失效注销
      if (e.code == 401) {
        _client.clearToken();
        if (AppPreferences.isInitialized) {
          await AppPreferences.instance.clearToken();
          await AppPreferences.instance.clearCurrentUser();
        }
        _currentUser = null;
        return null;
      }
    } catch (_) {
      // 网络波动或离线，不强制清空 Token
    }

    // 若远程刷新遇到网络波动，降级使用本地持久化的用户信息，保障无网络秒开
    if (_currentUser == null && AppPreferences.isInitialized) {
      _currentUser = AppPreferences.instance.getCurrentUser();
    }
    return _currentUser;
  }

  @override
  Future<UserModel> login({
    required String phone,
    required String password,
  }) async {
    final data = await _client.post('/api/auth/login', body: {
      'phone': phone.trim(),
      'password': password,
    });

    if (data is Map<String, dynamic>) {
      final token = (data['accessToken'] ?? data['token']) as String?;
      final refreshToken = data['refreshToken'] as String?;
      _client.setToken(token);
      if (token != null && token.isNotEmpty && AppPreferences.isInitialized) {
        if (refreshToken != null && refreshToken.isNotEmpty) {
          await AppPreferences.instance.saveTokens(
            accessToken: token,
            refreshToken: refreshToken,
          );
        } else {
          await AppPreferences.instance.saveToken(token);
        }
      }
      final userJson = data['user'] as Map<String, dynamic>;
      _currentUser = UserModel.fromJson(userJson);
      if (AppPreferences.isInitialized) {
        await AppPreferences.instance.saveCurrentUser(_currentUser!);
      }
      return _currentUser!;
    }
    throw Exception('登录响应数据异常');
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
      'subDepartment': role == UserRole.student ? (subDepartment ?? '前端') : '教师',
      'studentOrTeacherId': (number != null && number.trim().isNotEmpty) ? number.trim() : null,
      'email': (email != null && email.trim().isNotEmpty) ? email.trim() : null,
    };

    final data = await _client.post('/api/auth/register', body: body);
    if (data is Map<String, dynamic>) {
      final token = (data['accessToken'] ?? data['token']) as String?;
      final refreshToken = data['refreshToken'] as String?;
      _client.setToken(token);
      if (token != null && token.isNotEmpty && AppPreferences.isInitialized) {
        if (refreshToken != null && refreshToken.isNotEmpty) {
          await AppPreferences.instance.saveTokens(
            accessToken: token,
            refreshToken: refreshToken,
          );
        } else {
          await AppPreferences.instance.saveToken(token);
        }
      }
      final userJson = data['user'] as Map<String, dynamic>;
      _currentUser = UserModel.fromJson(userJson);
      if (AppPreferences.isInitialized) {
        await AppPreferences.instance.saveCurrentUser(_currentUser!);
      }
      return _currentUser!;
    }
    throw Exception('注册响应数据异常');
  }

  @override
  Future<void> logout() async {
    _client.clearToken();
    if (AppPreferences.isInitialized) {
      await AppPreferences.instance.clearTokens();
      await AppPreferences.instance.clearCurrentUser();
    }
    _currentUser = null;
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
      _currentUser = UserModel.fromJson(data);
      if (AppPreferences.isInitialized) {
        await AppPreferences.instance.saveCurrentUser(_currentUser!);
      }
      return _currentUser!;
    }
    throw Exception('个人资料更新失败');
  }

  @override
  Future<List<UserModel>> getAvailableUsers() async {
    try {
      final data = await _client.get('/api/user/contacts');
      if (data is List) {
        return data.map((item) => UserModel.fromJson(item as Map<String, dynamic>)).toList();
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
