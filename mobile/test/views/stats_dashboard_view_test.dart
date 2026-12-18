import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/mock/mock_stats_repository.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/stats_viewmodel.dart';
import 'package:icephone_mobile/views/stats/stats_dashboard_view.dart';
import 'package:provider/provider.dart';

void main() {
  group('StatsDashboardView Tests', () {
    testWidgets(
        'Student view intercepts, allows switching to teacher view without top AppBar, and allows report export',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final authRepo = MockAuthRepository(initialUser: MockData.users.first);
      final authVm = AuthViewModel(authRepository: authRepo);
      final statsRepo = MockStatsRepository();
      final statsVm = StatsViewModel(statsRepository: statsRepo, initialMonth: '2026-10');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider.value(value: statsVm),
          ],
          child: const MaterialApp(
            home: StatsDashboardView(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 1. 学生视角：验证拦截提示与锁定安全说明，杜绝越权切换按钮，且无死板 AppBar
      expect(find.byType(AppBar), findsNothing);
      expect(find.text('管理员/教师专属模块'), findsOneWidget);
      expect(find.text('切换至教师视角'), findsNothing);
      expect(find.text('如需查看组织学术与发帖大盘，请使用管理员/教师账号登录'), findsOneWidget);

      // 2. 正常角色切换（登入教师账号，验证教师视角）
      authVm.switchUser('u_teacher_1');
      statsVm.loadStats();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 3. 教师视角：验证依然无死板 AppBar
      expect(find.byType(AppBar), findsNothing);

      // 4. 验证月份筛选与部门筛选存在，并测试月份选择器与上一月/下一月步进
      expect(find.text('全部部门'), findsOneWidget);
      expect(find.text('2026年10月'), findsOneWidget);
      expect(find.byTooltip('上一月'), findsOneWidget);
      expect(find.byTooltip('下一月'), findsOneWidget);

      // 测试点击【上一月】步进键
      await tester.tap(find.byTooltip('上一月'));
      await tester.pumpAndSettle();
      expect(statsVm.selectedMonth, '2026-09');
      expect(find.text('2026年9月'), findsOneWidget);

      // 测试点击年月触发器打开 12 月网格 BottomSheet
      await tester.tap(find.text('2026年9月'));
      await tester.pumpAndSettle();
      expect(find.text('选择统计月份'), findsOneWidget);
      expect(find.text('2026 年'), findsOneWidget);
      expect(find.text('8月'), findsOneWidget);

      // 点击 8月 确认切月
      await tester.tap(find.text('8月'));
      await tester.pumpAndSettle();
      expect(find.text('选择统计月份'), findsNothing); // 弹窗自动关闭
      expect(statsVm.selectedMonth, '2026-08');
      expect(find.text('2026年8月'), findsOneWidget);

      // 测试点击【下一月】步进键回到 9月
      await tester.tap(find.byTooltip('下一月'));
      await tester.pumpAndSettle();
      expect(statsVm.selectedMonth, '2026-09');
      expect(find.text('2026年9月'), findsOneWidget);

      // 5. 验证导出报表按钮存在且可点击弹出导出对话框
      final exportBtn = find.byTooltip('导出报表');
      expect(exportBtn, findsOneWidget);

      await tester.tap(exportBtn);
      await tester.pumpAndSettle();

      expect(find.text('报表导出成功'), findsOneWidget);
      expect(find.text('我知道了'), findsOneWidget);

      // 关闭导出弹窗
      await tester.tap(find.text('我知道了'));
      await tester.pumpAndSettle();

      // 6. 验证学生发帖量排名与明细正常渲染
      expect(find.text('学生发帖量排名与明细'), findsOneWidget);
      expect(find.textContaining('名学生'), findsOneWidget);
    });
  });
}
