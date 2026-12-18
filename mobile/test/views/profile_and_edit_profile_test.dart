import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/storage/app_preferences.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/theme_viewmodel.dart';
import 'package:icephone_mobile/views/profile/edit_profile_view.dart';
import 'package:icephone_mobile/views/profile/profile_view.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('ProfileView WeChat Style & EditProfileView Tests', () {
    late MockAuthRepository authRepo;
    late AuthViewModel authVm;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await AppPreferences.init();
      authRepo = MockAuthRepository(initialUser: MockData.users.first);
      authVm = AuthViewModel(authRepository: authRepo);
      await authVm.init();
    });

    testWidgets('ProfileView renders in WeChat style without top AppBar and shows grouped items',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider(create: (_) => ThemeViewModel()),
          ],
          child: const MaterialApp(
            home: ProfileView(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 1. 验证不存在传统的居顶 AppBar
      expect(find.byType(AppBar), findsNothing);

      // 2. 验证顶部名片卡片呈现
      expect(find.text('李云泽'), findsWidgets);
      expect(find.text('WeRun'), findsWidgets);
      expect(find.textContaining('20230101'), findsOneWidget);

      // 3. 验证微信卡片式分组列表项（落地版精简）
      expect(find.text('更改个人信息'), findsOneWidget);
      expect(find.text('退出登录'), findsOneWidget);
      // 验证已彻底移除测试版项
      expect(find.text('切换账号'), findsNothing);
      expect(find.text('系统架构与组织规范'), findsNothing);

      // 4. 验证成员不在页面直接平铺
      expect(find.text('苏晓月'), findsNothing);
      expect(find.text('周明辉'), findsNothing);
    });

    testWidgets('用户重置密码：确认校验、原密码错误、成功退出并使用新密码登录', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      await tester.pumpWidget(MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: authVm),
          ChangeNotifierProvider(create: (_) => ThemeViewModel()),
        ],
        child: MaterialApp(home: Consumer<AuthViewModel>(
          builder: (_, vm, _) => vm.isLoggedIn
              ? const ProfileView()
              : const Scaffold(body: Text('登录页')),)),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.text('重置密码'));
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      final submit = find.text('确认重置');
      const replacement = 'Test-replacement-42';
      await tester.enterText(fields.at(0), 'Incorrect-password');
      await tester.enterText(fields.at(1), replacement);
      await tester.enterText(fields.at(2), 'Does-not-match');
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('两次输入的新密码不一致'), findsOneWidget);
      await tester.enterText(fields.at(2), replacement);
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(find.text('当前密码不正确'), findsOneWidget);
      expect(authVm.isLoggedIn, isTrue);
      final user = authVm.currentUser!;
      final original = user.password ?? '123456';
      await tester.enterText(fields.at(0), original);
      await tester.tap(submit);
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('登录页'), findsOneWidget);
      expect(find.text('密码已重置，请使用新密码重新登录'), findsOneWidget);
      expect(authVm.isLoggedIn, isFalse);
      final oldLogin = authVm.login(phone: user.phone, password: original);
      await tester.pump(const Duration(milliseconds: 200));
      expect(await oldLogin, isFalse);
      final newLogin = authVm.login(phone: user.phone, password: replacement);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 100));
      expect(await newLogin, isTrue);
      await tester.pumpAndSettle();
    });

    testWidgets('Tapping logout button shows confirmation dialog',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider(create: (_) => ThemeViewModel()),
          ],
          child: const MaterialApp(
            home: ProfileView(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 点击“退出登录”列表项
      await tester.tap(find.text('退出登录'));
      await tester.pumpAndSettle();

      // 验证弹出退出登录确认对话框
      expect(find.text('退出登录确认'), findsOneWidget);
      expect(find.text('确定要退出当前账号并返回登录页面吗？'), findsOneWidget);
    });

    testWidgets('EditProfileView pre-fills user info, validates errors, and saves modifications',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: authVm,
          child: const MaterialApp(
            home: EditProfileView(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 1. 验证标题与初始信息
      expect(find.text('更改个人信息'), findsOneWidget);
      expect(find.text('保存'), findsOneWidget);

      final textFields = find.byType(TextFormField);
      // 0: 姓名, 1: 个人简介, 2: 手机号, 3: 邮箱
      expect(textFields, findsNWidgets(4));

      // 2. 校验清空姓名时保存报错
      await tester.enterText(textFields.at(0), '');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('姓名不能为空'), findsOneWidget);

      // 3. 校验非法邮箱格式
      await tester.enterText(textFields.at(0), '李云泽_新');
      await tester.enterText(textFields.at(3), 'not_an_email');
      await tester.tap(find.text('保存'));
      await tester.pumpAndSettle();
      expect(find.text('请输入有效的邮箱地址'), findsOneWidget);

      // 4. 输入合法且全面的更新数据
      await tester.enterText(textFields.at(0), '李云峰');
      await tester.enterText(textFields.at(1), '专注于架构设计与跨端生态构建');
      await tester.enterText(textFields.at(2), '13812345678');
      await tester.enterText(textFields.at(3), 'yunfeng@werun.studio');

      // 切换部门为 IcePhone
      await tester.tap(find.text('IcePhone'));
      await tester.pumpAndSettle();

      // 点击保存
      await tester.tap(find.text('保存'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 5. 验证 AuthViewModel 中个人数据联动更新
      expect(authVm.currentUser?.name, equals('李云峰'));
      expect(authVm.currentUser?.bio, equals('专注于架构设计与跨端生态构建'));
      expect(authVm.currentUser?.phone, equals('13812345678'));
      expect(authVm.currentUser?.email, equals('yunfeng@werun.studio'));
      expect(authVm.currentUser?.organization, equals('IcePhone'));
      expect(authVm.currentUser?.department, equals('IcePhone'));
      expect(authVm.currentUser?.avatarChar, equals('峰'));
    });

    testWidgets('部门负责人的所属部门和角色不可编辑', (tester) async {
      final lead = MockData.users.first.copyWith(departmentLead: true);
      final leadVm = AuthViewModel(authRepository: MockAuthRepository(initialUser: lead));
      addTearDown(leadVm.dispose);
      await tester.pumpWidget(ChangeNotifierProvider.value(
        value: leadVm,
        child: const MaterialApp(home: EditProfileView()),
      ));
      await tester.pumpAndSettle();
      expect(find.text(lead.department), findsOneWidget);
      expect(find.text('部门负责人不可自行更换部门'), findsOneWidget);
      expect(find.byType(SegmentedButton<String>), findsNothing);
      expect(find.byType(SwitchListTile), findsNothing);
    });

    testWidgets('Navigation from ProfileView to EditProfileView updates ProfileView immediately',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider(create: (_) => ThemeViewModel()),
          ],
          child: const MaterialApp(
            home: ProfileView(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 点击“更改个人信息”项跳转
      await tester.tap(find.text('更改个人信息'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 验证已进入编辑页面
      expect(find.text('更改个人信息'), findsOneWidget);
      final textFields = find.byType(TextFormField);
      await tester.enterText(textFields.at(0), '李学长');
      await tester.enterText(textFields.at(1), '哈工大计算机科学与技术学院');

      // 点击保存
      await tester.tap(find.text('保存'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 验证自动返回 ProfileView 并已显示更新后的姓名和简介
      expect(find.text('李学长'), findsWidgets);
      expect(find.text('哈工大计算机科学与技术学院'), findsOneWidget);
    });

    testWidgets('Clearing bio and email in EditProfileView successfully persists null',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final initialUser = MockData.users.first.copyWith(
        bio: '原有个人简介',
        email: 'original@werun.studio',
      );
      final customRepo = MockAuthRepository(initialUser: initialUser);
      final customVm = AuthViewModel(authRepository: customRepo);

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: customVm,
          child: const MaterialApp(
            home: EditProfileView(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      expect(customVm.currentUser?.bio, equals('原有个人简介'));
      expect(customVm.currentUser?.email, equals('original@werun.studio'));

      final textFields = find.byType(TextFormField);
      // 0: 姓名, 1: 个人简介, 2: 手机号, 3: 邮箱
      // 清空个人简介与邮箱
      await tester.enterText(textFields.at(1), '');
      await tester.enterText(textFields.at(3), '');

      // 保存
      await tester.tap(find.text('保存'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 验证已被成功清空为 null，而非被 copyWith 的 ?? 吞掉回退至旧值
      expect(customVm.currentUser?.bio, isNull);
      expect(customVm.currentUser?.email, isNull);
    });
  });
}
