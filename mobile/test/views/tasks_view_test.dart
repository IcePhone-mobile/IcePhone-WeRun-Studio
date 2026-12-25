import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/theme/app_theme.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/mock/mock_task_repository.dart';
import 'package:icephone_mobile/data/models/task_models.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/task_repository.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/tasks/tasks_view.dart';
import 'package:provider/provider.dart';

void main() {
  testWidgets('task workbench opens project, task and statistics drilldowns', (
    tester,
  ) async {
    _setViewport(tester, const Size(430, 932));
    await _pumpWorkbench(
      tester,
      user: MockData.users.firstWhere((user) => user.role == UserRole.teacher),
    );

    expect(find.text('任务工作台'), findsOneWidget);
    expect(find.text('校园开放日互动展台'), findsOneWidget);
    expect(find.text('汇总本周实验室值班安排'), findsOneWidget);
    expect(find.text('统计'), findsOneWidget);

    await tester.tap(find.text('校园开放日互动展台'));
    await tester.pumpAndSettle();
    expect(find.text('项目详情'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('整理展台讲解词与动线'),
      280,
      scrollable: find.byType(Scrollable),
    );
    expect(find.text('整理展台讲解词与动线'), findsOneWidget);
    expect(find.text('确认现场网络与设备清单'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('确认现场网络与设备清单'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认现场网络与设备清单'));
    await tester.pumpAndSettle();
    expect(find.text('任务详情'), findsOneWidget);
    expect(find.text('确认现场网络与设备清单'), findsWidgets);
    expect(tester.takeException(), isNull);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('统计'));
    await tester.pumpAndSettle();
    expect(find.text('任务统计'), findsOneWidget);
    expect(find.textContaining('完成率'), findsWidgets);
    expect(find.text('当前逾期'), findsOneWidget);
    expect(find.text('逾期完成'), findsWidgets);
    expect(find.text('已完成'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('task workbench and statistics tolerate compact screens', (
    tester,
  ) async {
    _setViewport(tester, const Size(320, 640));
    await _pumpWorkbench(
      tester,
      user: MockData.users.firstWhere((user) => user.role == UserRole.teacher),
      textScale: 1.35,
    );
    expect(find.text('任务工作台'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('统计'));
    await tester.pumpAndSettle();
    expect(find.text('任务统计'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('formatTaskApiTime converts UTC to UTC+8 and keeps local wall time', () {
    expect(
      formatTaskApiTime(DateTime.utc(2026, 12, 25, 10, 30, 0)),
      '2026-12-25T18:30:00',
    );
    expect(
      formatTaskApiTime(DateTime(2026, 12, 25, 18, 30, 0)),
      '2026-12-25T18:30:00',
    );
  });
}

Future<void> _pumpWorkbench(
  WidgetTester tester, {
  required UserModel user,
  double textScale = 1,
}) async {
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthViewModel>(
          create: (_) => AuthViewModel(
            authRepository: MockAuthRepository(initialUser: user),
          ),
        ),
        Provider<ITaskRepository>.value(
          value: MockTaskRepository(viewerId: user.id),
        ),
      ],
      child: MaterialApp(
        theme: AppTheme.darkTheme,
        home: MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
          child: const Scaffold(body: CollaborationTasksView()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void _setViewport(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}
