import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/task_models.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/task_repository.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/task_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/tasks/project_detail_view.dart';
import 'package:icephone_mobile/views/collaboration/tasks/task_create_dialogs.dart';
import 'package:icephone_mobile/views/collaboration/tasks/task_detail_view.dart';
import 'package:icephone_mobile/views/collaboration/tasks/task_statistics_view.dart';
import 'package:icephone_mobile/views/collaboration/tasks/widgets/task_summary_tile.dart';
import 'package:icephone_mobile/views/collaboration/tasks/widgets/task_widgets.dart';
import 'package:provider/provider.dart';

/// 任务工作台：展示当前用户有权查看的项目与独立任务，并按身份开放创建与统计入口。
class CollaborationTasksView extends StatefulWidget {
  const CollaborationTasksView({super.key});

  @override
  State<CollaborationTasksView> createState() => _CollaborationTasksViewState();
}

class _CollaborationTasksViewState extends State<CollaborationTasksView> {
  late final ITaskRepository _repository;
  late final TaskViewModel _vm;

  @override
  void initState() {
    super.initState();
    _repository = context.read<ITaskRepository>();
    _vm = TaskViewModel(repository: _repository);
    _vm.loadWorkspace();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await _vm.loadWorkspace(silent: _vm.workspace != null);
  }

  UserModel? get _currentUser => context.read<AuthViewModel>().currentUser;

  Future<void> _openProject(String projectId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ProjectDetailView(projectId: projectId, repository: _repository),
      ),
    );
    if (!mounted) return;
    await _vm.loadWorkspace(silent: true);
  }

  Future<void> _openTask(String taskId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TaskDetailView(taskId: taskId, repository: _repository),
      ),
    );
    if (!mounted) return;
    await _vm.loadWorkspace(silent: true);
  }

  Future<void> _openStatistics() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TaskStatisticsView(repository: _repository),
      ),
    );
  }

  Future<void> _createProject() async {
    final user = _currentUser;
    final ok = await showCreateProjectDialog(
      context,
      _vm,
      isTeacher: user?.role == UserRole.teacher,
      leadDepartment: user?.isDepartmentLead == true
          ? user?.organization
          : null,
    );
    if (!mounted) return;
    if (ok) {
      final message = _vm.actionMessage;
      if (message != null) showTaskSnackBar(context, message);
      _vm.clearActionFeedback();
      final createdId = _vm.project?.id;
      if (createdId != null) await _openProject(createdId);
    } else {
      _vm.clearActionFeedback();
    }
  }

  Future<void> _createStandaloneTask() async {
    final user = _currentUser;
    final ok = await showCreateStandaloneTaskDialog(
      context,
      _vm,
      isTeacher: user?.role == UserRole.teacher,
      leadDepartment: user?.isDepartmentLead == true
          ? user?.organization
          : null,
    );
    if (!mounted) return;
    if (ok) {
      final message = _vm.actionMessage;
      if (message != null) showTaskSnackBar(context, message);
      _vm.clearActionFeedback();
      final createdId = _vm.task?.id;
      if (createdId != null) await _openTask(createdId);
    } else {
      _vm.clearActionFeedback();
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthViewModel>().currentUser;
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final workspace = _vm.workspace;
        final roleText = user == null
            ? '成员'
            : user.role == UserRole.teacher
            ? '教师 · 任务与统计管理'
            : user.isDepartmentLead
            ? '${user.organization ?? ''}部门负责人'.trim()
            : '学生成员';
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
            children: [
              _WorkspaceHeader(
                roleText: roleText,
                workspace: workspace,
                canViewStatistics: workspace?.canViewStats == true,
                canCreateWork: workspace?.canCreateWork == true,
                busy: _vm.busy,
                onCreateProject: _createProject,
                onCreateStandaloneTask: _createStandaloneTask,
                onOpenStatistics: _openStatistics,
              ),
              if (_vm.workspaceError != null && workspace != null) ...[
                const SizedBox(height: 12),
                TaskInlineError(message: '刷新失败：${_vm.workspaceError}'),
              ],
              const SizedBox(height: 14),
              if (workspace == null)
                _vm.workspaceError != null
                    ? TaskErrorPane(
                        message: _vm.workspaceError!,
                        onRetry: _vm.loadWorkspace,
                      )
                    : const TaskLoadingPane(label: '正在同步项目与任务…')
              else ...[
                _SectionHeader(
                  title: '项目',
                  trailing: '${workspace.projects.length} 项',
                ),
                const SizedBox(height: 8),
                if (workspace.projects.isEmpty)
                  Card(
                    margin: EdgeInsets.zero,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    child: TaskEmptyState(
                      icon: Icons.folder_open_rounded,
                      title: '还没有可查看的项目',
                      description: workspace.canCreateWork
                          ? '点击上方「新建项目」，填写目标与交付要求后即可持续拆解子任务。'
                          : '负责人创建项目并纳入成员后，项目与任务会展示在这里。',
                    ),
                  )
                else
                  for (final project in workspace.projects) ...[
                    _ProjectCard(
                      project: project,
                      onTap: () => _openProject(project.id),
                    ),
                    const SizedBox(height: 8),
                  ],
                const SizedBox(height: 12),
                _SectionHeader(
                  title: '独立任务',
                  trailing: '${workspace.standaloneTasks.length} 项',
                ),
                const SizedBox(height: 8),
                if (workspace.standaloneTasks.isEmpty)
                  Card(
                    margin: EdgeInsets.zero,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant,
                      ),
                    ),
                    child: TaskEmptyState(
                      icon: Icons.checklist_rtl_rounded,
                      title: '暂无独立任务',
                      description: workspace.canCreateWork
                          ? '点击「新建独立任务」，指派一名成员并明确截止时间。'
                          : '负责人创建并指派任务后会展示在这里。',
                    ),
                  )
                else
                  for (final task in workspace.standaloneTasks) ...[
                    TaskSummaryTile(
                      task: task,
                      showProject: false,
                      onTap: () => _openTask(task.id),
                    ),
                    const SizedBox(height: 8),
                  ],
              ],
            ],
          ),
        );
      },
    );
  }
}

