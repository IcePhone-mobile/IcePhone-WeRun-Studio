import 'package:icephone_mobile/data/models/task_models.dart';
import 'package:icephone_mobile/data/repositories/task_repository.dart';

/// 离线演示仓储：只读展示任务工作台、详情和统计，不模拟真实写入流程。
class MockTaskRepository implements ITaskRepository {
  MockTaskRepository({this.viewerId = 'u_teacher_1'});

  final String viewerId;

  DateTime get _now => DateTime.now();

  String _time(DateTime value) => formatTaskApiTime(value);

  Map<String, dynamic> _member({
    required String id,
    required String name,
    String role = 'STUDENT',
    String organization = 'WeRun',
    String department = '技术组',
    bool departmentLead = false,
  }) => {
    'id': id,
    'name': name,
    'role': role,
    'organization': organization,
    'department': department,
    'departmentLead': departmentLead,
  };

  Map<String, dynamic> _project({
    required String id,
    required String title,
    required String scope,
    required String status,
    required DateTime dueAt,
    required DateTime createdAt,
    bool canManage = true,
  }) => {
    'id': id,
    'title': title,
    'scope': scope,
    'status': status,
    'closed': status == 'CLOSED',
    'closedAt': status == 'CLOSED'
        ? _time(_now.subtract(const Duration(days: 4)))
        : null,
    'dueAt': _time(dueAt),
    'createdAt': _time(createdAt),
    'canManage': canManage,
    'isParticipant': true,
  };

  Map<String, dynamic> _task({
    required String id,
    required String projectId,
    required String title,
    required String status,
    required DateTime dueAt,
    String projectTitle = '',
    String scope = 'WeRun',
    String assignmentMode = 'ASSIGN',
    String assigneeId = '',
    String assigneeName = '',
    bool requiredForClose = true,
    DateTime? completedAt,
    DateTime? canceledAt,
    int version = 1,
    String? myClaimStatus,
  }) {
    final normalized = status.toUpperCase();
    final terminal = normalized == 'DONE' || normalized == 'CANCELED';
    final currentOverdue = !terminal && dueAt.isBefore(_now);
    final overdueDone =
        normalized == 'DONE' &&
        completedAt != null &&
        completedAt.isAfter(dueAt);
    return {
      'id': id,
      'title': title,
      'projectId': projectId,
      'projectTitle': projectTitle,
      'scope': scope,
      'status': normalized,
      'assignmentMode': assignmentMode,
      'dueAt': _time(dueAt),
      'assigneeId': assigneeId,
      'assigneeName': assigneeName,
      'assigneeDepartment': assigneeId.isEmpty ? '' : '技术组',
      'requiredForClose': requiredForClose,
      'completedAt': completedAt == null ? null : _time(completedAt),
      'canceledAt': canceledAt == null ? null : _time(canceledAt),
      'version': version,
      'currentOverdue': currentOverdue,
      'overdueDone': overdueDone,
      'myClaimStatus': myClaimStatus,
    };
  }

  List<Map<String, dynamic>> _projects() => [
    _project(
      id: 'p_demo_1',
      title: '校园开放日互动展台',
      scope: 'WeRun',
      status: 'OPEN',
      dueAt: _now.add(const Duration(days: 8)),
      createdAt: _now.subtract(const Duration(days: 12)),
    ),
    _project(
      id: 'p_demo_2',
      title: '移动端体验专项',
      scope: '合作项目',
      status: 'CLOSED',
      dueAt: _now.subtract(const Duration(days: 12)),
      createdAt: _now.subtract(const Duration(days: 40)),
    ),
  ];

