import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/task_models.dart';
import 'package:icephone_mobile/data/repositories/task_repository.dart';
import 'package:icephone_mobile/viewmodels/task_viewmodel.dart';

import 'task_action_dialogs.dart';
import 'task_create_dialogs.dart';
import 'task_detail_view.dart';
import 'widgets/task_event_timeline.dart';
import 'widgets/task_summary_tile.dart';
import 'widgets/task_widgets.dart';

/// 项目详情：目标与交付、项目进度、成员、子任务及负责人结项入口。
class ProjectDetailView extends StatefulWidget {
  const ProjectDetailView({
    super.key,
    required this.projectId,
    required this.repository,
  });

  final String projectId;
  final ITaskRepository repository;

  @override
  State<ProjectDetailView> createState() => _ProjectDetailViewState();
}

class _ProjectDetailViewState extends State<ProjectDetailView> {
  late final TaskViewModel _vm;

  @override
  void initState() {
    super.initState();
    _vm = TaskViewModel(repository: widget.repository);
    _vm.loadProject(widget.projectId);
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await _vm.loadProject(widget.projectId, silent: _vm.project != null);
  }

  Future<void> _openTask(String taskId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            TaskDetailView(taskId: taskId, repository: widget.repository),
      ),
    );
    if (!mounted) return;
    await _vm.loadProject(widget.projectId, silent: true);
  }

  Future<void> _addSubtask() async {
    final project = _vm.project;
    if (project == null) return;
    final ok = await showCreateProjectTaskDialog(context, _vm, project);
    if (!mounted) return;
    if (ok) {
      final message = _vm.actionMessage ?? '子任务已创建';
      final createdId = _vm.task?.id;
      _vm.clearActionFeedback();
      showTaskSnackBar(context, message);
      if (createdId != null) await _openTask(createdId);
    } else {
      _vm.clearActionFeedback();
    }
  }

  Future<void> _closeProject() async {
    final ok = await showCloseProjectDialog(context, _vm);
    if (!mounted) return;
    if (ok) {
      final message = _vm.actionMessage ?? '项目已结项';
      _vm.clearActionFeedback();
      showTaskSnackBar(context, message);
    } else {
      _vm.clearActionFeedback();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('项目详情'),
        actions: [
          IconButton(
            tooltip: '刷新项目',
            onPressed: _vm.projectLoading ? null : _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          final project = _vm.project;
          if (project == null) {
            if (_vm.projectError != null && !_vm.projectLoading) {
              return TaskErrorPane(
                message: _vm.projectError!,
                onRetry: () => _vm.loadProject(widget.projectId),
              );
            }
            return const TaskLoadingPane(label: '正在加载项目详情…');
          }
          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
              children: [
                if (_vm.projectLoading)
                  const LinearProgressIndicator(minHeight: 2),
                if (_vm.projectError != null) ...[
                  TaskInlineError(message: '刷新失败：${_vm.projectError}'),
                  const SizedBox(height: 10),
                ],
                _ProjectHero(project: project),
                const SizedBox(height: 12),
                TaskPanel(
                  title: '项目目标与交付',
                  subtitle: project.closed
                      ? '项目已结项，信息已归档保留'
                      : '明确目标、交付要求与截止时间，便于逐项拆解落实',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TaskInfoLine(label: '项目目标', value: project.goal),
                      TaskInfoLine(label: '交付要求', value: project.deliverable),
                      TaskInfoLine(
                        label: '截止时间',
                        value: formatTaskDateTime(project.dueAt),
                      ),
                      TaskInfoLine(
                        label: '项目负责人',
                        value: project.createdBy?.name ?? '未记录',
                      ),
                      TaskInfoLine(
                        label: '创建时间',
                        value: formatTaskDateTime(project.createdAt),
                      ),
                      if (project.closed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 0),
                          child: TaskInfoLine(
                            label: '结项时间',
                            value: formatTaskDateTime(project.closedAt),
                          ),
                        ),
                    ],
                  ),
                ),
                if (project.summaryOnly) ...[
                  const SizedBox(height: 12),
                  const TaskPanel(
                    child: TaskEmptyState(
                      icon: Icons.visibility_outlined,
                      title: '当前为项目概览视图',
                      description:
                          '你暂时只能查看项目的基本信息。纳入项目成员或由负责人授权后，可查看子任务、成员与动态明细。',
                    ),
                  ),
                ] else ...[
                  if (project.progress != null) ...[
                    const SizedBox(height: 12),
                    TaskPanel(
                      title: '项目完成进度',
                      subtitle: '已取消的子任务不计入有效事项与完成率',
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TaskProgressIndicator(progress: project.progress!),
                          if (project.progress!.rate == null) ...[
                            const SizedBox(height: 8),
                            Text(
                              '暂无纳入统计的有效子任务，完成率不适用。',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (project.canManage && !project.closed) ...[
                    const SizedBox(height: 12),
                    _ProjectActions(
                      project: project,
                      busy: _vm.busy,
                      onAddTask: _addSubtask,
                      onClose: _closeProject,
                    ),
                  ],
                  const SizedBox(height: 12),
                  TaskPanel(
                    title: '项目成员',
                    subtitle: '${project.participants.length} 位成员参与项目协作',
                    child: project.participants.isEmpty
                        ? Text(
                            '暂无项目成员',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          )
                        : Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final member in project.participants)
                                TaskMetaChip(
                                  label: '${member.name} · ${member.roleLabel}',
                                  icon: Icons.person_outline_rounded,
                                ),
                            ],
                          ),
                  ),
                  const SizedBox(height: 12),
                  TaskPanel(
                    title: '子任务',
                    subtitle: project.tasks.isEmpty
                        ? '项目尚未拆解子任务'
                        : '共 ${project.tasks.length} 项 · 点击查看详情并推进执行与审核',
                    child: project.tasks.isEmpty
                        ? const TaskEmptyState(
                            icon: Icons.checklist_rounded,
                            title: '还没有子任务',
                            description: '负责人可以新增子任务，明确主责人、截止时间，以及是否为结项必需事项。',
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              for (
                                var index = 0;
                                index < project.tasks.length;
                                index++
                              ) ...[
                                if (index > 0) const SizedBox(height: 10),
                                TaskSummaryTile(
                                  task: project.tasks[index],
                                  showProject: false,
                                  showRequirement: true,
                                  onTap: () =>
                                      _openTask(project.tasks[index].id),
                                ),
                              ],
                            ],
                          ),
                  ),
                  if (project.events.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    TaskPanel(
                      title: '项目动态',
                      subtitle: '${project.events.length} 条变更记录 · 保留原因与关键值',
                      child: TaskEventTimeline(events: project.events),
                    ),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ProjectHero extends StatelessWidget {
  const _ProjectHero({required this.project});

  final TaskProjectDetail project;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = colors.onPrimaryContainer;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.primaryContainer,
            Color.lerp(
                  colors.primaryContainer,
                  colors.secondaryContainer,
                  0.55,
                ) ??
                colors.primaryContainer,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TaskMetaChip(
                label: project.scope,
                icon: Icons.apartment_rounded,
                emphasized: true,
              ),
              TaskStatusChip(status: project.closed ? 'CLOSED' : 'OPEN'),
              if (project.closed)
                const Icon(Icons.lock_outline_rounded, size: 16),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            project.title,
            style: theme.textTheme.titleLarge?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w800,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 6,
            children: [
              _HeroFact(
                icon: Icons.event_outlined,
                text:
                    '截止 ${formatTaskDateTime(project.dueAt, withYear: false)}',
                color: foreground,
              ),
              _HeroFact(
                icon: Icons.groups_2_outlined,
                text: '${project.participants.length} 位成员',
                color: foreground,
              ),
              _HeroFact(
                icon: Icons.flag_outlined,
                text: project.closed ? '已确认结项' : '执行中 / 待结项',
                color: foreground,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroFact extends StatelessWidget {
  const _HeroFact({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: color.withValues(alpha: 0.82)),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: color.withValues(alpha: 0.88),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _ProjectActions extends StatelessWidget {
  const _ProjectActions({
    required this.project,
    required this.busy,
    required this.onAddTask,
    required this.onClose,
  });

  final TaskProjectDetail project;
  final bool busy;
  final VoidCallback onAddTask;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final canClose = project.can('CLOSE_PROJECT') && project.canClose;
    return TaskPanel(
      title: '负责人操作',
      subtitle: '子任务可按需要并行推进，不必等所有分派结束才开始执行',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              FilledButton.tonalIcon(
                onPressed: busy || !project.can('ADD_TASK') ? null : onAddTask,
                icon: const Icon(Icons.add_task_rounded, size: 18),
                label: const Text('新增子任务'),
              ),
              OutlinedButton.icon(
                onPressed: busy || !canClose ? null : onClose,
                icon: const Icon(Icons.verified_outlined, size: 18),
                label: const Text('确认结项'),
              ),
            ],
          ),
          if (project.closeBlockers.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colors.tertiaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.rule_rounded,
                        size: 18,
                        color: colors.onTertiaryContainer,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          '暂不能结项，请先处理：',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: colors.onTertiaryContainer,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final blocker in project.closeBlockers)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Container(
                              width: 4,
                              height: 4,
                              decoration: BoxDecoration(
                                color: colors.onTertiaryContainer,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              blocker,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colors.onTertiaryContainer,
                                height: 1.4,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
