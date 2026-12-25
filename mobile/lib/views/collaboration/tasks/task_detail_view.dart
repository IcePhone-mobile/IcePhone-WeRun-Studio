import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/task_models.dart';
import 'package:icephone_mobile/data/repositories/task_repository.dart';
import 'package:icephone_mobile/viewmodels/task_viewmodel.dart';

import 'project_detail_view.dart';
import 'task_action_dialogs.dart';
import 'widgets/task_event_timeline.dart';
import 'widgets/task_widgets.dart';

/// 子任务/独立任务详情：按后端下发的 allowedActions 展示可执行操作。
class TaskDetailView extends StatefulWidget {
  const TaskDetailView({
    super.key,
    required this.taskId,
    required this.repository,
  });

  final String taskId;
  final ITaskRepository repository;

  @override
  State<TaskDetailView> createState() => _TaskDetailViewState();
}

class _TaskDetailViewState extends State<TaskDetailView> {
  late final TaskViewModel _vm;

  @override
  void initState() {
    super.initState();
    _vm = TaskViewModel(repository: widget.repository);
    _vm.loadTask(widget.taskId);
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await _vm.loadTask(widget.taskId, silent: _vm.task != null);
  }

  void _showSuccess() {
    final message = _vm.actionMessage;
    if (message != null) showTaskSnackBar(context, message);
    _vm.clearActionFeedback();
  }

  Future<void> _runSimple(Future<bool> Function() action) async {
    if (_vm.busy) return;
    final ok = await action();
    if (!mounted) return;
    if (ok) {
      _showSuccess();
    } else {
      final message = _vm.actionError;
      if (message != null) {
        showTaskSnackBar(context, message, isError: true);
      }
      _vm.clearActionFeedback();
    }
  }

  Future<void> _runDialog(Future<bool> Function() dialog) async {
    if (_vm.busy) return;
    final ok = await dialog();
    if (!mounted) return;
    if (ok) {
      _showSuccess();
    } else {
      _vm.clearActionFeedback();
    }
  }

