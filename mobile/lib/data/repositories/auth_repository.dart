import 'package:icephone_mobile/data/models/user_model.dart';

abstract class IAuthRepository {
  Future<List<UserModel>> getAvailableUsers();
  Future<UserModel?> getCurrentUser();
  Future<UserModel> switchUser(String userId);

  /// 手机号密码登录
  Future<UserModel> login({required String phone, required String password});

  /// 用户注册
  /// 包含必填字段：手机号、密码、姓名、性别、身份 (学生/管理员或教师)
  /// 选填字段：邮箱、学号/工号
  /// 若为学生，则必选组织 (WeRun / IcePhone) 与对应二级部门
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
  });

  /// 退出登录
  Future<void> logout();

  /// 返回本地凭证是否清理成功；抛出异常表示未收到服务端改密成功确认。
  Future<bool> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  /// 更新个人资料 (姓名、简介、邮箱、部门、性别、电话)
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
  });
}
