import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/core/network/api_exception.dart';
import 'package:icephone_mobile/data/models/task_models.dart';
import 'package:icephone_mobile/data/repositories/task_repository.dart';

/// 任务模块 ViewModel：统一管理工作台、项目/任务详情和统计面板的状态。
class TaskViewModel extends ChangeNotifier {
  TaskViewModel({required this.repository});

  final ITaskRepository repository;

  TaskWorkspace? _workspace;
  bool _workspaceLoading = false;
  String? _workspaceError;
  int _workspaceEpoch = 0;

  TaskProjectDetail? _project;
  String? _loadedProjectId;
  bool _projectLoading = false;
  String? _projectError;
  int _projectEpoch = 0;

  TaskDetail? _task;
  String? _loadedTaskId;
  bool _taskLoading = false;
  String? _taskError;
  int _taskEpoch = 0;

  TaskStatistics? _statistics;
  bool _statisticsLoading = false;
  String? _statisticsError;
  int _statisticsEpoch = 0;
  TaskMetric _selectedMetric = TaskMetric.all;

  bool _busy = false;
  String? _actionError;
  String? _actionMessage;
  bool _disposed = false;

  TaskWorkspace? get workspace => _workspace;
  bool get workspaceLoading => _workspaceLoading;
  String? get workspaceError => _workspaceError;

  TaskProjectDetail? get project => _project;
  bool get projectLoading => _projectLoading;
  String? get projectError => _projectError;
  String? get loadedProjectId => _loadedProjectId;

  TaskDetail? get task => _task;
  bool get taskLoading => _taskLoading;
  String? get taskError => _taskError;
  String? get loadedTaskId => _loadedTaskId;

  TaskStatistics? get statistics => _statistics;
  bool get statisticsLoading => _statisticsLoading;
  String? get statisticsError => _statisticsError;
  TaskMetric get selectedMetric => _selectedMetric;

  bool get busy => _busy;
  String? get actionError => _actionError;
  String? get actionMessage => _actionMessage;

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  String _errorText(Object error) {
    if (error is ApiException) {
      return error.message.isEmpty
          ? '请求失败（${error.code}），请稍后重试'
          : error.message;
    }
    if (error is FormatException) return '服务端数据格式异常，请稍后重试';
    return '网络异常，请检查连接后重试';
  }

  void clearActionFeedback() {
    if (_actionError == null && _actionMessage == null) return;
    _actionError = null;
    _actionMessage = null;
    _safeNotify();
  }

  void setMetric(TaskMetric metric) {
    if (_selectedMetric == metric) return;
    _selectedMetric = metric;
    _safeNotify();
  }

  Future<void> loadWorkspace({bool silent = false}) async {
    final epoch = ++_workspaceEpoch;
    _workspaceLoading = true;
    if (!silent) {
      _workspaceError = null;
      _safeNotify();
    } else {
      _safeNotify();
    }
    try {
      final data = await repository.getWorkspace();
      if (epoch != _workspaceEpoch) return;
      _workspace = data;
      _workspaceError = null;
    } catch (error) {
      if (epoch != _workspaceEpoch) return;
      _workspaceError = _errorText(error);
    } finally {
      if (epoch == _workspaceEpoch) {
        _workspaceLoading = false;
        _safeNotify();
      }
    }
  }

  Future<void> loadProject(String projectId, {bool silent = false}) async {
    final epoch = ++_projectEpoch;
    _loadedProjectId = projectId;
    if (_project?.id != projectId) _project = null;
    _projectLoading = true;
    _projectError = null;
    if (!silent) clearActionFeedback();
    _safeNotify();
    try {
      final data = await repository.getProject(projectId);
      if (epoch != _projectEpoch) return;
      _project = data;
      _projectError = null;
    } catch (error) {
      if (epoch != _projectEpoch) return;
      _projectError = _errorText(error);
    } finally {
      if (epoch == _projectEpoch) {
        _projectLoading = false;
        _safeNotify();
      }
    }
  }