  List<Map<String, dynamic>> _projectTasks(String projectId) {
    switch (projectId) {
      case 'p_demo_1':
        return [
          _task(
            id: 't_demo_1',
            projectId: projectId,
            projectTitle: '校园开放日互动展台',
            title: '整理展台讲解词与动线',
            status: 'TODO',
            dueAt: _now.add(const Duration(days: 3)),
            assigneeId: 'u_student_2',
            assigneeName: '苏晓月',
          ),
          _task(
            id: 't_demo_2',
            projectId: projectId,
            projectTitle: '校园开放日互动展台',
            title: '完成签到打卡页交互',
            status: 'IN_PROGRESS',
            dueAt: _now.add(const Duration(days: 2)),
            assigneeId: 'u_student_1',
            assigneeName: '李云泽',
            version: 3,
          ),
          _task(
            id: 't_demo_3',
            projectId: projectId,
            projectTitle: '校园开放日互动展台',
            title: '确认现场网络与设备清单',
            status: 'REVIEW',
            dueAt: _now.add(const Duration(days: 1)),
            assigneeId: 'u_student_3',
            assigneeName: '陈皓宇',
            version: 2,
          ),
          _task(
            id: 't_demo_4',
            projectId: projectId,
            projectTitle: '校园开放日互动展台',
            title: '提交主视觉初稿',
            status: 'DONE',
            dueAt: _now.subtract(const Duration(days: 3)),
            completedAt: _now.subtract(const Duration(days: 1)),
            assigneeId: 'u_student_4',
            assigneeName: '林嘉怡',
            version: 4,
          ),
          _task(
            id: 't_demo_5',
            projectId: projectId,
            projectTitle: '校园开放日互动展台',
            title: '尝试外部直播连线',
            status: 'CANCELED',
            requiredForClose: false,
            assignmentMode: 'CLAIM',
            dueAt: _now.subtract(const Duration(days: 5)),
            canceledAt: _now.subtract(const Duration(days: 6)),
          ),
        ];
      case 'p_demo_2':
        return [
          _task(
            id: 't_demo_6',
            projectId: projectId,
            projectTitle: '移动端体验专项',
            title: '梳理移动端无障碍检查项',
            status: 'DONE',
            scope: '合作项目',
            dueAt: _now.subtract(const Duration(days: 20)),
            completedAt: _now.subtract(const Duration(days: 19)),
            assigneeId: 'u_student_1',
            assigneeName: '李云泽',
          ),
          _task(
            id: 't_demo_7',
            projectId: projectId,
            projectTitle: '移动端体验专项',
            title: '完善深色模式对比度',
            status: 'DONE',
            scope: '合作项目',
            dueAt: _now.subtract(const Duration(days: 18)),
            completedAt: _now.subtract(const Duration(days: 18)),
            assigneeId: 'u_student_3',
            assigneeName: '陈皓宇',
          ),
        ];
      default:
        return const [];
    }
  }

  List<Map<String, dynamic>> _standalone() => [
    _task(
      id: 't_demo_standalone_1',
      projectId: '',
      title: '汇总本周实验室值班安排',
      status: 'TODO',
      dueAt: _now.add(const Duration(days: 4)),
      assigneeId: 'u_student_2',
      assigneeName: '苏晓月',
      scope: 'WeRun',
    ),
    _task(
      id: 't_demo_standalone_2',
      projectId: '',
      title: '归档秋季招新宣讲资料',
      status: 'DONE',
      dueAt: _now.subtract(const Duration(days: 8)),
      completedAt: _now.subtract(const Duration(days: 9)),
      assigneeId: 'u_student_1',
      assigneeName: '李云泽',
      scope: 'WeRun',
    ),
  ];

  List<Map<String, dynamic>> _allTasks() => [
    for (final project in _projects())
      ..._projectTasks(project['id'] as String),
    ..._standalone(),
  ];

  Map<String, dynamic> _projectMap(String projectId) =>
      _projects().firstWhere((project) => project['id'] == projectId);

  @override
  Future<TaskWorkspace> getWorkspace() async {
    return TaskWorkspace.fromJson({
      'serverNow': _time(_now),
      'canViewStats': viewerId == 'u_teacher_1',
      'canCreateWork': false,
      'projects': _projects(),
      'standaloneTasks': _standalone(),
    });
  }

  @override
  Future<List<TaskCandidate>> getCandidates({String? projectId}) async {
    return [
      TaskCandidate.fromJson({
        'member': _member(
          id: 'u_student_1',
          name: '李云泽',
          departmentLead: true,
          department: 'WeRun Studio',
        ),
        'inProject': true,
        'willJoinProject': false,
      }),
      TaskCandidate.fromJson({
        'member': _member(id: 'u_student_2', name: '苏晓月'),
        'inProject': true,
        'willJoinProject': false,
      }),
      TaskCandidate.fromJson({
        'member': _member(id: 'u_student_3', name: '陈皓宇'),
        'inProject': false,
        'willJoinProject': true,
      }),
      TaskCandidate.fromJson({
        'member': _member(id: 'u_student_4', name: '林嘉怡'),
        'inProject': false,
        'willJoinProject': true,
      }),
    ];
  }

