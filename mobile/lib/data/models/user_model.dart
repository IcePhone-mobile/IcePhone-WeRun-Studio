import 'package:flutter/material.dart';

enum UserRole { student, teacher }

extension UserRoleX on UserRole {
  String get label {
    switch (this) {
      case UserRole.student:
        return '学生';
      case UserRole.teacher:
        return DepartmentConstants.teacherDept;
    }
  }

  String memberLabel({bool departmentLead = false}) =>
      isStudent && departmentLead ? '部门负责人' : label;

  bool get isTeacher => this == UserRole.teacher;
  bool get isStudent => this == UserRole.student;
}

enum UserGender { male, female }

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

class DepartmentConstants {
  DepartmentConstants._();

  static const String weRun = 'WeRun';
  static const String icePhone = 'IcePhone';
  static const String teacherDept = '管理员/教师';
  static const String unknown = '未知部门';

  static const List<String> studentOrganizations = [icePhone, weRun];

  static String? parseStudentOrganization(String? value) {
    final name = value?.split('·').first.trim();
    return studentOrganizations.contains(name) ? name : null;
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
  final bool departmentLead;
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
    this.departmentLead = false,
    this.number,
    this.bio,
    this.password,
  });

  bool get isDepartmentLead => role.isStudent && departmentLead;
  bool get canChangeDepartment => role.isStudent && !isDepartmentLead;
  String get department => role.isTeacher
      ? DepartmentConstants.teacherDept
      : organization ?? DepartmentConstants.unknown;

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
    bool? departmentLead,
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
      departmentLead: departmentLead ?? this.departmentLead,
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

    // Older cached profiles may only have a compound department label.
    final org = role.isStudent
        ? DepartmentConstants.parseStudentOrganization(
                json['organization'] as String?,
              ) ??
              DepartmentConstants.parseStudentOrganization(
                json['department'] as String?,
              )
        : null;

    return UserModel(
      id: json['id'] as String? ?? '',
      phone: json['phone'] as String? ?? '',
      name: json['name'] as String? ?? '',
      gender: gender,
      role: role,
      email: json['email'] as String?,
      organization: org,
      departmentLead: role.isStudent && json['departmentLead'] == true,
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
      'departmentLead': isDepartmentLead,
      'studentOrTeacherId': number,
      'bio': bio,
    };
  }
}
