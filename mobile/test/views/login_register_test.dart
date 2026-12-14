import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/storage/app_preferences.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/views/auth/login_view.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await AppPreferences.init();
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

      // 验证默认角色为学生时，显示特定分类：“学生组织分类”
      expect(find.text('学生组织分类'), findsOneWidget);
      expect(find.text('WeRun'), findsOneWidget);
      expect(find.text('IcePhone'), findsOneWidget);
      expect(find.text('前端'), findsOneWidget);
      expect(find.text('后端'), findsOneWidget);

      // 切换组织为 IcePhone，验证二级部门切换为“移动端”和“小程序端”
      await tester.tap(find.text('IcePhone'));
      await tester.pumpAndSettle();

      expect(find.text('移动端'), findsOneWidget);
      expect(find.text('小程序端'), findsOneWidget);
      expect(find.text('前端'), findsNothing);

      // 切换到教师身份，学生组织分类应该隐藏
      final teacherBtn = find.text('教师');
      await tester.ensureVisible(teacherBtn);
      await tester.tap(teacherBtn);
      await tester.pumpAndSettle();

      expect(find.text('学生组织分类'), findsNothing);

      // 再切回学生身份，分类重新展现
      final studentBtn = find.text('学生');
      await tester.ensureVisible(studentBtn);
      await tester.tap(studentBtn);
      await tester.pumpAndSettle();

      expect(find.text('学生组织分类'), findsOneWidget);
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

      // 填入完全合规的注册数据 (选择女性、IcePhone、小程序端、modern TLD 邮箱)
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

      // 选择 小程序端
      await tester.tap(find.text('小程序端'));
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
      expect(authVm.currentUser?.subDepartment, equals('小程序端'));
      expect(authVm.currentUser?.department, equals('IcePhone · 小程序端'));
      expect(authVm.currentUser?.avatarChar, equals('雨'));
    });
  });
}
