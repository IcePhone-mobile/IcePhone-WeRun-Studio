import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/data/models/task_models.dart';
import 'package:icephone_mobile/data/repositories/task_repository.dart';

class HttpTaskRepository implements ITaskRepository {
  HttpTaskRepository({ApiClient? apiClient})
    : _apiClient = apiClient ?? ApiClient.instance;

  final ApiClient _apiClient;

  Map<String, dynamic> _object(dynamic value) =>
      Map<String, dynamic>.from(value as Map);

  List<TaskCandidate> _candidates(dynamic value) => (value as List? ?? const [])
      .map(
        (item) =>
            TaskCandidate.fromJson(Map<String, dynamic>.from(item as Map)),
      )
      .toList();

  @override
  Future<TaskWorkspace> getWorkspace() async {
    final data = await _apiClient.get('/api/tasks/workspace');
    return TaskWorkspace.fromJson(_object(data));
  }

  @override
  Future<List<TaskCandidate>> getCandidates({String? projectId}) async {
    final data = await _apiClient.get(
      '/api/tasks/candidates',
      queryParams: projectId == null || projectId.isEmpty
          ? null
          : <String, dynamic>{'projectId': projectId},
    );
    return _candidates(data);
  }

  @override
  Future<TaskProjectDetail> createProject(NewProjectDraft draft) async {
    final data = await _apiClient.post(
      '/api/tasks/projects',
      body: draft.toJson(),
    );
    return TaskProjectDetail.fromJson(_object(data));
  }

  @override
  Future<TaskProjectDetail> getProject(String projectId) async {
    final data = await _apiClient.get('/api/tasks/projects/$projectId');
    return TaskProjectDetail.fromJson(_object(data));
  }

  @override
  Future<TaskProjectDetail> closeProject(
    String projectId,
    int expectedVersion,
  ) async {
    final data = await _apiClient.post(
      '/api/tasks/projects/$projectId/close',
      body: <String, dynamic>{'expectedVersion': expectedVersion},
    );
    return TaskProjectDetail.fromJson(_object(data));
  }

  @override
  Future<TaskDetail> createProjectTask(
    String projectId,
    NewProjectTaskDraft draft,
  ) async {
    final data = await _apiClient.post(
      '/api/tasks/projects/$projectId/tasks',
      body: draft.toJson(),
    );
    return TaskDetail.fromJson(_object(data));
  }

  @override
  Future<TaskDetail> createStandaloneTask(NewStandaloneTaskDraft draft) async {
    final data = await _apiClient.post(
      '/api/tasks/standalone',
      body: draft.toJson(),
    );
    return TaskDetail.fromJson(_object(data));
  }

  @override
  Future<TaskDetail> getTask(String taskId) async {
    final data = await _apiClient.get('/api/tasks/$taskId');
    return TaskDetail.fromJson(_object(data));
  }

  @override
  Future<TaskDetail> startTask(String taskId, int expectedVersion) async {
    final data = await _apiClient.post(
      '/api/tasks/$taskId/start',
      body: <String, dynamic>{'expectedVersion': expectedVersion},
    );
    return TaskDetail.fromJson(_object(data));
  }

  @override
  Future<TaskDetail> submitTask(
    String taskId,
    String summary,
    String link,
    int expectedVersion,
  ) async {
    final data = await _apiClient.post(
      '/api/tasks/$taskId/submit',
      body: <String, dynamic>{
        'summary': summary,
        'link': link,
        'expectedVersion': expectedVersion,
      },
    );
    return TaskDetail.fromJson(_object(data));
  }

  @override
  Future<TaskDetail> reviewTask(
    String taskId,
    String decision,
    String comment,
    int expectedVersion,
  ) async {
    final data = await _apiClient.post(
      '/api/tasks/$taskId/review',
      body: <String, dynamic>{
        'decision': decision,
        'comment': comment,
        'expectedVersion': expectedVersion,
      },
    );
    return TaskDetail.fromJson(_object(data));
  }