  Future<void> _openProject(String projectId) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProjectDetailView(
          projectId: projectId,
          repository: widget.repository,
        ),
      ),
    );
    if (!mounted) return;
    await _vm.loadTask(widget.taskId, silent: true);
  }

  Future<void> _approveClaim(TaskClaim claim) async {
    await _runDialog(() => showApproveClaimDialog(context, _vm, claim));
  }

  Future<void> _rejectClaim(TaskClaim claim) async {
    await _runDialog(() => showRejectClaimDialog(context, _vm, claim));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final task = _vm.task;
        return Scaffold(
          appBar: AppBar(
            title: const Text('任务详情'),
            actions: [
              IconButton(
                tooltip: '刷新任务',
                onPressed: _vm.taskLoading ? null : _refresh,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: _buildBody(context, task),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context, TaskDetail? task) {
    if (task == null) {
      if (_vm.taskError != null && !_vm.taskLoading) {
        return TaskErrorPane(
          message: _vm.taskError!,
          onRetry: () => _vm.loadTask(widget.taskId),
        );
      }
      return const TaskLoadingPane(label: '正在加载任务详情…');
    }

    final actionKeys = <String>{
      'START',
      'SUBMIT',
      'REVIEW',
      'DELAY',
      'TRANSFER',
      'CANCEL',
      'REOPEN',
      'CHANGE_REQUIREMENT',
    };
    final hasAction = actionKeys.any(task.can);
    final showClaims =
        task.assignmentMode == 'CLAIM' ||
        task.canApplyClaim ||
        task.myClaim != null ||
        task.canDecideClaims ||
        task.claims.isNotEmpty;
    final latest = task.latestSubmission;
    final submissions = task.submissions.isNotEmpty
        ? task.submissions
        : (latest == null
              ? const <TaskSubmission>[]
              : <TaskSubmission>[latest]);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          if (_vm.taskLoading) const LinearProgressIndicator(minHeight: 2),
          if (_vm.taskError != null) ...[
            TaskInlineError(message: '刷新失败：${_vm.taskError}'),
            const SizedBox(height: 10),
          ],
          _TaskHero(task: task),
          if (task.projectClosed) ...[
            const SizedBox(height: 10),
            const _TaskNotice(
              icon: Icons.lock_outline_rounded,
              message: '所属项目已确认结项，任务仅可查阅，不再接受新的流转操作。',
            ),
          ],
          const SizedBox(height: 12),
          _TaskInfoPanel(task: task, onOpenProject: _openProject),
          if (hasAction) ...[
            const SizedBox(height: 12),
            _TaskActionPanel(
              task: task,
              busy: _vm.busy,
              onStart: () => _runSimple(_vm.startTask),
              onSubmit: () =>
                  _runDialog(() => showSubmitTaskDialog(context, _vm)),
              onApprove: () => _runDialog(
                () => showReviewTaskDialog(context, _vm, approve: true),
              ),
              onReturn: () => _runDialog(
                () => showReviewTaskDialog(context, _vm, approve: false),
              ),
              onDelay: () =>
                  _runDialog(() => showDelayTaskDialog(context, _vm)),
              onTransfer: () {
                final current = _vm.task;
                if (current != null) {
                  _runDialog(
                    () => showTransferTaskDialog(context, _vm, current),
                  );
                }
              },
              onCancel: () =>
                  _runDialog(() => showCancelTaskDialog(context, _vm)),
              onReopen: () =>
                  _runDialog(() => showReopenTaskDialog(context, _vm)),
              onChangeRequirement: () =>
                  _runDialog(() => showChangeRequirementDialog(context, _vm)),
            ),
          ],
          if (showClaims) ...[
            const SizedBox(height: 12),
            _buildClaimPanel(context, task),
          ],
          if (submissions.isNotEmpty) ...[
            const SizedBox(height: 12),
            TaskPanel(
              title: '成果提交与审核',
              subtitle: submissions.length > 1
                  ? '共 ${submissions.length} 轮提交 · 历史轮次与退回意见完整保留'
                  : '提交成果后由负责人审核；退回修改后可再次提交',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < submissions.length; index++) ...[
                    if (index > 0) const SizedBox(height: 10),
                    _SubmissionCard(
                      submission: submissions[index],
                      isLatest:
                          latest != null && submissions[index].id == latest.id,
                    ),
                  ],
                ],
              ),
            ),
          ],
          if (task.events.isNotEmpty) ...[
            const SizedBox(height: 12),
            TaskPanel(
              title: '流转记录',
              subtitle: '${task.events.length} 条记录 · 操作人、原因与关键值均留痕',
              child: TaskEventTimeline(events: task.events),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildClaimPanel(BuildContext context, TaskDetail task) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final myClaim = task.myClaim;
    final claims = task.claims;
    return TaskPanel(
      title: '任务认领',
      subtitle: task.assignmentMode == 'CLAIM'
          ? '公开认领需负责人审批；通过后任务将指派给申请人并进入待执行'
          : '该任务由负责人直接指派主责人',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (task.canApplyClaim) ...[
            FilledButton.tonalIcon(
              onPressed: _vm.busy
                  ? null
                  : () => _runDialog(() => showApplyClaimDialog(context, _vm)),
              icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
              label: const Text('申请认领'),
            ),
            const SizedBox(height: 8),
            Text(
              '提交申请不会立即改变任务状态或执行人，需等待负责人审批。每人每项任务仅可申请一次。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ] else if (myClaim != null && !task.canDecideClaims) ...[
            _ClaimStatusSummary(claim: myClaim),
          ] else if (task.isOpenForClaim && task.assignmentMode == 'CLAIM') ...[
            Text(
              '任务正在等待负责人确定主责人。仅项目成员可提交认领申请，且每人每项任务只有一次申请机会。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ] else if (task.assignmentMode == 'CLAIM' &&
              task.status != 'UNASSIGNED') ...[
            Text(
              '任务已确定执行人并进入后续流程，不再接受新的认领申请。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
          if (task.canDecideClaims ||
              claims.any((claim) => claim.canDecide) ||
              (task.viewerRole == 'MANAGER' && claims.isNotEmpty)) ...[
            if (task.canApplyClaim || myClaim != null)
              const SizedBox(height: 12),
            Text(
              '认领申请（${claims.length}）',
              style: theme.textTheme.labelLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            if (claims.isEmpty)
              Text(
                '暂无成员提交认领申请。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              )
            else
              for (var index = 0; index < claims.length; index++) ...[
                if (index > 0) const SizedBox(height: 8),
                _ClaimCard(
                  claim: claims[index],
                  busy: _vm.busy,
                  onApprove: () => _approveClaim(claims[index]),
                  onReject: () => _rejectClaim(claims[index]),
                ),
              ],
          ],
        ],
      ),
    );
  }
}

class _TaskHero extends StatelessWidget {
  const _TaskHero({required this.task});

  final TaskDetail task;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = colors.onPrimary;
    final assignee = task.assignee?.name ?? '待分派';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.primary,
            Color.lerp(colors.primary, colors.secondary, 0.42) ??
                colors.primary,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              _HeroPill(
                label: taskStatusLabel(task.status),
                foreground: foreground,
                icon: Icons.timelapse_rounded,
              ),
              _HeroPill(
                label: task.scope,
                foreground: foreground,
                icon: Icons.apartment_rounded,
              ),
              if (task.isProjectTask)
                _HeroPill(
                  label: task.requiredForClose ? '必需子任务' : '选做子任务',
                  foreground: foreground,
                  icon: task.requiredForClose
                      ? Icons.priority_high_rounded
                      : Icons.remove_circle_outline_rounded,
                ),
              if (task.currentOverdue)
                _HeroPill(
                  label: '当前逾期',
                  foreground: foreground,
                  icon: Icons.warning_amber_rounded,
                ),
              if (task.overdueDone)
                _HeroPill(
                  label: '逾期完成',
                  foreground: foreground,
                  icon: Icons.history_toggle_off_rounded,
                ),
            ],
          ),
          const SizedBox(height: 11),
          Text(
            task.title,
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
                text: '截止 ${formatTaskDateTime(task.dueAt)}',
                color: foreground,
              ),
              _HeroFact(
                icon: Icons.person_outline_rounded,
                text: '执行人 $assignee',
                color: foreground,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroPill extends StatelessWidget {
  const _HeroPill({
    required this.label,
    required this.foreground,
    required this.icon,
  });

  final String label;
  final Color foreground;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: foreground.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: foreground),
          const SizedBox(width: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: foreground, fontWeight: FontWeight.w700),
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
        Icon(icon, size: 15, color: color.withValues(alpha: 0.86)),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: color.withValues(alpha: 0.9),
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _TaskNotice extends StatelessWidget {
  const _TaskNotice({required this.icon, required this.message});

  final IconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.tertiaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: colors.onTertiaryContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onTertiaryContainer,
                fontWeight: FontWeight.w600,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskInfoPanel extends StatelessWidget {
  const _TaskInfoPanel({required this.task, required this.onOpenProject});

  final TaskDetail task;
  final Future<void> Function(String projectId) onOpenProject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return TaskPanel(
      title: '任务内容',
      subtitle: task.isProjectTask ? '所属项目 · ${task.projectTitle}' : '独立任务',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TaskInfoLine(label: '任务目标', value: task.goal),
          TaskInfoLine(label: '交付要求', value: task.deliverable),
          TaskInfoLine(
            label: '主责人',
            value: task.assignee == null
                ? '待分派'
                : '${task.assignee!.name} · ${task.assignee!.roleLabel}',
          ),
          TaskInfoLine(
            label: '责任方式',
            value: task.requiredForClose
                ? (task.isProjectTask ? '必需子任务（未完成会阻止项目结项）' : '必需任务')
                : (task.isProjectTask ? '选做子任务' : '独立任务'),
          ),
          TaskInfoLine(
            label: '截止时间',
            value: formatTaskDateTime(task.dueAt),
            valueColor: task.currentOverdue ? colors.error : null,
          ),
          TaskInfoLine(label: '创建人', value: task.createdBy?.name ?? '未记录'),
          TaskInfoLine(
            label: '创建时间',
            value: formatTaskDateTime(task.createdAt),
          ),
          if (task.updatedAt != null)
            TaskInfoLine(
              label: '最近更新',
              value: formatTaskDateTime(task.updatedAt),
            ),
          if (task.completedAt != null)
            TaskInfoLine(
              label: '完成时间',
              value: formatTaskDateTime(task.completedAt),
              valueColor: task.overdueDone ? colors.tertiary : null,
            ),
          if (task.canceledAt != null)
            TaskInfoLine(
              label: '取消时间',
              value: formatTaskDateTime(task.canceledAt),
            ),
          if (task.cancelReason.isNotEmpty)
            TaskInfoLine(
              label: '取消原因',
              value: task.cancelReason,
              valueColor: colors.error,
            ),
          if (task.isProjectTask) ...[
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: () => onOpenProject(task.projectId),
                icon: const Icon(Icons.folder_open_rounded, size: 18),
                label: const Text('查看所属项目'),
              ),
            ),
          ],
          if (task.currentOverdue) ...[
            const SizedBox(height: 4),
            Text(
              '该任务当前仍未完成且已超过截止时间，请尽快跟进处理。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.error,
                fontWeight: FontWeight.w600,
              ),
            ),
          ] else if (task.overdueDone) ...[
            const SizedBox(height: 4),
            Text(
              '该任务在超过截止时间后才完成，已单独记录为「逾期完成」。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.tertiary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _TaskActionPanel extends StatelessWidget {
  const _TaskActionPanel({
    required this.task,
    required this.busy,
    required this.onStart,
    required this.onSubmit,
    required this.onApprove,
    required this.onReturn,
    required this.onDelay,
    required this.onTransfer,
    required this.onCancel,
    required this.onReopen,
    required this.onChangeRequirement,
  });

  final TaskDetail task;
  final bool busy;
  final VoidCallback onStart;
  final VoidCallback onSubmit;
  final VoidCallback onApprove;
  final VoidCallback onReturn;
  final VoidCallback onDelay;
  final VoidCallback onTransfer;
  final VoidCallback onCancel;
  final VoidCallback onReopen;
  final VoidCallback onChangeRequirement;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dangerStyle = OutlinedButton.styleFrom(
      foregroundColor: colors.error,
      side: BorderSide(color: colors.error.withValues(alpha: 0.55)),
    );
    final hasReview = task.can('REVIEW');
    final hasDanger = task.can('CANCEL') || task.can('REOPEN');
    return TaskPanel(
      title: '下一步操作',
      subtitle: '按当前角色与任务状态展示；所有变更都会记录到流转历史',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: [
              if (task.can('START'))
                FilledButton.icon(
                  onPressed: busy ? null : onStart,
                  icon: const Icon(Icons.play_arrow_rounded, size: 19),
                  label: const Text('开始执行'),
                ),
              if (task.can('SUBMIT'))
                FilledButton.icon(
                  onPressed: busy ? null : onSubmit,
                  icon: const Icon(Icons.upload_file_rounded, size: 18),
                  label: const Text('提交成果'),
                ),
              if (hasReview) ...[
                FilledButton.icon(
                  onPressed: busy ? null : onApprove,
                  icon: const Icon(
                    Icons.check_circle_outline_rounded,
                    size: 18,
                  ),
                  label: const Text('审核通过'),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : onReturn,
                  icon: const Icon(Icons.undo_rounded, size: 18),
                  label: const Text('退回修改'),
                ),
              ],
              if (task.can('DELAY'))
                OutlinedButton.icon(
                  onPressed: busy ? null : onDelay,
                  icon: const Icon(Icons.more_time_rounded, size: 18),
                  label: const Text('延期'),
                ),
              if (task.can('TRANSFER'))
                OutlinedButton.icon(
                  onPressed: busy ? null : onTransfer,
                  icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                  label: const Text('转派'),
                ),
              if (task.can('REOPEN'))
                OutlinedButton.icon(
                  onPressed: busy ? null : onReopen,
                  style: dangerStyle,
                  icon: const Icon(Icons.restart_alt_rounded, size: 18),
                  label: const Text('重开子任务'),
                ),
              if (task.can('CHANGE_REQUIREMENT'))
                OutlinedButton.icon(
                  onPressed: busy ? null : onChangeRequirement,
                  icon: const Icon(Icons.tune_rounded, size: 18),
                  label: const Text('调整为选做'),
                ),
              if (task.can('CANCEL'))
                OutlinedButton.icon(
                  onPressed: busy ? null : onCancel,
                  style: dangerStyle,
                  icon: const Icon(Icons.cancel_outlined, size: 18),
                  label: const Text('取消任务'),
                ),
            ],
          ),
          if (task.can('CANCEL') || task.can('CHANGE_REQUIREMENT')) ...[
            const SizedBox(height: 10),
            Text(
              task.can('CHANGE_REQUIREMENT')
                  ? '这项必需子任务已取消，会阻止项目结项；确认不再需要它时，可调整为选做以解除阻断（任务仍保持已取消，不会恢复执行）。'
                  : '取消后任务不再流转，不计入有效子任务和完成率；尚未调整的必需子任务被取消后会阻止项目结项。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: hasDanger ? colors.error : colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ClaimStatusSummary extends StatelessWidget {
  const _ClaimStatusSummary({required this.claim});

  final TaskClaim claim;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final pending = claim.status == 'PENDING';
    final approved = claim.status == 'APPROVED';
    final rejected = claim.status == 'REJECTED';
    final label = taskClaimStatusLabel(claim.status);
    final background = pending
        ? colors.secondaryContainer
        : approved
        ? colors.tertiaryContainer
        : rejected
        ? colors.errorContainer
        : colors.surfaceContainerHighest;
    final foreground = pending
        ? colors.onSecondaryContainer
        : approved
        ? colors.onTertiaryContainer
        : rejected
        ? colors.onErrorContainer
        : colors.onSurfaceVariant;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '我的认领申请',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  label,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          if (claim.statement.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '申请说明：${claim.statement}',
              style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
            ),
          ],
          if (claim.decidedAt != null) ...[
            const SizedBox(height: 4),
            Text(
              '审批时间：${formatTaskDateTime(claim.decidedAt)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          if (claim.decisionReason.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              claim.status == 'REJECTED'
                  ? '拒绝原因：${claim.decisionReason}'
                  : '审批说明：${claim.decisionReason}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: claim.status == 'REJECTED'
                    ? colors.error
                    : colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
          if (pending) ...[
            const SizedBox(height: 6),
            Text(
              '申请正在等待负责人审批，审批结果会在这里同步。',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ClaimCard extends StatelessWidget {
  const _ClaimCard({
    required this.claim,
    required this.busy,
    required this.onApprove,
    required this.onReject,
  });

  final TaskClaim claim;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final applicant = claim.applicant;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colors.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 5,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                applicant?.name ?? '申请人',
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (applicant != null)
                TaskMetaChip(
                  label: applicant.roleLabel,
                  icon: Icons.badge_outlined,
                ),
              TaskMetaChip(
                label: taskClaimStatusLabel(claim.status),
                icon: Icons.hourglass_bottom_rounded,
                emphasized: claim.status == 'PENDING',
              ),
            ],
          ),
          const SizedBox(height: 7),
          Text(
            '申请时间：${formatTaskDateTime(claim.appliedAt)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          if (claim.statement.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              '申请说明：${claim.statement}',
              style: theme.textTheme.bodySmall?.copyWith(height: 1.4),
            ),
          ],
          if (claim.decisionReason.isNotEmpty) ...[
            const SizedBox(height: 5),
            Text(
              claim.status == 'REJECTED'
                  ? '拒绝原因：${claim.decisionReason}'
                  : '审批说明：${claim.decisionReason}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: claim.status == 'REJECTED'
                    ? colors.error
                    : colors.onSurfaceVariant,
                height: 1.4,
              ),
            ),
          ],
          if (claim.canDecide) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.icon(
                  onPressed: busy ? null : onApprove,
                  icon: const Icon(Icons.how_to_reg_outlined, size: 17),
                  label: const Text('通过'),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : onReject,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.error,
                    side: BorderSide(
                      color: colors.error.withValues(alpha: 0.55),
                    ),
                  ),
                  icon: const Icon(Icons.block_rounded, size: 17),
                  label: const Text('拒绝'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SubmissionCard extends StatelessWidget {
  const _SubmissionCard({required this.submission, required this.isLatest});

  final TaskSubmission submission;
  final bool isLatest;

  String get _statusLabel {
    switch (submission.status) {
      case 'PENDING':
        return '待审核';
      case 'APPROVED':
        return '已通过';
      case 'RETURNED':
        return '已退回';
      case 'CLOSED':
        return '已关闭';
      default:
        return taskStatusLabel(submission.status);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Color background;
    Color foreground;
    if (submission.status == 'APPROVED') {
      background = colors.tertiaryContainer;
      foreground = colors.onTertiaryContainer;
    } else if (submission.status == 'RETURNED') {
      background = colors.errorContainer;
      foreground = colors.onErrorContainer;
    } else if (submission.status == 'PENDING') {
      background = colors.secondaryContainer;
      foreground = colors.onSecondaryContainer;
    } else {
      background = colors.surfaceContainerHighest;
      foreground = colors.onSurfaceVariant;
    }
    final reviewed =
        submission.reviewedAt != null ||
        submission.reviewerName.isNotEmpty ||
        submission.reviewComment.isNotEmpty;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isLatest
              ? colors.primary.withValues(alpha: 0.45)
              : colors.outlineVariant.withValues(alpha: 0.6),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 7,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '第 ${submission.roundNo} 轮提交',
                style: theme.textTheme.labelLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              if (isLatest)
                TaskMetaChip(label: '当前提交', icon: Icons.push_pin_outlined),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: background,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  _statusLabel,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '${submission.submitterName.isEmpty ? '执行人' : submission.submitterName} · ${formatTaskDateTime(submission.submittedAt)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            '成果说明',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          SelectableText(
            submission.summary.isEmpty ? '未填写成果说明' : submission.summary,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.45),
          ),
          const SizedBox(height: 8),
          Text(
            '成果链接',
            style: theme.textTheme.labelMedium?.copyWith(
              color: colors.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          SelectableText(
            submission.link.isEmpty ? '未填写成果链接' : submission.link,
            style: theme.textTheme.bodySmall?.copyWith(
              color: submission.link.isEmpty
                  ? colors.onSurfaceVariant
                  : colors.primary,
              height: 1.4,
            ),
          ),
          if (reviewed) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 10),
              child: Divider(height: 1),
            ),
            Text(
              '审核人：${submission.reviewerName.isEmpty ? '负责人' : submission.reviewerName}'
              '${submission.reviewedAt == null ? '' : ' · ${formatTaskDateTime(submission.reviewedAt)}'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (submission.reviewComment.isNotEmpty ||
                submission.status == 'RETURNED') ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                  color: submission.status == 'RETURNED'
                      ? colors.errorContainer
                      : colors.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${submission.status == 'RETURNED' ? '退回原因' : submission.status == 'CLOSED' ? '关闭说明' : '审核说明'}：'
                  '${submission.reviewComment.isEmpty ? '未填写说明' : submission.reviewComment}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: submission.status == 'RETURNED'
                        ? colors.onErrorContainer
                        : colors.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}