  @override
  Future<TaskProjectDetail> getProject(String projectId) async {
    final project = _projectMap(projectId);
    final tasks = _projectTasks(projectId);
    final validCount = tasks
        .where((task) => task['status'] != 'CANCELED')
        .length;
    final doneCount = tasks.where((task) => task['status'] == 'DONE').length;
    return TaskProjectDetail.fromJson({
      ...project,
      'goal': '用可交互的打卡与展示装置，让来访者了解实验室的项目方向。',
      'deliverable': '互动页面原型、现场设备清单、讲解词与备份方案。',
      'createdBy': _member(
        id: viewerId,
        name: '周明辉',
        role: 'TEACHER',
        organization: '',
        department: '实验室',
      ),
      'updatedAt': _time(_now.subtract(const Duration(hours: 5))),
      'version': 2,
      'summaryOnly': false,
      'participants': [
        _member(id: 'u_student_1', name: '李云泽', departmentLead: true),
        _member(id: 'u_student_2', name: '苏晓月'),
        _member(id: 'u_student_3', name: '陈皓宇'),
        _member(id: 'u_student_4', name: '林嘉怡'),
      ],
      'tasks': tasks,
      'progress': {
        'validCount': validCount,
        'doneCount': doneCount,
        'rate': validCount == 0 ? null : doneCount / validCount,
      },
      'canClose': false,
      'closeBlockers': ['演示数据仅供浏览，写入操作已关闭'],
      'allowedActions': <String>[],
      'events': [
        {
          'id': 'e_demo_1',
          'projectId': projectId,
          'eventType': 'PROJECT_CREATED',
          'actor': _member(
            id: viewerId,
            name: '周明辉',
            role: 'TEACHER',
            organization: '',
            department: '实验室',
          ),
          'reason': '离线演示数据',
          'createdAt': project['createdAt'],
        },
      ],
    });
  }

  @override
  Future<TaskDetail> getTask(String taskId) async {
    final raw = _allTasks().firstWhere((task) => task['id'] == taskId);
    final projectId = raw['projectId'] as String;
    final project = projectId.isEmpty ? null : _projectMap(projectId);
    TaskMember? assignee;
    if ((raw['assigneeId'] as String).isNotEmpty) {
      assignee = TaskMember.fromJson(
        _member(
          id: raw['assigneeId'] as String,
          name: raw['assigneeName'] as String,
        ),
      );
    }
    return TaskDetail.fromJson({
      ...raw,
      'goal': '围绕校园开放日的互动展台完成分配到的准备工作。',
      'deliverable': '可验证的阶段成果与必要的说明文档。',
      'assignee': assignee == null
          ? null
          : {
              'id': assignee.id,
              'name': assignee.name,
              'role': assignee.role,
              'organization': assignee.organization,
              'department': assignee.department,
              'departmentLead': assignee.departmentLead,
            },
      'createdBy': _member(
        id: viewerId,
        name: '周明辉',
        role: 'TEACHER',
        organization: '',
        department: '实验室',
      ),
      'createdAt': _time(_now.subtract(const Duration(days: 9))),
      'updatedAt': _time(_now.subtract(const Duration(hours: 3))),
      'cancelReason': raw['status'] == 'CANCELED' ? '方案调整，演示数据已取消' : '',
      'projectClosed': project?['status'] == 'CLOSED',
      'viewerRole': 'MANAGER',
      'allowedActions': <String>[],
      'canApplyClaim': false,
      'canDecideClaims': false,
      'myClaim': null,
      'claims': <Map<String, dynamic>>[],
      'latestSubmission': raw['status'] == 'DONE'
          ? {
              'id': 's_demo_${raw['id']}',
              'taskId': taskId,
              'roundNo': 1,
              'submitterId': raw['assigneeId'],
              'submitterName': raw['assigneeName'],
              'summary': '已按交付要求完成并整理相关材料。',
              'link': '',
              'status': 'APPROVED',
              'submittedAt': raw['completedAt'],
              'reviewerId': viewerId,
              'reviewerName': '周明辉',
              'reviewComment': '通过，材料完整。',
              'reviewedAt': raw['completedAt'],
              'completedAt': raw['completedAt'],
            }
          : null,
      'submissions': <Map<String, dynamic>>[],
      'events': [
        {
          'id': 'e_demo_${raw['id']}',
          'taskId': taskId,
          'projectId': projectId,
          'eventType': 'TASK_CREATED',
          'actor': _member(
            id: viewerId,
            name: '周明辉',
            role: 'TEACHER',
            organization: '',
            department: '实验室',
          ),
          'toStatus': raw['status'],
          'reason': '离线演示数据',
          'createdAt': raw['dueAt'],
        },
      ],
    });
  }

