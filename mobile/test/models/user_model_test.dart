import 'package:flutter/material.dart';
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

    testWidgets('AppTheme avatar colors conform to gender and brightness',
        (WidgetTester tester) async {
      Future<BuildContext> captureContext(ThemeData theme) async {
        late BuildContext captured;
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Builder(
              builder: (context) {
                captured = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        // MaterialApp 内部使用 AnimatedTheme，需等主题过渡结束再读取亮度
        await tester.pumpAndSettle();
        return captured;
      }

      final lightContext = await captureContext(AppTheme.lightTheme);
      expect(
        AppTheme.getAvatarBgColor(lightContext, UserGender.male),
        equals(AppTheme.maleAvatarBg),
      );
      expect(
        AppTheme.getAvatarBgColor(lightContext, UserGender.female),
        equals(AppTheme.femaleAvatarBg),
      );
      expect(
        AppTheme.getAvatarTextColor(lightContext, UserGender.male),
        equals(AppTheme.maleAvatarText),
      );
      expect(
        AppTheme.getAvatarTextColor(lightContext, UserGender.female),
        equals(AppTheme.femaleAvatarText),
      );

      final darkContext = await captureContext(AppTheme.darkTheme);
      expect(
        AppTheme.getAvatarBgColor(darkContext, UserGender.male),
        equals(AppTheme.darkMaleAvatarBg),
      );
      expect(
        AppTheme.getAvatarBgColor(darkContext, UserGender.female),
        equals(AppTheme.darkFemaleAvatarBg),
      );
      expect(
        AppTheme.getAvatarTextColor(darkContext, UserGender.male),
        equals(AppTheme.darkMaleAvatarText),
      );
      expect(
        AppTheme.getAvatarTextColor(darkContext, UserGender.female),
        equals(AppTheme.darkFemaleAvatarText),
      );
    });
  });
}
