import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/storage/app_preferences.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/mock/mock_feed_repository.dart';
import 'package:icephone_mobile/data/mock/mock_member_repository.dart';
import 'package:icephone_mobile/data/repositories/member_repository.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/feed_viewmodel.dart';
import 'package:icephone_mobile/views/profile/member_profile_view.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('MemberProfileView Tests', () {
    late AuthViewModel authVm;
    late IMemberRepository memberRepo;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await AppPreferences.init();
      authVm = AuthViewModel(
        authRepository: MockAuthRepository(initialUser: MockData.users.first),
      );
      await authVm.init();
      memberRepo = MockMemberRepository();
    });

    /// 构建被测页面，当前登录用户为 MockData.users.first
    Widget buildSubject(String memberId) {
      return MultiProvider(
        providers: [
          Provider<IMemberRepository>.value(value: memberRepo),
          ChangeNotifierProvider<AuthViewModel>.value(value: authVm),
          // 主页会读取动态流里同一条动态的最新状态
          ChangeNotifierProvider<FeedViewModel>(
            create: (_) => FeedViewModel(feedRepository: MockFeedRepository()),
          ),
        ],
        child: MaterialApp(
          home: MemberProfileView(memberId: memberId, fallbackName: '占位姓名'),
        ),
      );
    }

    testWidgets('查看他人主页时展示资料详情与发消息入口',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // u_student_2 为另一位学生成员
      await tester.pumpWidget(buildSubject('u_student_2'));
      await tester.pumpAndSettle();

      // 1. 资料卡片呈现姓名、部门、学号
      expect(find.text('苏晓月'), findsWidgets);
      expect(find.text('WeRun'), findsWidgets);
      expect(find.textContaining('20230102'), findsOneWidget);

      // 2. 查看他人时必须出现发消息按钮
      expect(find.text('发消息'), findsOneWidget);

      // 3. 动态区标题为第三人称
      expect(find.text('TA 发布的动态'), findsOneWidget);
    });

    testWidgets('联系人主页显示部门负责人而非管理员/教师', (tester) async {
      final original = MockData.users[1];
      MockData.users[1] = original.copyWith(departmentLead: true);
      addTearDown(() => MockData.users[1] = original);
      await tester.pumpWidget(buildSubject(original.id));
      await tester.pumpAndSettle();
      expect(find.text('部门负责人'), findsOneWidget);
      expect(find.text('管理员/教师'), findsNothing);
      expect(find.text('WeRun'), findsWidgets);
    });

    testWidgets('查看自己的主页时隐藏发消息入口', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // u_student_1 即当前登录用户
      await tester.pumpWidget(buildSubject('u_student_1'));
      await tester.pumpAndSettle();

      expect(find.text('李云泽'), findsWidgets);
      expect(find.text('发消息'), findsNothing);
      expect(find.text('我的动态'), findsOneWidget);
    });

    testWidgets('成员不存在时展示错误态与重试按钮', (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(buildSubject('u_not_exist'));
      await tester.pumpAndSettle();

      expect(find.text('重新加载'), findsOneWidget);
      expect(find.text('发消息'), findsNothing);
    });
  });
}
