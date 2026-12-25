/// 实验室协作任务模块的数据实体。字段与后端 `/api/tasks` 的 JSON 视图一一对应。
library;

Map<String, dynamic> _jsonMap(dynamic value) {
  if (value is Map) return Map<String, dynamic>.from(value);
  return <String, dynamic>{};
}

List<Map<String, dynamic>> _jsonList(dynamic value) {
  if (value is! List) return const <Map<String, dynamic>>[];
  return value.whereType<Map>().map(Map<String, dynamic>.from).toList();
}

String _text(dynamic value) => value?.toString() ?? '';

int _integer(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(_text(value)) ?? 0;
}

double? _decimal(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

bool _flag(dynamic value) => value == true;

DateTime? _dateTime(dynamic value) {
  if (value == null) return null;
  final text = value.toString();
  if (text.isEmpty) return null;
  return DateTime.tryParse(text)?.toLocal();
}

/// 后端使用组织本地时间（Asia/Shanghai 的 LocalDateTime），请求不能带设备时区偏移。
/// 若传入的是 UTC 时间则转为东八区；日期选择器产生的本地时间保持墙钟数值不变。
String formatTaskApiTime(DateTime value) {
  final wall = value.isUtc
      ? value.add(const Duration(hours: 8))
      : value.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  return '${wall.year.toString().padLeft(4, '0')}-${two(wall.month)}-'
      '${two(wall.day)}T${two(wall.hour)}:${two(wall.minute)}:${two(wall.second)}';
}

String formatTaskDateTime(DateTime? value, {bool withYear = true}) {
  if (value == null) return '未设置';
  final local = value.toLocal();
  String two(int number) => number.toString().padLeft(2, '0');
  final date = '${two(local.month)}-${two(local.day)}';
  final time = '${two(local.hour)}:${two(local.minute)}';
  return withYear ? '${local.year}-$date $time' : '$date $time';
}

String formatTaskPercent(double? rate) {
  if (rate == null) return '—';
  final percent = rate * 100;
  final text = percent == percent.roundToDouble()
      ? percent.toStringAsFixed(0)
      : percent.toStringAsFixed(1);
  return '$text%';
}

class TaskMember {
  const TaskMember({
    required this.id,
    required this.name,
    required this.role,
    required this.organization,
    required this.department,
    required this.departmentLead,
  });

  final String id;
  final String name;
  final String role;
  final String organization;
  final String department;
  final bool departmentLead;

  bool get isTeacher => role.toUpperCase() == 'TEACHER';

  String get roleLabel {
    if (departmentLead) return '部门负责人';
    return isTeacher ? '教师' : '学生';
  }

  factory TaskMember.fromJson(Map<String, dynamic> json) => TaskMember(
    id: _text(json['id']),
    name: _text(json['name']),
    role: _text(json['role']),
    organization: _text(json['organization']),
    department: _text(json['department']),
    departmentLead: _flag(json['departmentLead']),
  );
}

class TaskCandidate {
  const TaskCandidate({
    required this.member,
    required this.inProject,
    required this.willJoinProject,
  });

  final TaskMember member;
  final bool inProject;
  final bool willJoinProject;

  factory TaskCandidate.fromJson(Map<String, dynamic> json) => TaskCandidate(
    member: TaskMember.fromJson(_jsonMap(json['member'])),
    inProject: _flag(json['inProject']),
    willJoinProject: _flag(json['willJoinProject']),
  );
}

class TaskProgress {
  const TaskProgress({
    required this.validCount,
    required this.doneCount,
    required this.rate,
  });

  final int validCount;
  final int doneCount;
  final double? rate;

  factory TaskProgress.fromJson(Map<String, dynamic> json) => TaskProgress(
    validCount: _integer(json['validCount']),
    doneCount: _integer(json['doneCount']),
    rate: _decimal(json['rate']),
  );
}

class TaskProjectSummary {
  const TaskProjectSummary({
    required this.id,
    required this.title,
    required this.scope,
    required this.status,
    required this.closed,
    required this.closedAt,
    required this.dueAt,
    required this.createdAt,
    required this.canManage,
    required this.isParticipant,
  });

  final String id;
  final String title;
  final String scope;
  final String status;
  final bool closed;
  final DateTime? closedAt;
  final DateTime? dueAt;
  final DateTime? createdAt;
  final bool canManage;
  final bool isParticipant;

  factory TaskProjectSummary.fromJson(Map<String, dynamic> json) =>
      TaskProjectSummary(
        id: _text(json['id']),
        title: _text(json['title']),
        scope: _text(json['scope']),
        status: _text(json['status']),
        closed: _flag(json['closed']),
        closedAt: _dateTime(json['closedAt']),
        dueAt: _dateTime(json['dueAt']),
        createdAt: _dateTime(json['createdAt']),
        canManage: _flag(json['canManage']),
        isParticipant: _flag(json['isParticipant']),
      );
}

class TaskSummary {
  const TaskSummary({
    required this.id,
    required this.title,
    required this.projectId,
    required this.projectTitle,
    required this.scope,
    required this.status,
    required this.assignmentMode,
    required this.dueAt,
    required this.assigneeId,
    required this.assigneeName,
    required this.assigneeDepartment,
    required this.requiredForClose,
    required this.completedAt,
    required this.canceledAt,
    required this.version,
    required this.currentOverdue,
    required this.overdueDone,
    required this.myClaimStatus,
  });

  final String id;
  final String title;
  final String projectId;
  final String projectTitle;
  final String scope;
  final String status;
  final String assignmentMode;
  final DateTime? dueAt;
  final String assigneeId;
  final String assigneeName;
  final String assigneeDepartment;
  final bool requiredForClose;
  final DateTime? completedAt;
  final DateTime? canceledAt;
  final int version;
  final bool currentOverdue;
  final bool overdueDone;
  final String? myClaimStatus;

  bool get isProjectTask => projectId.isNotEmpty;

  bool get isOpenForClaim =>
      isProjectTask &&
      assignmentMode == 'CLAIM' &&
      status == 'UNASSIGNED' &&
      assigneeId.isEmpty;

  bool get hasAppliedClaim =>
      myClaimStatus != null && myClaimStatus!.isNotEmpty;

  factory TaskSummary.fromJson(Map<String, dynamic> json) => TaskSummary(
    id: _text(json['id']),
    title: _text(json['title']),
    projectId: _text(json['projectId']),
    projectTitle: _text(json['projectTitle']),
    scope: _text(json['scope']),
    status: _text(json['status']),
    assignmentMode: _text(json['assignmentMode']),
    dueAt: _dateTime(json['dueAt']),
    assigneeId: _text(json['assigneeId']),
    assigneeName: _text(json['assigneeName']),
    assigneeDepartment: _text(json['assigneeDepartment']),
    requiredForClose: _flag(json['requiredForClose']),
    completedAt: _dateTime(json['completedAt']),
    canceledAt: _dateTime(json['canceledAt']),
    version: _integer(json['version']),
    currentOverdue: _flag(json['currentOverdue']),
    overdueDone: _flag(json['overdueDone']),
    myClaimStatus: json['myClaimStatus'] == null
        ? null
        : _text(json['myClaimStatus']),
  );
}

class TaskEvent {
  const TaskEvent({
    required this.id,
    required this.taskId,
    required this.projectId,
    required this.eventType,
    required this.actor,
    required this.fromStatus,
    required this.toStatus,
    required this.fromValue,
    required this.toValue,
    required this.reason,
    required this.createdAt,
  });

  final String id;
  final String? taskId;
  final String? projectId;
  final String eventType;
  final TaskMember? actor;
  final String? fromStatus;
  final String? toStatus;
  final String? fromValue;
  final String? toValue;
  final String? reason;
  final DateTime? createdAt;

  String get label {
    const labels = <String, String>{
      'PROJECT_CREATED': '创建项目',
      'PROJECT_MEMBER_ADDED': '项目成员变更',
      'PROJECT_CLOSED': '确认项目结项',
      'TASK_CREATED': '创建任务',
      'TASK_STARTED': '开始执行',
      'TASK_SUBMITTED': '提交成果',
      'TASK_APPROVED': '审核通过',
      'TASK_RETURNED': '退回修改',
      'TASK_DELAYED': '延期',
      'TASK_TRANSFERRED': '转派',
      'TASK_CANCELED': '取消任务',
      'TASK_AUTO_CANCELED': '结项时自动取消选做任务',
      'TASK_REOPENED': '重开子任务',
      'TASK_REQUIREMENT_CHANGED': '调整为选做',
      'TASK_ASSIGNED': '指派执行人',
      'CLAIM_APPLIED': '申请认领',
      'CLAIM_APPROVED': '通过认领',
      'CLAIM_REJECTED': '拒绝认领',
      'CLAIM_CLOSED': '关闭认领申请',
    };
    return labels[eventType] ?? eventType;
  }

  factory TaskEvent.fromJson(Map<String, dynamic> json) => TaskEvent(
    id: _text(json['id']),
    taskId: json['taskId']?.toString(),
    projectId: json['projectId']?.toString(),
    eventType: _text(json['eventType']),
    actor: json['actor'] == null
        ? null
        : TaskMember.fromJson(_jsonMap(json['actor'])),
    fromStatus: json['fromStatus']?.toString(),
    toStatus: json['toStatus']?.toString(),
    fromValue: json['fromValue']?.toString(),
    toValue: json['toValue']?.toString(),
    reason: json['reason']?.toString(),
    createdAt: _dateTime(json['createdAt']),
  );
}

class TaskSubmission {
  const TaskSubmission({
    required this.id,
    required this.taskId,
    required this.roundNo,
    required this.submitterId,
    required this.submitterName,
    required this.summary,
    required this.link,
    required this.status,
    required this.submittedAt,
    required this.reviewerId,
    required this.reviewerName,
    required this.reviewComment,
    required this.reviewedAt,
    required this.completedAt,
  });

  final String id;
  final String taskId;
  final int roundNo;
  final String submitterId;
  final String submitterName;
  final String summary;
  final String link;
  final String status;
  final DateTime? submittedAt;
  final String reviewerId;
  final String reviewerName;
  final String reviewComment;
  final DateTime? reviewedAt;
  final DateTime? completedAt;

  factory TaskSubmission.fromJson(Map<String, dynamic> json) => TaskSubmission(
    id: _text(json['id']),
    taskId: _text(json['taskId']),
    roundNo: _integer(json['roundNo']),
    submitterId: _text(json['submitterId']),
    submitterName: _text(json['submitterName']),
    summary: _text(json['summary']),
    link: _text(json['link']),
    status: _text(json['status']),
    submittedAt: _dateTime(json['submittedAt']),
    reviewerId: _text(json['reviewerId']),
    reviewerName: _text(json['reviewerName']),
    reviewComment: _text(json['reviewComment']),
    reviewedAt: _dateTime(json['reviewedAt']),
    completedAt: _dateTime(json['completedAt']),
  );
}

class TaskClaim {
  const TaskClaim({
    required this.id,
    required this.taskId,
    required this.applicant,
    required this.status,
    required this.statement,
    required this.appliedAt,
    required this.decidedBy,
    required this.decidedAt,
    required this.decisionReason,
    required this.canDecide,
  });

  final String id;
  final String taskId;
  final TaskMember? applicant;
  final String status;
  final String statement;
  final DateTime? appliedAt;
  final TaskMember? decidedBy;
  final DateTime? decidedAt;
  final String decisionReason;
  final bool canDecide;

  factory TaskClaim.fromJson(Map<String, dynamic> json) => TaskClaim(
    id: _text(json['id']),
    taskId: _text(json['taskId']),
    applicant: json['applicant'] == null
        ? null
        : TaskMember.fromJson(_jsonMap(json['applicant'])),
    status: _text(json['status']),
    statement: _text(json['statement']),
    appliedAt: _dateTime(json['appliedAt']),
    decidedBy: json['decidedBy'] == null
        ? null
        : TaskMember.fromJson(_jsonMap(json['decidedBy'])),
    decidedAt: _dateTime(json['decidedAt']),
    decisionReason: _text(json['decisionReason']),
    canDecide: _flag(json['canDecide']),
  );
}

class TaskProjectDetail {
  const TaskProjectDetail({
    required this.id,
    required this.title,
    required this.scope,
    required this.status,
    required this.closed,
    required this.closedAt,
    required this.dueAt,
    required this.goal,
    required this.deliverable,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    required this.version,
    required this.canManage,
    required this.isParticipant,
    required this.summaryOnly,
    required this.participants,
    required this.tasks,
    required this.progress,
    required this.canClose,
    required this.closeBlockers,
    required this.allowedActions,
    required this.events,
  });

  final String id;
  final String title;
  final String scope;
  final String status;
  final bool closed;
  final DateTime? closedAt;
  final DateTime? dueAt;
  final String goal;
  final String deliverable;
  final TaskMember? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final int version;
  final bool canManage;
  final bool isParticipant;
  final bool summaryOnly;
  final List<TaskMember> participants;
  final List<TaskSummary> tasks;
  final TaskProgress? progress;
  final bool canClose;
  final List<String> closeBlockers;
  final List<String> allowedActions;
  final List<TaskEvent> events;

  bool can(String action) => allowedActions.contains(action);

  factory TaskProjectDetail.fromJson(Map<String, dynamic> json) =>
      TaskProjectDetail(
        id: _text(json['id']),
        title: _text(json['title']),
        scope: _text(json['scope']),
        status: _text(json['status']),
        closed: _flag(json['closed']),
        closedAt: _dateTime(json['closedAt']),
        dueAt: _dateTime(json['dueAt']),
        goal: _text(json['goal']),
        deliverable: _text(json['deliverable']),
        createdBy: json['createdBy'] == null
            ? null
            : TaskMember.fromJson(_jsonMap(json['createdBy'])),
        createdAt: _dateTime(json['createdAt']),
        updatedAt: _dateTime(json['updatedAt']),
        version: _integer(json['version']),
        canManage: _flag(json['canManage']),
        isParticipant: _flag(json['isParticipant']),
        summaryOnly: _flag(json['summaryOnly']),
        participants: _jsonList(json['participants'])
            .map(TaskMember.fromJson)
            .toList(),
        tasks: _jsonList(json['tasks']).map(TaskSummary.fromJson).toList(),
        progress: json['progress'] == null
            ? null
            : TaskProgress.fromJson(_jsonMap(json['progress'])),
        canClose: _flag(json['canClose']),
        closeBlockers: (json['closeBlockers'] as List? ?? const [])
            .map((item) => item.toString())
            .toList(),
        allowedActions: (json['allowedActions'] as List? ?? const [])
            .map((item) => item.toString())
            .toList(),
        events: _jsonList(json['events']).map(TaskEvent.fromJson).toList(),
      );
}

class TaskDetail {
  const TaskDetail({
    required this.id,
    required this.title,
    required this.projectId,
    required this.projectTitle,
    required this.scope,
    required this.status,
    required this.assignmentMode,
    required this.goal,
    required this.deliverable,
    required this.dueAt,
    required this.requiredForClose,
    required this.assignee,
    required this.createdBy,
    required this.createdAt,
    required this.updatedAt,
    required this.completedAt,
    required this.canceledAt,
    required this.cancelReason,
    required this.version,
    required this.projectClosed,
    required this.currentOverdue,
    required this.overdueDone,
    required this.viewerRole,
    required this.allowedActions,
    required this.canApplyClaim,
    required this.canDecideClaims,
    required this.myClaim,
    required this.claims,
    required this.latestSubmission,
    required this.submissions,
    required this.events,
  });

  final String id;
  final String title;
  final String projectId;
  final String projectTitle;
  final String scope;
  final String status;
  final String assignmentMode;
  final String goal;
  final String deliverable;
  final DateTime? dueAt;
  final bool requiredForClose;
  final TaskMember? assignee;
  final TaskMember? createdBy;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? completedAt;
  final DateTime? canceledAt;
  final String cancelReason;
  final int version;
  final bool projectClosed;
  final bool currentOverdue;
  final bool overdueDone;
  final String? viewerRole;
  final List<String> allowedActions;
  final bool canApplyClaim;
  final bool canDecideClaims;
  final TaskClaim? myClaim;
  final List<TaskClaim> claims;
  final TaskSubmission? latestSubmission;
  final List<TaskSubmission> submissions;
  final List<TaskEvent> events;

  bool can(String action) => allowedActions.contains(action);

  bool get isProjectTask => projectId.isNotEmpty;

  bool get isOpenForClaim =>
      isProjectTask &&
      !projectClosed &&
      assignmentMode == 'CLAIM' &&
      status == 'UNASSIGNED' &&
      assignee == null;

  factory TaskDetail.fromJson(Map<String, dynamic> json) => TaskDetail(
    id: _text(json['id']),
    title: _text(json['title']),
    projectId: _text(json['projectId']),
    projectTitle: _text(json['projectTitle']),
    scope: _text(json['scope']),
    status: _text(json['status']),
    assignmentMode: _text(json['assignmentMode']),
    goal: _text(json['goal']),
    deliverable: _text(json['deliverable']),
    dueAt: _dateTime(json['dueAt']),
    requiredForClose: _flag(json['requiredForClose']),
    assignee: json['assignee'] == null
        ? null
        : TaskMember.fromJson(_jsonMap(json['assignee'])),
    createdBy: json['createdBy'] == null
        ? null
        : TaskMember.fromJson(_jsonMap(json['createdBy'])),
    createdAt: _dateTime(json['createdAt']),
    updatedAt: _dateTime(json['updatedAt']),
    completedAt: _dateTime(json['completedAt']),
    canceledAt: _dateTime(json['canceledAt']),
    cancelReason: _text(json['cancelReason']),
    version: _integer(json['version']),
    projectClosed: _flag(json['projectClosed']),
    currentOverdue: _flag(json['currentOverdue']),
    overdueDone: _flag(json['overdueDone']),
    viewerRole: json['viewerRole']?.toString(),
    allowedActions: (json['allowedActions'] as List? ?? const [])
        .map((item) => item.toString())
        .toList(),
    canApplyClaim: _flag(json['canApplyClaim']),
    canDecideClaims: _flag(json['canDecideClaims']),
    myClaim: json['myClaim'] == null
        ? null
        : TaskClaim.fromJson(_jsonMap(json['myClaim'])),
    claims: _jsonList(json['claims']).map(TaskClaim.fromJson).toList(),
    latestSubmission: json['latestSubmission'] == null
        ? null
        : TaskSubmission.fromJson(_jsonMap(json['latestSubmission'])),
    submissions: _jsonList(json['submissions'])
        .map(TaskSubmission.fromJson)
        .toList(),
    events: _jsonList(json['events']).map(TaskEvent.fromJson).toList(),
  );
}

class TaskWorkspace {
  const TaskWorkspace({
    required this.serverNow,
    required this.canViewStats,
    required this.canCreateWork,
    required this.projects,
    required this.standaloneTasks,
  });

  final DateTime? serverNow;
  final bool canViewStats;
  final bool canCreateWork;
  final List<TaskProjectSummary> projects;
  final List<TaskSummary> standaloneTasks;

  factory TaskWorkspace.fromJson(Map<String, dynamic> json) => TaskWorkspace(
    serverNow: _dateTime(json['serverNow']),
    canViewStats: _flag(json['canViewStats']),
    canCreateWork: _flag(json['canCreateWork']),
    projects: _jsonList(json['projects'])
        .map(TaskProjectSummary.fromJson)
        .toList(),
    standaloneTasks: _jsonList(json['standaloneTasks'])
        .map(TaskSummary.fromJson)
        .toList(),
  );
}

class TaskStatistics {
  const TaskStatistics({
    required this.department,
    required this.taskFilter,
    required this.projectId,
    required this.projectTitle,
    required this.from,
    required this.to,
    required this.generatedAt,
    required this.validCount,
    required this.canceledCount,
    required this.unassignedCount,
    required this.todoCount,
    required this.inProgressCount,
    required this.reviewCount,
    required this.doneCount,
    required this.currentOverdueCount,
    required this.overdueDoneCount,
    required this.completionRate,
    required this.items,
  });

  final String department;
  final String taskFilter;
  final String? projectId;
  final String? projectTitle;
  final DateTime? from;
  final DateTime? to;
  final DateTime? generatedAt;
  final int validCount;
  final int canceledCount;
  final int unassignedCount;
  final int todoCount;
  final int inProgressCount;
  final int reviewCount;
  final int doneCount;
  final int currentOverdueCount;
  final int overdueDoneCount;
  final double? completionRate;
  final List<TaskSummary> items;

  factory TaskStatistics.fromJson(Map<String, dynamic> json) => TaskStatistics(
    department: _text(json['department']),
    taskFilter: _text(json['taskFilter']),
    projectId: json['projectId']?.toString(),
    projectTitle: json['projectTitle']?.toString(),
    from: _dateTime(json['from']),
    to: _dateTime(json['to']),
    generatedAt: _dateTime(json['generatedAt']),
    validCount: _integer(json['validCount']),
    canceledCount: _integer(json['canceledCount']),
    unassignedCount: _integer(json['unassignedCount']),
    todoCount: _integer(json['todoCount']),
    inProgressCount: _integer(json['inProgressCount']),
    reviewCount: _integer(json['reviewCount']),
    doneCount: _integer(json['doneCount']),
    currentOverdueCount: _integer(json['currentOverdueCount']),
    overdueDoneCount: _integer(json['overdueDoneCount']),
    completionRate: _decimal(json['completionRate']),
    items: _jsonList(json['items']).map(TaskSummary.fromJson).toList(),
  );
}

enum TaskMetric {
  all('全部'),
  unassigned('待分派'),
  todo('待执行'),
  doing('进行中'),
  review('待审核'),
  done('已完成'),
  overdue('当前逾期'),
  lateDone('逾期完成');

  const TaskMetric(this.label);
  final String label;

  int count(TaskStatistics statistics) {
    switch (this) {
      case TaskMetric.all:
        return statistics.validCount;
      case TaskMetric.unassigned:
        return statistics.unassignedCount;
      case TaskMetric.todo:
        return statistics.todoCount;
      case TaskMetric.doing:
        return statistics.inProgressCount;
      case TaskMetric.review:
        return statistics.reviewCount;
      case TaskMetric.done:
        return statistics.doneCount;
      case TaskMetric.overdue:
        return statistics.currentOverdueCount;
      case TaskMetric.lateDone:
        return statistics.overdueDoneCount;
    }
  }

  List<TaskSummary> filter(List<TaskSummary> items) {
    switch (this) {
      case TaskMetric.all:
        return items;
      case TaskMetric.unassigned:
        return items.where((item) => item.status == 'UNASSIGNED').toList();
      case TaskMetric.todo:
        return items.where((item) => item.status == 'TODO').toList();
      case TaskMetric.doing:
        return items
            .where(
              (item) =>
                  item.status == 'IN_PROGRESS' || item.status == 'RETURNED',
            )
            .toList();
      case TaskMetric.review:
        return items.where((item) => item.status == 'REVIEW').toList();
      case TaskMetric.done:
        return items.where((item) => item.status == 'DONE').toList();
      case TaskMetric.overdue:
        return items.where((item) => item.currentOverdue).toList();
      case TaskMetric.lateDone:
        return items.where((item) => item.overdueDone).toList();
    }
  }
}

String taskStatusLabel(String status) {
  const labels = <String, String>{
    'UNASSIGNED': '待分派',
    'TODO': '待执行',
    'IN_PROGRESS': '进行中',
    'REVIEW': '待审核',
    'RETURNED': '已退回',
    'DONE': '已完成',
    'CANCELED': '已取消',
    'CLOSED': '已结项',
    'OPEN': '未结项',
    'PENDING': '待处理',
    'APPROVED': '已通过',
    'REJECTED': '已拒绝',
  };
  return labels[status] ?? status;
}

String taskClaimStatusLabel(String? status) {
  if (status == null || status.isEmpty) return '未申请';
  const labels = <String, String>{
    'PENDING': '待审批',
    'APPROVED': '已通过',
    'REJECTED': '已拒绝',
    'CLOSED': '已关闭',
  };
  return labels[status] ?? status;
}

class NewProjectDraft {
  NewProjectDraft({
    required this.title,
    required this.goal,
    required this.deliverable,
    required this.scope,
    required this.dueAt,
    required this.participantIds,
    required this.requestId,
  });

  final String title;
  final String goal;
  final String deliverable;
  final String scope;
  final DateTime dueAt;
  final List<String> participantIds;
  final String requestId;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'title': title.trim(),
    'goal': goal.trim(),
    'deliverable': deliverable.trim(),
    'scope': scope,
    'dueAt': formatTaskApiTime(dueAt),
    'participantIds': participantIds,
    'requestId': requestId,
  };
}