class _WorkspaceHeader extends StatelessWidget {
  const _WorkspaceHeader({
    required this.roleText,
    required this.workspace,
    required this.canViewStatistics,
    required this.canCreateWork,
    required this.busy,
    required this.onCreateProject,
    required this.onCreateStandaloneTask,
    required this.onOpenStatistics,
  });

  final String roleText;
  final TaskWorkspace? workspace;
  final bool canViewStatistics;
  final bool canCreateWork;
  final bool busy;
  final VoidCallback onCreateProject;
  final VoidCallback onCreateStandaloneTask;
  final VoidCallback onOpenStatistics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final subtitle = workspace == null
        ? roleText
        : '$roleText · ${workspace!.projects.length} 项目 · ${workspace!.standaloneTasks.length} 独立任务';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                '任务工作台',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.3,
                  color: colors.onSurface,
                ),
              ),
            ),
            if (canCreateWork)
              FilledButton.icon(
                onPressed: busy ? null : onCreateProject,
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  minimumSize: const Size(0, 34),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(Icons.add, size: 15),
                label: const Text('新建项目'),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 11.5,
                  color: colors.onSurfaceVariant,
                ),
              ),
            ),
            if (canViewStatistics)
              TextButton.icon(
                onPressed: onOpenStatistics,
                style: TextButton.styleFrom(
                  foregroundColor: colors.primary,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 28),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                icon: const Icon(Icons.query_stats_rounded, size: 15),
                label: const Text('统计'),
              ),
          ],
        ),
        if (canCreateWork) ...[
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: busy ? null : onCreateStandaloneTask,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                minimumSize: const Size(0, 32),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                side: BorderSide(color: colors.outlineVariant),
                textStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              icon: const Icon(Icons.add_task_rounded, size: 15),
              label: const Text('新建独立任务'),
            ),
          ),
        ],
      ],
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title, required this.trailing});

  final String title;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: colors.onSurface,
              ),
            ),
          ),
          Text(
            trailing,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectCard extends StatelessWidget {
  const _ProjectCard({required this.project, required this.onTap});

  final TaskProjectSummary project;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final relation = project.canManage
        ? '我负责'
        : project.isParticipant
        ? '我参与'
        : '可查看';
    final dateText = project.closed && project.closedAt != null
        ? '结项 ${formatTaskDateTime(project.closedAt, withYear: false)}'
        : '截止 ${formatTaskDateTime(project.dueAt, withYear: false)}';

    return Material(
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: project.closed
                      ? colors.surfaceContainerHighest
                      : colors.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.folder_outlined,
                  size: 18,
                  color: project.closed
                      ? colors.onSurfaceVariant
                      : colors.onPrimaryContainer,
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            project.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TaskStatusChip(
                          status: project.closed ? 'CLOSED' : 'OPEN',
                          compact: true,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${project.scope} · $relation · $dateText',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