  @override
  Future<TaskDetail> delayTask(
    String taskId,
    DateTime dueAt,
    String reason,
    int expectedVersion,
  ) async {
    final data = await _apiClient.post(
      '/api/tasks/$taskId/delay',
      body: <String, dynamic>{
        'dueAt': formatTaskApiTime(dueAt),
        'reason': reason,
        'expectedVersion': expectedVersion,
      },
    );
    return TaskDetail.fromJson(_object(data));
  }

  @override
  Future<TaskDetail> transferTask(
    String taskId,
    String assigneeId,
    String reason,
    int expectedVersion,
  ) async {
    final data = await _apiClient.post(
      '/api/tasks/$taskId/transfer',
      body: <String, dynamic>{
        'assigneeId': assigneeId,
        'reason': reason,
        'expectedVersion': expectedVersion,
      },
    );
    return TaskDetail.fromJson(_object(data));
  }

  @override
  Future<TaskDetail> cancelTask(
    String taskId,
    String reason,
    int expectedVersion,
  ) async {
    final data = await _apiClient.post(
      '/api/tasks/$taskId/cancel',
      body: <String, dynamic>{
        'reason': reason,
        'expectedVersion': expectedVersion,
      },
    );
    return TaskDetail.fromJson(_object(data));
  }

  @override
  Future<TaskDetail> reopenTask(
    String taskId,
    String reason,
    int expectedVersion,
  ) async {
    final data = await _apiClient.post(
      '/api/tasks/$taskId/reopen',
      body: <String, dynamic>{
        'reason': reason,
        'expectedVersion': expectedVersion,
      },
    );
    return TaskDetail.fromJson(_object(data));
  }

  @override
  Future<TaskDetail> changeRequirement(
    String taskId,
    String reason,
    int expectedVersion,
  ) async {
    final data = await _apiClient.post(
      '/api/tasks/$taskId/requirement',
      body: <String, dynamic>{
        'reason': reason,
        'expectedVersion': expectedVersion,
      },
    );
    return TaskDetail.fromJson(_object(data));
  }

  @override
  Future<TaskDetail> applyClaim(String taskId, String statement) async {
    final data = await _apiClient.post(
      '/api/tasks/$taskId/claims',
      body: <String, dynamic>{'statement': statement},
    );
    return TaskDetail.fromJson(_object(data));
  }

  @override
  Future<TaskDetail> approveClaim(
    String taskId,
    String claimId,
    String? reason,
    int expectedVersion,
  ) async {
    final data = await _apiClient.post(
      '/api/tasks/$taskId/claims/$claimId/approve',
      body: <String, dynamic>{
        if (reason != null && reason.trim().isNotEmpty) 'reason': reason,
        'expectedVersion': expectedVersion,
      },
    );
    return TaskDetail.fromJson(_object(data));
  }

  @override
  Future<TaskDetail> rejectClaim(
    String taskId,
    String claimId,
    String reason,
    int expectedVersion,
  ) async {
    final data = await _apiClient.post(
      '/api/tasks/$taskId/claims/$claimId/reject',
      body: <String, dynamic>{
        'reason': reason,
        'expectedVersion': expectedVersion,
      },
    );
    return TaskDetail.fromJson(_object(data));
  }

  @override
  Future<TaskStatistics> getStatistics({
    required String department,
    required String taskFilter,
    String? projectId,
    DateTime? from,
    DateTime? to,
  }) async {
    final data = await _apiClient.get(
      '/api/tasks/statistics',
      queryParams: <String, dynamic>{
        'department': department,
        'taskFilter': taskFilter,
        if (projectId != null && projectId.isNotEmpty) 'projectId': projectId,
        if (from != null) 'from': formatTaskApiTime(from),
        if (to != null) 'to': formatTaskApiTime(to),
      },
    );
    return TaskStatistics.fromJson(_object(data));
  }
}
