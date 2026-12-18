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
        organization: 'WeRun',
        number: '20230101',
      );
      expect(student1.avatarChar, equals('泽'));

      const teacher1 = UserModel(
        id: '2',
        phone: '13900000001',
        name: '周明辉',
        gender: UserGender.male,
        role: UserRole.teacher,
        number: 'T10086',
      );
      expect(teacher1.avatarChar, equals('辉'));
    });

    test('legacy profile is normalized without granting membership privileges', () {
      expect(DepartmentConstants.studentOrganizations, ['IcePhone', 'WeRun']);
      final student = UserModel.fromJson({
        'role': 'STUDENT',
        'department': 'IcePhone · 移动端',
        'subDepartment': '移动端',
      });
      expect(student.organization, 'IcePhone');
      expect(student.department, 'IcePhone');
      expect(student.isDepartmentLead, isFalse);
      expect(student.canChangeDepartment, isTrue);
      expect(student.toJson().containsKey('subDepartment'), isFalse);
    });

    test('lead membership survives cached profile round-trip without changing role', () {
      final lead = UserModel.fromJson({
        'role': 'STUDENT',
        'organization': 'WeRun',
        'departmentLead': true,
      });
      final cached = UserModel.fromJson(lead.copyWith(name: '负责人').toJson());
      expect(cached.role, UserRole.student);
      expect(cached.isDepartmentLead, isTrue);
      expect(cached.canChangeDepartment, isFalse);
      expect(cached.department, 'WeRun');
      expect(cached.role.memberLabel(departmentLead: cached.isDepartmentLead), '部门负责人');

      final staff = UserModel.fromJson({'role': 'TEACHER', 'departmentLead': true});
      expect(staff.department, '管理员/教师');
      expect(staff.isDepartmentLead, isFalse);
      expect(staff.canChangeDepartment, isFalse);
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
