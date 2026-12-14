import 'package:flutter/material.dart';

enum UserRole {
  student,
  teacher,
}

extension UserRoleX on UserRole {
  String get label {
    switch (this) {
      case UserRole.student:
        return '学生';
      case UserRole.teacher:
        return '教师/管理员';
    }
  }

  bool get isTeacher => this == UserRole.teacher;
  bool get isStudent => this == UserRole.student;
}

enum UserGender {
  male,
  female,
}

extension UserGenderX on UserGender {
  String get label {
    switch (this) {
      case UserGender.male:
        return '男';
      case UserGender.female:
        return '女';
    }
  }

  bool get isMale => this == UserGender.male;
  bool get isFemale => this == UserGender.female;
}

/// 组织与部门常量规范
/// 学生总体分为 WeRun / IcePhone 两个部门
/// WeRun 细分为 前端 / 后端
/// IcePhone 细分为 移动端 / 小程序端
/// 教师直接归属于 教师
class DepartmentConstants {
  DepartmentConstants._();

  static const String weRun = 'WeRun';
  static const String icePhone = 'IcePhone';
  static const String teacherDept = '教师';

  static const List<String> studentOrganizations = [weRun, icePhone];

  static const List<String> weRunSubDepartments = ['前端', '后端'];
  static const List<String> icePhoneSubDepartments = ['移动端', '小程序端'];

  static List<String> getSubDepartments(String organization) {
    if (organization == weRun) {
      return weRunSubDepartments;
    } else if (organization == icePhone) {
      return icePhoneSubDepartments;
    }
    return [];
  }

  static String formatDepartment({
    required UserRole role,
    String? organization,
    String? subDepartment,
  }) {
    if (role == UserRole.teacher) {
      return teacherDept;
    }
    final org = organization ?? weRun;
    final sub = subDepartment ?? (org == weRun ? '前端' : '移动端');
    return '$org · $sub';
  }
}

class UserModel {
  final String id;
  final String phone; // 账号手机号
  final String name; // 姓名
  final UserGender gender; // 性别
  final UserRole role; // 角色
  final String? email; // 选填邮箱
  final String? organization; // 学生所属一级组织 (WeRun / IcePhone)
  final String? subDepartment; // 学生所属二级部门 (前端/后端/移动端/小程序端)
  final String department; // 统一展示部门 (e.g. WeRun · 前端 或 教师)
  final String? number; // 学号 / 教工号 (可空)
  final String? bio; // 个人简介
  final String? password; // 账号密码

  const UserModel({
    required this.id,
    required this.phone,
    required this.name,
    required this.gender,
    required this.role,
    this.email,
    this.organization,
    this.subDepartment,
    required this.department,
    this.number,
    this.bio,
    this.password,
  });

  /// 获取用于头像展示的末尾字符
  String get avatarChar {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.characters.last;
  }

  UserModel copyWith({
    String? id,
    String? phone,
    String? name,
    UserGender? gender,
    UserRole? role,
    String? email,
    bool clearEmail = false,
    String? organization,
    String? subDepartment,
    String? department,
    String? number,
    String? bio,
    bool clearBio = false,
    String? password,
  }) {
    return UserModel(
      id: id ?? this.id,
      phone: phone ?? this.phone,
      name: name ?? this.name,
      gender: gender ?? this.gender,
      role: role ?? this.role,
      email: clearEmail ? null : (email ?? this.email),
      organization: organization ?? this.organization,
      subDepartment: subDepartment ?? this.subDepartment,
      department: department ?? this.department,
      number: number ?? this.number,
      bio: clearBio ? null : (bio ?? this.bio),
      password: password ?? this.password,
    );
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final rawGender = json['gender'];
    final UserGender gender = (rawGender == 2 || rawGender == 'female')
        ? UserGender.female
        : UserGender.male;

    final rawRole = json['role']?.toString().toUpperCase();
    final UserRole role = (rawRole == 'TEACHER')
        ? UserRole.teacher
        : UserRole.student;

    final String? org = json['organization'] as String?;
    final String? subDept = json['subDepartment'] as String?;
    final String formattedDept = DepartmentConstants.formatDepartment(
      role: role,
      organization: org,
      subDepartment: subDept,
    );

    return UserModel(
      id: json['id'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      name: json['name'] as String? ?? '',
      gender: gender,
      role: role,
      email: json['email'] as String?,
      organization: org,
      subDepartment: subDept,
      department: formattedDept,
      number: (json['studentOrTeacherId'] ?? json['number']) as String?,
      bio: json['bio'] as String?,
      password: json['password'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'phone': phone,
      'name': name,
      'gender': gender == UserGender.male ? 1 : 2,
      'role': role == UserRole.teacher ? 'TEACHER' : 'STUDENT',
      'email': email,
      'organization': organization,
      'subDepartment': subDepartment,
      'studentOrTeacherId': number,
      'bio': bio,
    };
  }
}
