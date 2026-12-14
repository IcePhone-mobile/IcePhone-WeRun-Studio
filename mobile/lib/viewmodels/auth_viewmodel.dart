import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/core/network/api_client.dart';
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

  AuthViewModel({required IAuthRepository authRepository})
      : _authRepo = authRepository {
    if (AppPreferences.isInitialized) {
      final cached = AppPreferences.instance.getCurrentUser();
      if (cached != null) {
        _currentUser = cached;
        _isInitializing = false;
      }
    }
    // 监听全局 Token 彻底失效事件
    ApiClient.instance.onAuthExpired = _handleAuthExpired;
    init();
  }

  void _handleAuthExpired() {
    _currentUser = null;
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

    try {
      final remoteUser = await _authRepo.getCurrentUser();
      if (remoteUser != null) {
        _currentUser = remoteUser;
        if (AppPreferences.isInitialized) {
          await AppPreferences.instance.saveCurrentUser(remoteUser);
        }
      }
      _availableUsers = await _authRepo.getAvailableUsers();
    } catch (_) {
      // 容错处理
    } finally {
      _isInitializing = false;
      notifyListeners();
    }
  }

  /// 账号登录 (手机号 + 密码)
  Future<bool> login({
    required String phone,
    required String password,
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await _authRepo.login(phone: phone, password: password);
      _availableUsers = await _authRepo.getAvailableUsers();
      // 持久化偏好设置：保存最近登录手机号与当前登录用户
      if (AppPreferences.isInitialized) {
        await AppPreferences.instance.saveLastPhone(phone.trim());
        if (_currentUser != null) {
          await AppPreferences.instance.saveCurrentUser(_currentUser!);
        }
      }
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// 账号注册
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
  }) async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _currentUser = await _authRepo.register(
        phone: phone,
        password: password,
        name: name,
        gender: gender,
        email: email,
        role: role,
        organization: organization,
        subDepartment: subDepartment,
        number: number,
      );
      _availableUsers = await _authRepo.getAvailableUsers();
      if (AppPreferences.isInitialized) {
        await AppPreferences.instance.saveLastPhone(phone.trim());
        if (_currentUser != null) {
          await AppPreferences.instance.saveCurrentUser(_currentUser!);
        }
      }
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }

  /// 切换用户
  Future<void> switchUser(String userId) async {
    _isLoading = true;
    notifyListeners();

    _currentUser = await _authRepo.switchUser(userId);
    if (AppPreferences.isInitialized && _currentUser != null) {
      await AppPreferences.instance.saveCurrentUser(_currentUser!);
    }

    _isLoading = false;
    notifyListeners();
  }

  /// 退出登录
  Future<void> logout() async {
    _isLoading = true;
    notifyListeners();

    await _authRepo.logout();
    if (AppPreferences.isInitialized) {
      await AppPreferences.instance.clearTokens();
      await AppPreferences.instance.clearCurrentUser();
    }
    _currentUser = null;

    _isLoading = false;
    notifyListeners();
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
    if (_currentUser == null) return false;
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
      _currentUser = updated;
      if (AppPreferences.isInitialized) {
        await AppPreferences.instance.saveCurrentUser(updated);
      }
      _availableUsers = await _authRepo.getAvailableUsers();
      _isLoading = false;
      notifyListeners();
      return true;
    } catch (e) {
      _errorMessage = e.toString().replaceFirst('Exception: ', '');
      _isLoading = false;
      notifyListeners();
      return false;
    }
  }
}
