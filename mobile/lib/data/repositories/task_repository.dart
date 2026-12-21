import 'package:icephone_mobile/data/models/task_models.dart';

/// 任务模块仓储契约。视图只通过 TaskViewModel 调用它，不直接发起网络请求。
abstract class ITaskRepository {
  Future<TaskWorkspace> getWorkspace();

  Future<List<TaskCandidate>> getCandidates({String? projectId});

  Future<TaskProjectDetail> createProject(NewProjectDraft draft);

  Future<TaskProjectDetail> getProject(String projectId);

  Future<TaskProjectDetail> closeProject(String projectId, int expectedVersion);

  Future<TaskDetail> createProjectTask(
    String projectId,
    NewProjectTaskDraft draft,
  );

  Future<TaskDetail> createStandaloneTask(NewStandaloneTaskDraft draft);

  Future<TaskDetail> getTask(String taskId);

  Future<TaskDetail> startTask(String taskId, int expectedVersion);

  Future<TaskDetail> submitTask(
    String taskId,
    String summary,
    String link,
    int expectedVersion,
  );

  Future<TaskDetail> reviewTask(
    String taskId,
    String decision,
    String comment,
    int expectedVersion,
  );

  Future<TaskDetail> delayTask(
    String taskId,
    DateTime dueAt,
    String reason,
    int expectedVersion,
  );

  Future<TaskDetail> transferTask(
    String taskId,
    String assigneeId,
    String reason,
    int expectedVersion,
  );

  Future<TaskDetail> cancelTask(
    String taskId,
    String reason,
    int expectedVersion,
  );

  Future<TaskDetail> reopenTask(
    String taskId,
    String reason,
    int expectedVersion,
  );

  Future<TaskDetail> changeRequirement(
    String taskId,
    String reason,
    int expectedVersion,
  );

  Future<TaskDetail> applyClaim(String taskId, String statement);

  Future<TaskDetail> approveClaim(
    String taskId,
    String claimId,
    String? reason,
    int expectedVersion,
  );

  Future<TaskDetail> rejectClaim(
    String taskId,
    String claimId,
    String reason,
    int expectedVersion,
  );

  Future<TaskStatistics> getStatistics({
    required String department,
    required String taskFilter,
    String? projectId,
    DateTime? from,
    DateTime? to,
  });
}