  Future<void> loadTask(String taskId, {bool silent = false}) async {
    final epoch = ++_taskEpoch;
    _loadedTaskId = taskId;
    if (_task?.id != taskId) _task = null;
    _taskLoading = true;
    _taskError = null;
    if (!silent) clearActionFeedback();
    _safeNotify();
    try {
      final data = await repository.getTask(taskId);
      if (epoch != _taskEpoch) return;
      _task = data;
      _taskError = null;
    } catch (error) {
      if (epoch != _taskEpoch) return;
      _taskError = _errorText(error);
    } finally {
      if (epoch == _taskEpoch) {
        _taskLoading = false;
        _safeNotify();
      }
    }
  }

  Future<void> loadStatistics({
    required String department,
    required String taskFilter,
    String? projectId,
    DateTime? from,
    DateTime? to,
  }) async {
    final epoch = ++_statisticsEpoch;
    _statisticsLoading = true;
    _statisticsError = null;
    _selectedMetric = TaskMetric.all;
    _safeNotify();
    try {
      final data = await repository.getStatistics(
        department: department,
        taskFilter: taskFilter,
        projectId: projectId,
        from: from,
        to: to,
      );
      if (epoch != _statisticsEpoch) return;
      _statistics = data;
    } catch (error) {
      if (epoch != _statisticsEpoch) return;
      _statistics = null;
      _statisticsError = _errorText(error);
    } finally {
      if (epoch == _statisticsEpoch) {
        _statisticsLoading = false;
        _safeNotify();
      }
    }
  }

  Future<void> _refreshWorkspace() async {
    try {
      final data = await repository.getWorkspace();
      _workspace = data;
      _workspaceError = null;
      _safeNotify();
    } catch (_) {
      // 写操作已经成功，列表刷新失败不覆盖详情结果；用户可通过重试再同步。
    }
  }

