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
              _WorkspaceBanner(
                roleText: roleText,
                workspace: workspace,
                canViewStatistics: workspace?.canViewStats == true,
                onOpenStatistics: _openStatistics,
              ),
              if (workspace?.canCreateWork == true) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _vm.busy ? null : _createProject,
                      icon: const Icon(
                        Icons.create_new_folder_outlined,
                        size: 18,
                      ),
                      label: const Text('新建项目'),
                    ),
                    FilledButton.tonalIcon(
                      onPressed: _vm.busy ? null : _createStandaloneTask,
                      icon: const Icon(Icons.add_task_rounded, size: 18),
                      label: const Text('新建独立任务'),
                    ),
                  ],
                ),
              ],
              if (_vm.workspaceError != null && workspace != null) ...[
                const SizedBox(height: 12),
                TaskInlineError(message: '刷新失败：${_vm.workspaceError}'),
              ],
              const SizedBox(height: 16),
              if (workspace == null)
                _vm.workspaceError != null
                    ? TaskErrorPane(
                        message: _vm.workspaceError!,
                        onRetry: _vm.loadWorkspace,
                      )
                    : const TaskLoadingPane(label: '正在同步项目与任务…')
              else ...[
                _SectionHeader(
                  icon: Icons.folder_copy_outlined,
                  title: '项目',
                  subtitle: workspace.projects.isEmpty
                      ? '以项目为单位组织目标与交付'
                      : '${workspace.projects.length} 个项目 · 点击进入任务明细',
                ),
                const SizedBox(height: 8),
                if (workspace.projects.isEmpty)
                  Card(
                    margin: EdgeInsets.zero,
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
                    const SizedBox(height: 10),
                  ],
                const SizedBox(height: 8),
                _SectionHeader(
                  icon: Icons.task_alt_rounded,
                  title: '独立任务',
                  subtitle: workspace.standaloneTasks.isEmpty
                      ? '不属于项目的单项工作'
                      : '${workspace.standaloneTasks.length} 项 · 与项目子任务统一流转',
                ),
                const SizedBox(height: 8),
                if (workspace.standaloneTasks.isEmpty)
                  Card(
                    margin: EdgeInsets.zero,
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
                    const SizedBox(height: 10),
                  ],
              ],
            ],
          ),
        );
      },
    );
  }
}

class _WorkspaceBanner extends StatelessWidget {
  const _WorkspaceBanner({
    required this.roleText,
    required this.workspace,
    required this.canViewStatistics,
    required this.onOpenStatistics,
  });

  final String roleText;
  final TaskWorkspace? workspace;
  final bool canViewStatistics;
  final VoidCallback onOpenStatistics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = colors.onPrimary;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.primary,
            Color.lerp(colors.primary, colors.secondary, 0.40) ??
                colors.primary,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: foreground.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.account_tree_rounded,
                  color: foreground,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '任务工作台',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              if (canViewStatistics)
                TextButton.icon(
                  onPressed: onOpenStatistics,
                  style: TextButton.styleFrom(
                    foregroundColor: foreground,
                    backgroundColor: foreground.withValues(alpha: 0.12),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    visualDensity: VisualDensity.compact,
                  ),
                  icon: const Icon(Icons.query_stats_rounded, size: 16),
                  label: const Text('统计'),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 52, top: 4),
            child: Text(
              '目标明确 · 责任到人 · 过程可追溯',
              style: theme.textTheme.bodySmall?.copyWith(
                color: foreground.withValues(alpha: 0.84),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _BannerPill(icon: Icons.badge_outlined, label: roleText),
              if (workspace != null) ...[
                _BannerPill(
                  icon: Icons.folder_outlined,
                  label: '${workspace!.projects.length} 个项目',
                ),
                _BannerPill(
                  icon: Icons.task_outlined,
                  label: '${workspace!.standaloneTasks.length} 项独立任务',
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _BannerPill extends StatelessWidget {
  const _BannerPill({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = colors.onPrimary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: foreground.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: foreground, fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Row(
        children: [
          Icon(icon, size: 20, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  subtitle,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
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
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        TaskMetaChip(
                          label: project.scope,
                          icon: Icons.apartment_rounded,
                          emphasized: true,
                        ),
                        TaskMetaChip(
                          label: relation,
                          icon: Icons.person_outline_rounded,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  TaskStatusChip(
                    status: project.closed ? 'CLOSED' : 'OPEN',
                    compact: true,
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 22,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                project.title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.3,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.event_outlined,
                        size: 14,
                        color: colors.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          project.closed && project.closedAt != null
                              ? '结项于 ${formatTaskDateTime(project.closedAt, withYear: false)}'
                              : '截止 ${formatTaskDateTime(project.dueAt, withYear: false)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '查看项目与子任务',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
