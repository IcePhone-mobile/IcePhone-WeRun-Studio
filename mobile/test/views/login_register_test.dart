import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/storage/app_preferences.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/views/auth/login_view.dart';
import 'package:icephone_mobile/views/auth/register_view.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppPreferences.init();
    await AppPreferences.instance.clearCurrentUser();
  });

  group('LoginView and Register Tests', () {
    testWidgets('Login and Register views render and validate student categorization',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final authRepo = MockAuthRepository();
      final authVm = AuthViewModel(authRepository: authRepo);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: authVm,
          child: const MaterialApp(
            home: LoginView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 验证登录页元素
      expect(find.text('账号登录'), findsOneWidget);
      expect(find.text('新成员注册'), findsOneWidget);
      expect(find.text('手机号'), findsOneWidget);
      expect(find.text('登 录'), findsOneWidget);

      // 切换至新成员注册 Tab
      await tester.tap(find.text('新成员注册'));
      await tester.pumpAndSettle();

      // 验证注册页必填项与分类选项
      expect(find.text('手机号'), findsOneWidget);
      expect(find.text('密码'), findsOneWidget);
      expect(find.text('姓名'), findsOneWidget);
      expect(find.text('性别'), findsOneWidget);
      expect(find.text('身份'), findsOneWidget);
      expect(find.text('邮箱'), findsOneWidget);

      expect(find.text('所属部门'), findsOneWidget);
      expect(find.text('WeRun'), findsOneWidget);
      expect(find.text('IcePhone'), findsOneWidget);
      expect(find.text('二级部门'), findsNothing);
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isFalse);
      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isTrue);

      // 切换到教师身份，所属部门应该隐藏
      final teacherBtn = find.text('管理员/教师');
      await tester.ensureVisible(teacherBtn);
      await tester.tap(teacherBtn);
      await tester.pumpAndSettle();

      expect(find.text('所属部门'), findsNothing);
      expect(find.text('学号'), findsNothing);
      expect(find.byType(SwitchListTile), findsNothing);
      expect(find.text('管理员/教师注册需要邀请，提交时输入邀请码。'), findsOneWidget);

      // 切回学生时恢复为普通学生
      final studentBtn = find.text('学生');
      await tester.ensureVisible(studentBtn);
      await tester.tap(studentBtn);
      await tester.pumpAndSettle();

      expect(find.text('所属部门'), findsOneWidget);
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isFalse);
    });

    testWidgets('Register form validation and successful registration flow',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final authRepo = MockAuthRepository();
      final authVm = AuthViewModel(authRepository: authRepo);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: authVm,
          child: const MaterialApp(
            home: LoginView(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 切到注册
      await tester.tap(find.text('新成员注册'));
      await tester.pumpAndSettle();

      // 点击直接注册，触发必填项校验
      final submitBtn = find.text('立即注册并登录');
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('请输入手机号'), findsOneWidget);
      expect(find.text('请输入密码'), findsOneWidget);
      expect(find.text('请输入姓名'), findsOneWidget);

      // 填入非法手机号和短密码
      final textFields = find.byType(TextFormField);
      // 0: 手机号, 1: 密码, 2: 姓名, 3: 邮箱, 4: 学号
      await tester.enterText(textFields.at(0), '12345');
      await tester.enterText(textFields.at(1), '123');
      await tester.enterText(textFields.at(2), '测试同学');
      await tester.enterText(textFields.at(3), 'invalid_email');
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.text('请输入正确的11位手机号'), findsOneWidget);
      expect(find.text('密码长度不能少于6位'), findsOneWidget);
      expect(find.text('请输入有效的邮箱地址'), findsOneWidget);

      // 填入完全合规的注册数据 (选择女性、IcePhone、modern TLD 邮箱)
      final phone = '1388888${DateTime.now().millisecondsSinceEpoch.toString().substring(9)}';
      await tester.enterText(textFields.at(0), phone);
      await tester.enterText(textFields.at(1), 'password999');
      await tester.enterText(textFields.at(2), '赵小雨');
      await tester.enterText(textFields.at(3), 'xiaoyu@werun.studio');

      // 选择女头像
      await tester.tap(find.text('女'));
      await tester.pumpAndSettle();

      // 选择 IcePhone
      await tester.tap(find.text('IcePhone'));
      await tester.pumpAndSettle();

      // 提交注册
      await tester.tap(submitBtn);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 验证注册成功并登录
      expect(authVm.isLoggedIn, isTrue);
      expect(authVm.currentUser?.name, equals('赵小雨'));
      expect(authVm.currentUser?.gender, equals(UserGender.female));
      expect(authVm.currentUser?.organization, equals('IcePhone'));
      expect(authVm.currentUser?.isDepartmentLead, isFalse);
      expect(authVm.currentUser?.department, equals('IcePhone'));
      expect(find.text('邀请注册'), findsNothing);
      expect(authVm.currentUser?.avatarChar, equals('雨'));
    });
  });

  for (final role in UserRole.values) {
    testWidgets('${role.name} invitation uses a separate confirmation step', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final authVm = AuthViewModel(authRepository: MockAuthRepository());
      addTearDown(authVm.dispose);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: authVm,
        child: const MaterialApp(home: RegisterView()),
      ));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '13899990000');
      await tester.enterText(fields.at(1), 'test-password');
      await tester.enterText(fields.at(2), '测试成员');

      final roleControl = role.isStudent
          ? find.byType(SwitchListTile)
          : find.text('管理员/教师');
      await tester.ensureVisible(roleControl);
      await tester.tap(roleControl);
      await tester.pumpAndSettle();
      final register = find.text('立即注册并登录');
      await tester.ensureVisible(register);
      await tester.tap(register);
      await tester.pumpAndSettle();
      expect(find.text('邀请注册'), findsOneWidget);
      expect(find.text(role.isStudent
          ? '请输入适用于 WeRun 的部门负责人邀请码。'
          : '请输入管理员/教师邀请码。'), findsOneWidget);
      final confirm = find.text('确认注册');
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(find.text('请输入邀请码'), findsOneWidget);
      expect(authVm.isLoggedIn, isFalse);

      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();
      expect(find.text('邀请注册'), findsNothing);
      expect(authVm.errorMessage, isNull);
      expect(authVm.isLoggedIn, isFalse);

      await tester.tap(register);
      await tester.pumpAndSettle();
      await tester.enterText(find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextFormField),
      ), 'test-invalid');
      await tester.tap(confirm);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(authVm.errorMessage, '邀请注册需连接服务器验证');
      expect(authVm.isLoggedIn, isFalse);
      expect(tester.takeException(), isNull);
    });
  }
}
