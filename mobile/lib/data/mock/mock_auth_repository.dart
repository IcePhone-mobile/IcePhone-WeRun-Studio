import 'package:icephone_mobile/core/storage/app_preferences.dart';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/auth_repository.dart';

class MockAuthRepository implements IAuthRepository {
  UserModel? _currentUser;
  final Map<String, String> _changedPasswords = {};

  MockAuthRepository({UserModel? initialUser}) : _currentUser = initialUser;

  @override
  Future<List<UserModel>> getAvailableUsers() async {
    await Future.delayed(const Duration(milliseconds: 50));
    return List.unmodifiable(MockData.users);
  }

  @override
  Future<UserModel?> getCurrentUser() async {
    if (_currentUser != null) {
      return _currentUser;
    }
    if (AppPreferences.isInitialized) {
      final cached = AppPreferences.instance.getCurrentUser();
      if (cached != null) {
        _currentUser = cached;
        return _currentUser;
      }
    }
    return null;
  }

  @override
  Future<UserModel> switchUser(String userId) async {
    final matched = MockData.users.firstWhere(
      (u) => u.id == userId,
      orElse: () => _currentUser ?? MockData.users.first,
    );
    _currentUser = matched;
    return matched;
  }

  @override
  Future<UserModel> login({
    required String phone,
    required String password,
  }) async {
    await Future.delayed(const Duration(milliseconds: 150));
    final trimmedPhone = phone.trim();
    final matched = MockData.users.cast<UserModel?>().firstWhere(
      (u) => u?.phone == trimmedPhone,
      orElse: () => null,
    );

    if (matched == null) {
      throw Exception('该手机号尚未注册，请先注册');
    }

    final changed = _changedPasswords[matched.id];
    final accepted = changed != null
        ? changed == password
        : matched.password == password || password == '123456';
    if (!accepted) {
      throw Exception('密码错误，请重新输入');
    }

    _currentUser = matched;
    if (AppPreferences.isInitialized) {
      await AppPreferences.instance.saveCurrentUser(matched);
    }
    return matched;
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
    bool departmentLead = false,
    String? inviteCode,
    String? number,
  }) async {
    await Future.delayed(const Duration(milliseconds: 200));
    final trimmedPhone = phone.trim();

    final exists = MockData.users.any((u) => u.phone == trimmedPhone);
    if (exists) {
      throw Exception('该手机号已注册，请直接登录');
    }

    if (role.isTeacher || departmentLead) {
      throw Exception('邀请注册需连接服务器验证');
    }
    if (!DepartmentConstants.studentOrganizations.contains(organization)) {
      throw Exception('请选择所属部门 (IcePhone 或 WeRun)');
    }

    final userNumber = (number != null && number.trim().isNotEmpty)
        ? number.trim()
        : null;

    final newUser = UserModel(
      id: 'u_${role.name}_${DateTime.now().millisecondsSinceEpoch}',
      phone: trimmedPhone,
      password: password,
      name: name.trim(),
      gender: gender,
      role: role,
      email: email?.trim().isNotEmpty == true ? email!.trim() : null,
      organization: organization,
      number: userNumber,
      bio: '新入驻成员',
    );

    MockData.users.add(newUser);
    _currentUser = newUser;
    if (AppPreferences.isInitialized) {
      await AppPreferences.instance.saveCurrentUser(newUser);
    }
    return newUser;
  }

  @override
  Future<void> logout() async {
    await Future.delayed(const Duration(milliseconds: 50));
    _currentUser = null;
    if (AppPreferences.isInitialized) {
      await AppPreferences.instance.clearCurrentUser();
    }
  }

  @override
  Future<bool> changePassword({required String currentPassword, required String newPassword}) async {
    final user = _currentUser;
    if (user == null) throw Exception('请先登录');
    final changed = _changedPasswords[user.id];
    final accepted = changed != null
        ? changed == currentPassword
        : user.password == currentPassword || currentPassword == '123456';
    if (!accepted) throw Exception('当前密码不正确');
    if (currentPassword == newPassword) throw Exception('新密码不能与当前密码相同');
    _changedPasswords[user.id] = newPassword;
    await logout();
    return true;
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
    String? phone,
  }) async {
    await Future.delayed(const Duration(milliseconds: 100));
    final index = MockData.users.indexWhere((u) => u.id == userId);
    if (index == -1) {
      throw Exception('用户不存在');
    }
    final current = MockData.users[index];
    if (organization != null && organization != current.organization &&
        (!current.canChangeDepartment ||
            !DepartmentConstants.studentOrganizations.contains(organization))) {
      throw Exception('无法修改所属部门');
    }
    final updatedUser = current.copyWith(
      name: name?.trim().isNotEmpty == true ? name!.trim() : current.name,
      bio: bio,
      clearBio: clearBio,
      email: email,
      clearEmail: clearEmail,
      gender: gender ?? current.gender,
      organization: organization,
      phone: phone?.trim().isNotEmpty == true ? phone!.trim() : current.phone,
    );
    MockData.users[index] = updatedUser;
    if (_currentUser?.id == userId) {
      _currentUser = updatedUser;
    }
    return updatedUser;
  }
}
