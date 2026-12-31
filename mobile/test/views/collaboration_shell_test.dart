import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/theme/app_theme.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/mock/mock_meeting_repository.dart';
import 'package:icephone_mobile/data/mock/mock_task_repository.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/meeting_repository.dart';
import 'package:icephone_mobile/data/repositories/task_repository.dart';
import 'package:icephone_mobile/main.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/collaboration_shell.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meetings_view.dart';
import 'package:icephone_mobile/views/common/floating_glass_nav_bar.dart';
import 'package:icephone_mobile/views/profile/profile_view.dart';
import 'package:icephone_mobile/views/stats/stats_dashboard_view.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets(
    'collaboration tabs have one order and support tapping and swiping',
    (tester) async {
      _setViewport(tester, const Size(320, 430));
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthViewModel>(
              create: (_) => AuthViewModel(
                authRepository: MockAuthRepository(
                  initialUser: MockData.users.first,
                ),
              ),
            ),
            Provider<ITaskRepository>.value(
              value: MockTaskRepository(viewerId: 'u_student_1'),
            ),
            Provider<IMeetingRepository>.value(
              value: MockMeetingRepository(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(
              body: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(1.4)),
                child: CollaborationShell(),
              ),
            ),
          ),
        ),
      );

      final bar = tester.widget<TabBar>(find.byType(TabBar));
      expect(bar.tabs.cast<Tab>().map((tab) => tab.text), ['待办', '任务', '会议']);
      expect(find.text('待办功能准备中'), findsOneWidget);

      await tester.tap(find.text('任务'));
      await tester.pumpAndSettle();
      expect(find.text('任务工作台'), findsOneWidget);

      await tester.drag(find.byType(TabBarView), const Offset(-250, 0));
      await tester.pumpAndSettle();
      expect(find.byType(CollaborationMeetingsView), findsOneWidget);

      await tester.tap(find.text('待办'));
      await tester.pumpAndSettle();
      expect(find.text('待办功能准备中'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  for (final role in UserRole.values) {
    testWidgets(
      '${role.name} can open Collaboration without changing board access',
      (tester) async {
        _setViewport(tester, const Size(320, 690));
        final user = MockData.users.firstWhere((user) => user.role == role);
        await tester.pumpWidget(
          IcePhoneApp(
            isMock: true,
            authRepository: MockAuthRepository(initialUser: user),
          ),
        );
        await tester.pumpAndSettle();

        final nav = find.byType(FloatingGlassNavBar);
        expect(
          tester
              .widget<FloatingGlassNavBar>(nav)
              .items
              .map((item) => item.label),
          ['消息', '动态', '协作', if (role.isTeacher) '数据看板', '我的'],
        );
        Finder navItem(String label) =>
            find.descendant(of: nav, matching: find.text(label));
        await tester.tap(navItem('协作'));
        await tester.pumpAndSettle();
        expect(find.byType(CollaborationShell), findsOneWidget);
        expect(find.text('待办功能准备中'), findsOneWidget);
        expect(find.byType(StatsDashboardView), findsNothing);

        if (role.isTeacher) {
          // The existing board filters need more room than the compact tab bar.
          tester.view.physicalSize = const Size(430, 780);
          await tester.pumpAndSettle();
          await tester.tap(navItem('数据看板'));
          await tester.pumpAndSettle();
          expect(find.byType(StatsDashboardView), findsOneWidget);
          final authVm = tester.element(nav).read<AuthViewModel>();
          unawaited(authVm.switchUser('u_student_1'));
          await tester.pumpAndSettle();
          expect(navItem('数据看板'), findsNothing);
          expect(find.byType(StatsDashboardView), findsNothing);
        }

        await tester.tap(navItem('我的'));
        await tester.pumpAndSettle();
        expect(find.byType(ProfileView), findsOneWidget);
        expect(find.byType(CollaborationShell), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  }
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
