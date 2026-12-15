import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/core/network/api_exception.dart';
import 'package:icephone_mobile/core/storage/app_preferences.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/auth_repository.dart';

class AuthViewModel extends ChangeNotifier {
  final IAuthRepository _authRepo;

  UserModel? _currentUser;
  List<UserModel> _availableUsers = [];
  bool _isLoading = false;
  bool _isInitializing = true;
  String? _errorMessage;
  int _authRevision = 0;
  bool _disposed = false;

  AuthViewModel({required IAuthRepository authRepository})
    : _authRepo = authRepository {
    // 监听全局 Token 彻底失效事件
    ApiClient.instance.onAuthExpired = _handleAuthExpired;
    unawaited(init());
  }

  @override
  void dispose() {
    _disposed = true;
    if (ApiClient.instance.onAuthExpired == _handleAuthExpired) {
      ApiClient.instance.onAuthExpired = null;
    }
    super.dispose();
  }

  void _handleAuthExpired() {
    ++_authRevision;
    _currentUser = null;
    _availableUsers = [];
    final preferences = AppPreferences.instanceOrNull;
    if (preferences != null) {
      unawaited(
        preferences.clearCurrentUser().then<void>(
          (_) {},
          onError: (Object _) {},
        ),
      );
    }
    _errorMessage = '登录凭证已失效，请重新登录';
    notifyListeners();
  }

  UserModel? get currentUser => _currentUser;
  List<UserModel> get availableUsers => _availableUsers;
  bool get isLoading => _isLoading;
  bool get isInitializing => _isInitializing;
  String? get errorMessage => _errorMessage;
  bool get isLoggedIn => _currentUser != null;
  bool get isTeacher => _currentUser?.role == UserRole.teacher;
  bool get isStudent => _currentUser?.role == UserRole.student;

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }

  Future<void> init() async {
    if (_currentUser == null) {
      _isInitializing = true;
      notifyListeners();
    }

    final revision = _authRevision;
    try {
      final remoteUser = await _authRepo.getCurrentUser();
      if (_disposed || revision != _authRevision) return;
      if (remoteUser != null) {
        _currentUser = remoteUser;
        if (AppPreferences.isInitialized) {
          await AppPreferences.instance.saveCurrentUser(remoteUser);
        }
      }
      final users = await _authRepo.getAvailableUsers();
      if (!_disposed && revision == _authRevision) _availableUsers = users;
    } catch (_) {
      // 容错处理
    } finally {
      _isInitializing = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// 账号登录 (手机号 + 密码)
  Future<bool> login({required String phone, required String password}) =>
      _signIn(
        () => _authRepo.login(phone: phone, password: password),
        phone: phone,
      );

  Future<bool> register({
    required String phone,
    required String password,
    required String name,
    required UserGender gender,
    String? email,
    required UserRole role,
    String? organization,
    String? subDepartment,
    String? number,
  }) => _signIn(
    () => _authRepo.register(
      phone: phone,
      password: password,
      name: name,
      gender: gender,
      email: email,
      role: role,
      organization: organization,
      subDepartment: subDepartment,
      number: number,
    ),
    phone: phone,
  );

  Future<void> switchUser(String userId) async {
    await _signIn(() => _authRepo.switchUser(userId));
  }

  Future<bool> _signIn(
    Future<UserModel> Function() authenticate, {
    String? phone,
  }) async {
    if (_isLoading) return false;
    final revision = ++_authRevision;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final user = await authenticate();
      if (_disposed || revision != _authRevision) return false;
      final prefs = AppPreferences.instanceOrNull;
      await prefs?.saveCurrentUser(user);
      if (phone != null) await prefs?.saveLastPhone(phone);
      final users = await _authRepo.getAvailableUsers();
      if (_disposed || revision != _authRevision) return false;
      _currentUser = user;
      _availableUsers = users;
      return true;
    } catch (e) {
      if (revision == _authRevision) {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      }
      return false;
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> logout() async {
    if (_isLoading) return;
    ++_authRevision;
    _isLoading = true;
    _errorMessage = null;
    final result = _authRepo.logout();
    _currentUser = null;
    _availableUsers = [];
    notifyListeners();
    try {
      await result;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  String? validateNewPassword(String password) {
    if (password.trim().isEmpty) return '请输入新密码';
    if (password.runes.length < 12 || utf8.encode(password).length > 72) {
      return '新密码至少 12 个字符，且不能超过 72 个 UTF-8 字节';
    }
    return null;
  }

  /// 返回成功提示；失败时保留会话，并通过 errorMessage 显示错误。
  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (!isLoggedIn || _isLoading) return null;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final cleared = await _authRepo.changePassword(
        currentPassword: currentPassword,
        newPassword: newPassword,
      );
      ++_authRevision;
      _currentUser = null;
      _availableUsers = [];
      return cleared ? '密码已重置，请使用新密码重新登录' : '密码已重置，旧会话已撤销；本地凭证清理失败，请重新登录';
    } catch (error) {
      if (isLoggedIn) {
        _errorMessage = error is ApiException && error.code >= 500
            ? '暂未确认密码是否已重置，请检查网络或尝试用新密码登录'
            : error.toString().replaceFirst('Exception: ', '');
      }
      return null;
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// 更改个人信息
  Future<bool> updateProfile({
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
    if (_currentUser == null || _isLoading) return false;
    final revision = _authRevision;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final updated = await _authRepo.updateProfile(
        userId: _currentUser!.id,
        name: name,
        bio: bio,
        clearBio: clearBio,
        email: email,
        clearEmail: clearEmail,
        gender: gender,
        organization: organization,
        subDepartment: subDepartment,
        phone: phone,
      );
      if (_disposed || revision != _authRevision) return false;
      _currentUser = updated;
      if (AppPreferences.isInitialized) {
        await AppPreferences.instance.saveCurrentUser(updated);
      }
      final users = await _authRepo.getAvailableUsers();
      if (_disposed || revision != _authRevision) return false;
      _availableUsers = users;
      return true;
    } catch (e) {
      if (revision == _authRevision) {
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      }
      return false;
    } finally {
      _isLoading = false;
      if (!_disposed) notifyListeners();
    }
  }
}
