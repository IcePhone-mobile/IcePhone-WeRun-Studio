import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/theme/app_theme.dart';
import 'package:icephone_mobile/data/models/user_model.dart';

void main() {
  group('UserModel and Department Classification Tests', () {
    test('Avatar char extraction correctly uses last character of name', () {
      const student1 = UserModel(
        id: '1',
        phone: '13800000001',
        name: '李云泽',
        gender: UserGender.male,
        role: UserRole.student,
        department: 'WeRun · 前端',
        number: '20230101',
      );
      expect(student1.avatarChar, equals('泽'));

      const teacher1 = UserModel(
        id: '2',
        phone: '13900000001',
        name: '周明辉',
        gender: UserGender.male,
        role: UserRole.teacher,
        department: '教师',
        number: 'T10086',
      );
      expect(teacher1.avatarChar, equals('辉'));
    });

    test('DepartmentConstants student categorization rules', () {
      expect(DepartmentConstants.studentOrganizations, equals(['WeRun', 'IcePhone']));
      expect(DepartmentConstants.getSubDepartments('WeRun'), equals(['前端', '后端']));
      expect(DepartmentConstants.getSubDepartments('IcePhone'), equals(['移动端', '小程序端']));

      // 验证部门格式化
      final studentDept = DepartmentConstants.formatDepartment(
        role: UserRole.student,
        organization: 'WeRun',
        subDepartment: '前端',
      );
      expect(studentDept, equals('WeRun · 前端'));

      final teacherDept = DepartmentConstants.formatDepartment(
        role: UserRole.teacher,
      );
      expect(teacherDept, equals('教师'));
    });

    test('AppTheme avatar colors conform to gender specification', () {
      expect(AppTheme.getAvatarBgColor(UserGender.male), equals(AppTheme.maleAvatarBg));
      expect(AppTheme.getAvatarBgColor(UserGender.female), equals(AppTheme.femaleAvatarBg));
      expect(AppTheme.getAvatarTextColor(UserGender.male), equals(AppTheme.maleAvatarText));
      expect(AppTheme.getAvatarTextColor(UserGender.female), equals(AppTheme.femaleAvatarText));
    });
  });
}
