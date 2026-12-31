import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/theme/app_theme.dart';
import 'package:icephone_mobile/data/mock/mock_timetable_repository.dart';
import 'package:icephone_mobile/data/mock/mock_todo_repository.dart';
import 'package:icephone_mobile/data/models/timetable_models.dart';
import 'package:icephone_mobile/data/models/todo_models.dart';
import 'package:icephone_mobile/data/repositories/timetable_repository.dart';
import 'package:icephone_mobile/data/repositories/todo_repository.dart';
import 'package:icephone_mobile/viewmodels/todo_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/todo/availability_view.dart';
import 'package:icephone_mobile/views/collaboration/todo/timetable_view.dart';
import 'package:icephone_mobile/views/collaboration/todo/todo_view.dart';
import 'package:provider/provider.dart';

class _DelayedTodoRepository implements ITodoRepository {
  final pendingCompleter = Completer<TodoSummary>();
  final doneCompleter = Completer<TodoSummary>();

  @override
  Future<TodoSummary> getTodos({String status = 'pending', String? order}) =>
      status == 'done' ? doneCompleter.future : pendingCompleter.future;
}

TodoSummary _summary(String label) => TodoSummary(
  serverNow: DateTime(2026, 12, 31, 10),
  userName: '测试员',
  userDepartment: 'WeRun',
  canUseTimetable: true,
  canViewAvailability: true,
  pendingCount: 1,
  todayCount: 1,
  doneCount: 1,
  items: [
    TodoItem(
      key: label,
      targetType: 'task',
      targetId: label,
      title: label,
      tag: '进行中',
      tone: 'blue',
      icon: 'clipboard',
      source: '任务',
      actorName: '测试员',
      detail: '',
      time: DateTime(2026, 12, 31, 12),
      timeLabel: '截止',
      status: label,
      canOpenDetail: true,
    ),
  ],
);

void main() {
  group('timetable week helpers', () {
    test('parses ranges and formats compactly', () {
      expect(parseTimetableWeeks('1-4, 6，8、10-12'), [1, 2, 3, 4, 6, 8, 10, 11, 12]);
      expect(formatTimetableWeeks([1, 2, 3, 5, 7, 8]), '1-3,5,7-8');
      expect(() => parseTimetableWeeks('0-3'), throwsFormatException);
      expect(() => parseTimetableWeeks('10-5'), throwsFormatException);
      expect(() => parseTimetableWeeks('1-31'), throwsFormatException);
    });
  });

  group('CollaborationTodoView', () {
    testWidgets('student sees hero, timetable, availability, pending/done tabs', (
      tester,
    ) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ITodoRepository>.value(value: MockTodoRepository()),
            Provider<ITimetableRepository>.value(
              value: MockTimetableRepository(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.lightTheme,
            home: const Scaffold(body: CollaborationTodoView()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('我的待办'), findsOneWidget);
      expect(find.text('我的课表'), findsOneWidget);
      expect(find.text('成员空闲时间表'), findsOneWidget);
      expect(find.text('完善接口联调记录'), findsOneWidget);
      expect(find.text('补录设备校验日期'), findsOneWidget);
      expect(find.text('进行中'), findsOneWidget);

      await tester.tap(find.textContaining('已处理'));
      await tester.pumpAndSettle();
      expect(find.text('移动端接口对齐会'), findsOneWidget);
      expect(find.textContaining('当前无详情访问权限'), findsOneWidget);
    });

    testWidgets('teacher hides personal timetable but sees availability in dark mode', (
      tester,
    ) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<ITodoRepository>.value(
              value: MockTodoRepository(isTeacher: true, userName: '周明辉'),
            ),
            Provider<ITimetableRepository>.value(
              value: MockTimetableRepository(defaultDepartment: 'all'),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.darkTheme,
            home: const Scaffold(body: CollaborationTodoView()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('我的课表'), findsNothing);
      expect(find.text('成员空闲时间表'), findsOneWidget);
      expect(find.textContaining('全部部门'), findsOneWidget);
    });
  });

  group('TodoViewModel race guard', () {
    test('stale pending response does not overwrite newer done tab', () async {
      final repo = _DelayedTodoRepository();
      final vm = TodoViewModel(repository: repo);
      final f1 = vm.load();
      final f2 = vm.selectStatus('done');

      // 新请求先返回，旧请求后返回
      repo.doneCompleter.complete(_summary('done-item'));
      await f2;
      expect(vm.status, 'done');
      expect(vm.items.single.title, 'done-item');

      repo.pendingCompleter.complete(_summary('stale-pending-item'));
      await f1;
      expect(vm.status, 'done');
      expect(vm.items.single.title, 'done-item');
      vm.dispose();
    });
  });

  group('TimetableView & AvailabilityView', () {
    testWidgets('timetable edits course and retains input on conflict error', (
      tester,
    ) async {
      final repo = MockTimetableRepository();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: TimetableView(repository: repo),
        ),
      );
      await tester.pumpAndSettle();

      // 冲突校验失败时保留输入内容并显示错误
      await tester.tap(find.text('新增课程'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, '课程名称 *'),
        '冲突验证课',
      );
      await tester.tap(find.text('保存课程'));
      await tester.pumpAndSettle();
      expect(find.textContaining('已安排'), findsOneWidget);
      expect(find.text('冲突验证课'), findsOneWidget);
      await tester.tap(find.text('取消'));
      await tester.pumpAndSettle();

      // 编辑课程
      await tester.tap(find.text('程序设计'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('编辑'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextFormField, '课程名称 *'),
        '高级程序设计',
      );
      await tester.tap(find.text('保存课程'));
      await tester.pumpAndSettle();
      expect(find.text('高级程序设计'), findsOneWidget);
    });
    testWidgets('timetable adds and deletes a course', (tester) async {
      final repo = MockTimetableRepository();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: TimetableView(repository: repo),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('程序设计'), findsOneWidget);
      expect(find.text('3 堂课'), findsOneWidget);

      // 点空白节次 +（周一 1-2 已有程序设计，第一个 + 对应周二 1-2）
      await tester.tap(find.text('+').first);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, '课程名称 *'),
        '离散数学',
      );
      await tester.tap(find.text('保存课程'));
      await tester.pumpAndSettle();

      expect(find.text('离散数学'), findsOneWidget);
      expect(find.text('4 堂课'), findsOneWidget);

      await tester.tap(find.text('离散数学'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('删除'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('删除').last);
      await tester.pumpAndSettle();

      expect(find.text('离散数学'), findsNothing);
      expect(find.text('3 堂课'), findsOneWidget);
    });

    testWidgets('availability shows summary and allows scope switching', (
      tester,
    ) async {
      final repo = MockTimetableRepository(defaultDepartment: 'WeRun');
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: AvailabilityView(repository: repo, initialScope: 'WeRun'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('3 人 · 已录课表 3 人'), findsOneWidget);
      expect(find.text('均有课'), findsWidgets);
      expect(find.text('均无课'), findsWidgets);

      await tester.tap(find.text('WeRun'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('IcePhone').last);
      await tester.pumpAndSettle();

      expect(find.textContaining('2 人 · 已录课表 1 人'), findsOneWidget);
      expect(find.textContaining('1 人未录入所选学年课表'), findsOneWidget);
    });
  });
}