class NewProjectTaskDraft {
  NewProjectTaskDraft({
    required this.title,
    required this.goal,
    required this.deliverable,
    required this.dueAt,
    required this.assignmentMode,
    required this.assigneeId,
    required this.requiredForClose,
    required this.requestId,
  });

  final String title;
  final String goal;
  final String deliverable;
  final DateTime dueAt;
  final String assignmentMode;
  final String? assigneeId;
  final bool requiredForClose;
  final String requestId;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'title': title.trim(),
    'goal': goal.trim(),
    'deliverable': deliverable.trim(),
    'dueAt': formatTaskApiTime(dueAt),
    'assignmentMode': assignmentMode,
    if (assignmentMode == 'ASSIGN') 'assigneeId': assigneeId,
    'requiredForClose': requiredForClose,
    'requestId': requestId,
  };
}

class NewStandaloneTaskDraft {
  NewStandaloneTaskDraft({
    required this.title,
    required this.goal,
    required this.deliverable,
    required this.dueAt,
    required this.scope,
    required this.assigneeId,
    required this.requestId,
  });

  final String title;
  final String goal;
  final String deliverable;
  final DateTime dueAt;
  final String scope;
  final String assigneeId;
  final String requestId;

  Map<String, dynamic> toJson() => <String, dynamic>{
    'title': title.trim(),
    'goal': goal.trim(),
    'deliverable': deliverable.trim(),
    'scope': scope,
    'dueAt': formatTaskApiTime(dueAt),
    'assigneeId': assigneeId,
    'requestId': requestId,
  };
}