  @override
  Future<TaskStatistics> getStatistics({
    required String department,
    required String taskFilter,
    String? projectId,
    DateTime? from,
    DateTime? to,
  }) async {
    final all = _allTasks();
    final filtered = all.where((task) {
      if (task['scope'] != department) return false;
      if (taskFilter != 'ALL' && task['projectId'] == '') return false;
      if (projectId != null &&
          projectId.isNotEmpty &&
          task['projectId'] != projectId) {
        return false;
      }
      final due = DateTime.tryParse(task['dueAt'] as String)?.toLocal();
      if (from != null && due != null && due.isBefore(from)) return false;
      if (to != null && due != null && !due.isBefore(to)) return false;
      return true;
    }).toList();
    final valid = filtered
        .where((task) => task['status'] != 'CANCELED')
        .toList();
    int count(String status) =>
        valid.where((task) => task['status'] == status).length;
    final inProgress = count('IN_PROGRESS') + count('RETURNED');
    final done = count('DONE');
    final project = projectId == null || projectId.isEmpty
        ? null
        : _projectMap(projectId);
    return TaskStatistics.fromJson({
      'department': department,
      'taskFilter': taskFilter,
      'projectId': projectId,
      'projectTitle': project?['title'],
      'from': from == null ? null : _time(from),
      'to': to == null ? null : _time(to),
      'generatedAt': _time(_now),
      'validCount': valid.length,
      'canceledCount': filtered.length - valid.length,
      'unassignedCount': count('UNASSIGNED'),
      'todoCount': count('TODO'),
      'inProgressCount': inProgress,
      'reviewCount': count('REVIEW'),
      'doneCount': done,
      'currentOverdueCount': valid
          .where((task) => task['currentOverdue'] == true)
          .length,
      'overdueDoneCount': valid
          .where((task) => task['overdueDone'] == true)
          .length,
      'completionRate': valid.isEmpty ? null : done / valid.length,
      'items': filtered,
    });
  }

  Never _readOnly() {
    throw UnsupportedError('离线演示仅供浏览，请在联网后登录并执行任务操作');
  }

  @override
  Future<TaskProjectDetail> createProject(NewProjectDraft draft) async =>
      _readOnly();

  @override
  Future<TaskProjectDetail> closeProject(
    String projectId,
    int expectedVersion,
  ) async => _readOnly();

  @override
  Future<TaskDetail> createProjectTask(
    String projectId,
    NewProjectTaskDraft draft,
  ) async => _readOnly();

  @override
  Future<TaskDetail> createStandaloneTask(NewStandaloneTaskDraft draft) async =>
      _readOnly();

  @override
  Future<TaskDetail> startTask(String taskId, int expectedVersion) async =>
      _readOnly();

  @override
  Future<TaskDetail> submitTask(
    String taskId,
    String summary,
    String link,
    int expectedVersion,
  ) async => _readOnly();

  @override
  Future<TaskDetail> reviewTask(
    String taskId,
    String decision,
    String comment,
    int expectedVersion,
  ) async => _readOnly();

  @override
  Future<TaskDetail> delayTask(
    String taskId,
    DateTime dueAt,
    String reason,
    int expectedVersion,
  ) async => _readOnly();

  @override
  Future<TaskDetail> transferTask(
    String taskId,
    String assigneeId,
    String reason,
    int expectedVersion,
  ) async => _readOnly();

  @override
  Future<TaskDetail> cancelTask(
    String taskId,
    String reason,
    int expectedVersion,
  ) async => _readOnly();

  @override
  Future<TaskDetail> reopenTask(
    String taskId,
    String reason,
    int expectedVersion,
  ) async => _readOnly();

  @override
  Future<TaskDetail> changeRequirement(
    String taskId,
    String reason,
    int expectedVersion,
  ) async => _readOnly();

  @override
  Future<TaskDetail> applyClaim(String taskId, String statement) async =>
      _readOnly();

  @override
  Future<TaskDetail> approveClaim(
    String taskId,
    String claimId,
    String? reason,
    int expectedVersion,
  ) async => _readOnly();

  @override
  Future<TaskDetail> rejectClaim(
    String taskId,
    String claimId,
    String reason,
    int expectedVersion,
  ) async => _readOnly();
}
