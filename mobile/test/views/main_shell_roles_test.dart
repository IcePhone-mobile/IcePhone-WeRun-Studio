import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/mock/mock_chat_repository.dart';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/mock/mock_stats_repository.dart';
import 'package:icephone_mobile/data/models/monthly_stat_model.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/stats_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/theme_viewmodel.dart';
import 'package:icephone_mobile/views/main_shell_view.dart';
import 'package:icephone_mobile/views/profile/profile_view.dart';
import 'package:icephone_mobile/views/stats/stats_dashboard_view.dart';
import 'package:icephone_mobile/views/stats/student_posts_drilldown_view.dart';
import 'package:provider/provider.dart';

void main() {
  final student = MockData.users.first;
  final users = [
    student,
    student.copyWith(departmentLead: true),
    MockData.users.firstWhere((user) => user.role.name == 'teacher'),
  ];
  for (final user in users) {
    final label = user.isDepartmentLead ? 'lead' : user.role.name;
    testWidgets('$label sees only permitted navigation destinations', (
      tester,
    ) async {
      final authVm = AuthViewModel(
        authRepository: MockAuthRepository(initialUser: user),
      );
      final chatVm = ChatViewModel(chatRepository: MockChatRepository());
      final statsRepo = _CountingStatsRepository();
      final statsVm = StatsViewModel(
        statsRepository: statsRepo,
        initialMonth: '2026-10',
      );
      addTearDown(chatVm.dispose);
      addTearDown(authVm.dispose);
      addTearDown(statsVm.dispose);
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider.value(value: chatVm),
            ChangeNotifierProvider.value(value: statsVm),
            ChangeNotifierProvider(create: (_) => ThemeViewModel()),
          ],
          child: const MaterialApp(home: MainShellView()),
        ),
      );
      await tester.pumpAndSettle();
      expect(statsRepo.monthlyRequests, 0);
      final boardTab = find.text('数据看板');
      if (authVm.isTeacher) {
        expect(boardTab, findsOneWidget);
        await tester.tap(boardTab);
        await tester.pumpAndSettle();
        expect(find.byType(StatsDashboardView), findsOneWidget);
        expect(statsRepo.monthlyRequests, 1);
      } else {
        expect(boardTab, findsNothing);
        expect(find.byType(StatsDashboardView), findsNothing);
        expect(statsRepo.monthlyRequests, 0);
      }
      await tester.tap(find.text('我的'));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileView), findsOneWidget);
      if (user.isDepartmentLead) {
        expect(find.text('部门负责人'), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox.shrink());
      chatVm.stopRealtimeSync();
    });
  }

  testWidgets('direct stats routes never fetch for a department lead', (
    tester,
  ) async {
    final lead = student.copyWith(departmentLead: true);
    final authVm = AuthViewModel(
      authRepository: MockAuthRepository(initialUser: lead),
    );
    final statsRepo = _CountingStatsRepository();
    final statsVm = StatsViewModel(statsRepository: statsRepo);
    addTearDown(authVm.dispose);
    addTearDown(statsVm.dispose);
    for (final page in <Widget>[
      const StatsDashboardView(),
      StudentPostsDrilldownView(student: MockData.initialMonthlyStats.first),
    ]) {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider.value(value: statsVm),
          ],
          child: MaterialApp(home: page),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('管理员/教师专属模块'), findsOneWidget);
    }
    expect(statsRepo.monthlyRequests, 0);
    expect(statsRepo.drilldownRequests, 0);
  });
}

class _CountingStatsRepository extends MockStatsRepository {
  int monthlyRequests = 0;
  int drilldownRequests = 0;

  @override
  Future<List<StudentMonthlyStatModel>> getMonthlyStats({
    required String month,
    String? department,
  }) {
    monthlyRequests++;
    return super.getMonthlyStats(month: month, department: department);
  }

  @override
  Future<List<PostModel>> getStudentPostsByMonth({
    required String studentId,
    required String month,
  }) {
    drilldownRequests++;
    return super.getStudentPostsByMonth(studentId: studentId, month: month);
  }
}
