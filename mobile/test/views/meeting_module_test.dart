import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/main.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_stats_view.dart';
import 'package:icephone_mobile/views/collaboration/meetings/notification_center_view.dart';
import 'package:icephone_mobile/views/common/floating_glass_nav_bar.dart';

void main() {
  testWidgets('教师会议页保留管理入口并能打开部门统计', (tester) async {
    final teacher = MockData.users.firstWhere((u) => u.role == UserRole.teacher);
    await _openMeetings(tester, teacher);

    expect(find.text('发起预约'), findsOneWidget);
    expect(find.text('部门统计 ›'), findsOneWidget);
    expect(find.byTooltip('通知中心'), findsOneWidget);

    await tester.tap(find.text('部门统计 ›'));
    await tester.pumpAndSettle();

    expect(find.byType(MeetingStatsView), findsOneWidget);
    expect(find.text('应到人次'), findsOneWidget);
    expect(find.text('出席率'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('学生会议页没有管理与统计入口，通知中心可打开', (tester) async {
    final student = MockData.users.firstWhere(
      (u) => u.role == UserRole.student,
      orElse: () => MockData.users.first,
    );
    await _openMeetings(tester, student);

    expect(find.text('发起预约'), findsNothing);
    expect(find.text('部门统计 ›'), findsNothing);

    await tester.tap(find.byTooltip('通知中心'));
    await tester.pumpAndSettle();

    expect(find.byType(NotificationCenterView), findsOneWidget);
    expect(find.text('全部已读'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<void> _openMeetings(WidgetTester tester, UserModel user) async {
  tester.view.physicalSize = const Size(430, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  await tester.pumpWidget(
    IcePhoneApp(
      isMock: true,
      authRepository: MockAuthRepository(initialUser: user),
    ),
  );
  await tester.pumpAndSettle();

  final nav = find.byType(FloatingGlassNavBar);
  await tester.tap(find.descendant(of: nav, matching: find.text('协作')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('会议'));
  await tester.pumpAndSettle();
}
