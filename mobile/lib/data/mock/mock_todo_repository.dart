import 'package:icephone_mobile/data/models/todo_models.dart';
import 'package:icephone_mobile/data/repositories/todo_repository.dart';

class MockTodoRepository implements ITodoRepository {
  MockTodoRepository({
    this.isTeacher = false,
    this.userName = '李云泽',
    this.userDepartment = 'WeRun',
  });

  final bool isTeacher;
  final String userName;
  final String userDepartment;

  @override
  Future<TodoSummary> getTodos({
    String status = 'pending',
    String? order,
  }) async {
    final now = DateTime.now();
    final pending = <TodoItem>[
      TodoItem(
        key: 'pending:task:t1:exec',
        targetType: 'task',
        targetId: 't1',
        title: '完善接口联调记录',
        tag: '待重新提交',
        tone: 'amber',
        icon: 'clipboard',
        source: '任务 · 冬季实验台联调',
        actorName: userName,
        detail: '',
        time: now.add(const Duration(hours: 4)),
        timeLabel: '截止',
        status: 'pending',
        canOpenDetail: true,
      ),
      TodoItem(
        key: 'pending:meeting:m1:respond',
        targetType: 'meeting',
        targetId: 'mt_2',
        title: 'WeRun 第 12 次组会',
        tag: '待回应',
        tone: 'blue',
        icon: 'calendar',
        source: '会议 · 组会',
        actorName: userName,
        detail: '',
        time: now.add(const Duration(days: 1, hours: 2)),
        timeLabel: '会议开始',
        status: 'pending',
        canOpenDetail: true,
      ),
      TodoItem(
        key: 'pending:task:t4:exec',
        targetType: 'task',
        targetId: 't4',
        title: '补录设备校验日期',
        tag: '进行中',
        tone: 'blue',
        icon: 'clipboard',
        source: '任务 · 实验室设备台账',
        actorName: userName,
        detail: '',
        time: now.add(const Duration(days: 5)),
        timeLabel: '截止',
        status: 'pending',
        canOpenDetail: true,
      ),
    ];
    final done = <TodoItem>[
      TodoItem(
        key: 'done:meeting:m2:signin',
        targetType: 'meeting',
        targetId: 'mt_1',
        title: '移动端接口对齐会',
        tag: '会议签到',
        tone: 'gray',
        icon: 'calendar',
        source: '会议 · 内部集会',
        actorName: userName,
        detail: '',
        time: now.subtract(const Duration(hours: 2)),
        timeLabel: '处理于',
        status: 'done',
        canOpenDetail: true,
      ),
      TodoItem(
        key: 'done:task:t0:start',
        targetType: 'task',
        targetId: 't0',
        title: '历史已转派任务示例',
        tag: '开始执行',
        tone: 'gray',
        icon: 'clipboard',
        source: '任务 · 独立任务',
        actorName: userName,
        detail: '当前无详情访问权限',
        time: now.subtract(const Duration(days: 2)),
        timeLabel: '处理于',
        status: 'done',
        canOpenDetail: false,
      ),
    ];

    final effectiveOrder = order ?? (status == 'done' ? 'recent' : 'soon');
    final list = List<TodoItem>.from(status == 'done' ? done : pending);
    list.sort((a, b) {
      final at = a.time ?? DateTime.fromMillisecondsSinceEpoch(0);
      final bt = b.time ?? DateTime.fromMillisecondsSinceEpoch(0);
      return effectiveOrder == 'recent' ? bt.compareTo(at) : at.compareTo(bt);
    });

    final todayCount = pending
        .where(
          (i) =>
              i.time != null &&
              i.time!.year == now.year &&
              i.time!.month == now.month &&
              i.time!.day == now.day,
        )
        .length;

    return TodoSummary(
      serverNow: now,
      userName: userName,
      userDepartment: isTeacher ? '全部部门' : userDepartment,
      canUseTimetable: !isTeacher,
      canViewAvailability: true,
      pendingCount: pending.length,
      todayCount: todayCount,
      doneCount: done.length,
      items: list,
    );
  }
}