  Future<bool> _performTaskAction(
    Future<TaskDetail> Function() action, {
    String? successMessage,
  }) async {
    if (_busy) return false;
    _busy = true;
    _actionError = null;
    _actionMessage = null;
    _safeNotify();
    try {
      final data = await action();
      _task = data;
      _loadedTaskId = data.id;
      _taskError = null;
      _actionMessage = successMessage;
      await _refreshWorkspace();
      return true;
    } catch (error) {
      _actionError = _errorText(error);
      return false;
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  Future<bool> _performProjectAction(
    Future<TaskProjectDetail> Function() action, {
    String? successMessage,
  }) async {
    if (_busy) return false;
    _busy = true;
    _actionError = null;
    _actionMessage = null;
    _safeNotify();
    try {
      final data = await action();
      _project = data;
      _loadedProjectId = data.id;
      _projectError = null;
      _actionMessage = successMessage;
      await _refreshWorkspace();
      return true;
    } catch (error) {
      _actionError = _errorText(error);
      return false;
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  Future<bool> createProject(NewProjectDraft draft) async {
    if (_busy) return false;
    _busy = true;
    _actionError = null;
    _actionMessage = null;
    _safeNotify();
    try {
      final data = await repository.createProject(draft);
      _project = data;
      _loadedProjectId = data.id;
      _projectError = null;
      _actionMessage = '项目已创建';
      await _refreshWorkspace();
      return true;
    } catch (error) {
      _actionError = _errorText(error);
      return false;
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  Future<bool> createProjectTask(
    String projectId,
    NewProjectTaskDraft draft,
  ) async {
    if (_busy) return false;
    _busy = true;
    _actionError = null;
    _actionMessage = null;
    _safeNotify();
    try {
      final data = await repository.createProjectTask(projectId, draft);
      _task = data;
      _loadedTaskId = data.id;
      _taskError = null;
      _actionMessage = '子任务已创建';
      await loadProject(projectId, silent: true);
      await _refreshWorkspace();
      return true;
    } catch (error) {
      _actionError = _errorText(error);
      return false;
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  Future<bool> createStandaloneTask(NewStandaloneTaskDraft draft) async {
    if (_busy) return false;
    _busy = true;
    _actionError = null;
    _actionMessage = null;
    _safeNotify();
    try {
      final data = await repository.createStandaloneTask(draft);
      _task = data;
      _loadedTaskId = data.id;
      _taskError = null;
      _actionMessage = '独立任务已创建';
      await _refreshWorkspace();
      return true;
    } catch (error) {
      _actionError = _errorText(error);
      return false;
    } finally {
      _busy = false;
      _safeNotify();
    }
  }

  Future<List<TaskCandidate>> loadCandidates({String? projectId}) async {
    try {
      return await repository.getCandidates(projectId: projectId);
    } catch (error) {
      throw ApiException(0, _errorText(error));
    }
  }

  Future<bool> closeProject(int expectedVersion) {
    final projectId = _project?.id ?? _loadedProjectId;
    if (projectId == null) return Future<bool>.value(false);
    return _performProjectAction(
      () => repository.closeProject(projectId, expectedVersion),
      successMessage: '项目已结项',
    );
  }

  Future<bool> startTask() {
    final current = _task;
    if (current == null) return Future<bool>.value(false);
    return _performTaskAction(
      () => repository.startTask(current.id, current.version),
      successMessage: '任务已开始执行',
    );
  }

  Future<bool> submitTask(String summary, String link) {
    final current = _task;
    if (current == null) return Future<bool>.value(false);
    return _performTaskAction(
      () => repository.submitTask(
        current.id,
        summary.trim(),
        link.trim(),
        current.version,
      ),
      successMessage: '成果已提交，等待负责人审核',
    );
  }

  Future<bool> reviewTask(String decision, String comment) {
    final current = _task;
    if (current == null) return Future<bool>.value(false);
    return _performTaskAction(
      () => repository.reviewTask(
        current.id,
        decision,
        comment.trim(),
        current.version,
      ),
      successMessage: decision == 'APPROVE' ? '审核通过，任务已完成' : '已退回修改',
    );
  }

  Future<bool> delayTask(DateTime dueAt, String reason) {
    final current = _task;
    if (current == null) return Future<bool>.value(false);
    return _performTaskAction(
      () => repository.delayTask(
        current.id,
        dueAt,
        reason.trim(),
        current.version,
      ),
      successMessage: '任务截止时间已更新',
    );
  }

  Future<bool> transferTask(String assigneeId, String reason) {
    final current = _task;
    if (current == null) return Future<bool>.value(false);
    return _performTaskAction(
      () => repository.transferTask(
        current.id,
        assigneeId,
        reason.trim(),
        current.version,
      ),
      successMessage: '任务已转派',
    );
  }

  Future<bool> cancelTask(String reason) {
    final current = _task;
    if (current == null) return Future<bool>.value(false);
    return _performTaskAction(
      () => repository.cancelTask(current.id, reason.trim(), current.version),
      successMessage: '任务已取消',
    );
  }

  Future<bool> reopenTask(String reason) {
    final current = _task;
    if (current == null) return Future<bool>.value(false);
    return _performTaskAction(
      () => repository.reopenTask(current.id, reason.trim(), current.version),
      successMessage: '子任务已重开，状态恢复为待执行',
    );
  }

  Future<bool> changeRequirement(String reason) {
    final current = _task;
    if (current == null) return Future<bool>.value(false);
    return _performTaskAction(
      () => repository.changeRequirement(
        current.id,
        reason.trim(),
        current.version,
      ),
      successMessage: '已将已取消的必需子任务调整为选做',
    );
  }

  Future<bool> applyClaim(String statement) {
    final current = _task;
    if (current == null) return Future<bool>.value(false);
    return _performTaskAction(
      () => repository.applyClaim(current.id, statement.trim()),
      successMessage: '认领申请已提交，等待负责人审批',
    );
  }

  Future<bool> approveClaim(TaskClaim claim, String? reason) {
    final current = _task;
    if (current == null) return Future<bool>.value(false);
    return _performTaskAction(
      () => repository.approveClaim(
        current.id,
        claim.id,
        reason?.trim(),
        current.version,
      ),
      successMessage: '已通过认领申请，任务进入待执行',
    );
  }

  Future<bool> rejectClaim(TaskClaim claim, String reason) {
    final current = _task;
    if (current == null) return Future<bool>.value(false);
    return _performTaskAction(
      () => repository.rejectClaim(
        current.id,
        claim.id,
        reason.trim(),
        current.version,
      ),
      successMessage: '已拒绝该认领申请',
    );
  }
}
