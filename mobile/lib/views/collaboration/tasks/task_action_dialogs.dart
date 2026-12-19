import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/task_models.dart';
import 'package:icephone_mobile/viewmodels/task_viewmodel.dart';

import 'widgets/task_form_widgets.dart';

Future<bool> _showReasonDialog(
  BuildContext context, {
  required TaskViewModel vm,
  required String title,
  required String fieldLabel,
  required String confirmLabel,
  required Future<bool> Function(String text) onSubmit,
  String? subtitle,
  String? description,
  bool required = true,
  bool danger = false,
}) async {
  vm.clearActionFeedback();
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ReasonDialog(
      vm: vm,
      title: title,
      subtitle: subtitle,
      description: description,
      fieldLabel: fieldLabel,
      confirmLabel: confirmLabel,
      required: required,
      danger: danger,
      onSubmit: onSubmit,
    ),
  );
  return result ?? false;
}

class _ReasonDialog extends StatefulWidget {
  const _ReasonDialog({
    required this.vm,
    required this.title,
    required this.fieldLabel,
    required this.confirmLabel,
    required this.required,
    required this.danger,
    required this.onSubmit,
    this.subtitle,
    this.description,
  });

  final TaskViewModel vm;
  final String title;
  final String? subtitle;
  final String? description;
  final String fieldLabel;
  final String confirmLabel;
  final bool required;
  final bool danger;
  final Future<bool> Function(String text) onSubmit;

  @override
  State<_ReasonDialog> createState() => _ReasonDialogState();
}

class _ReasonDialogState extends State<_ReasonDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final text = _controller.text.trim();
    if (widget.required && text.isEmpty) {
      setState(() => _error = '请填写${widget.fieldLabel}');
      return;
    }
    setState(() => _error = null);
    final ok = await widget.onSubmit(text);
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.vm,
      builder: (context, _) {
        final busy = widget.vm.busy;
        final colors = Theme.of(context).colorScheme;
        return TaskDialogShell(
          title: widget.title,
          subtitle: widget.subtitle,
          busy: busy,
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              style: widget.danger
                  ? FilledButton.styleFrom(
                      backgroundColor: colors.error,
                      foregroundColor: colors.onError,
                    )
                  : null,
              onPressed: busy ? null : _submit,
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(widget.confirmLabel),
            ),
          ],
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TaskDialogError(message: _error ?? widget.vm.actionError),
              if (widget.description != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: widget.danger
                        ? colors.errorContainer
                        : colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    widget.description!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: widget.danger
                          ? colors.onErrorContainer
                          : colors.onSurfaceVariant,
                      height: 1.45,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _controller,
                enabled: !busy,
                autofocus: false,
                minLines: 2,
                maxLines: 4,
                maxLength: 1500,
                decoration: taskInputDecoration(widget.fieldLabel),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<bool> showSubmitTaskDialog(
  BuildContext context,
  TaskViewModel vm,
) async {
  vm.clearActionFeedback();
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _SubmitTaskDialog(vm: vm),
  );
  return result ?? false;
}

class _SubmitTaskDialog extends StatefulWidget {
  const _SubmitTaskDialog({required this.vm});

  final TaskViewModel vm;

  @override
  State<_SubmitTaskDialog> createState() => _SubmitTaskDialogState();
}

class _SubmitTaskDialogState extends State<_SubmitTaskDialog> {
  final _summary = TextEditingController();
  final _link = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _summary.dispose();
    _link.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final summary = _summary.text.trim();
    final link = _link.text.trim();
    if (summary.isEmpty && link.isEmpty) {
      setState(() => _error = '成果说明与资料链接至少填写一项');
      return;
    }
    if (summary.length > 1500 || link.length > 1500) {
      setState(() => _error = '成果说明与资料链接各最多 1500 个字符');
      return;
    }
    setState(() => _error = null);
    final ok = await widget.vm.submitTask(summary, link);
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.vm,
      builder: (context, _) {
        final busy = widget.vm.busy;
        final returned = widget.vm.task?.status == 'RETURNED';
        return TaskDialogShell(
          title: returned ? '重新提交成果' : '提交成果',
          subtitle: '提交后进入待审核，负责人可通过或退回修改',
          busy: busy,
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: busy ? null : _submit,
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('提交审核'),
            ),
          ],
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TaskDialogError(message: _error ?? widget.vm.actionError),
              if (returned)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(
                    '请根据退回原因修改后重新提交；此前提交轮次会保留。',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              TextField(
                controller: _summary,
                enabled: !busy,
                minLines: 3,
                maxLines: 6,
                maxLength: 1500,
                decoration: taskInputDecoration(
                  '成果说明',
                  hint: '说明本次交付内容、完成情况或验证结果',
                ),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: _link,
                enabled: !busy,
                keyboardType: TextInputType.url,
                maxLength: 1500,
                decoration: taskInputDecoration('资料链接', hint: '粘贴文档、仓库或交付物链接'),
              ),
              Text(
                '成果说明与资料链接至少填写一项，各最多 1500 个字符。',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<bool> showReviewTaskDialog(
  BuildContext context,
  TaskViewModel vm, {
  required bool approve,
}) {
  if (approve) {
    return _showReasonDialog(
      context,
      vm: vm,
      title: '审核通过',
      description: '通过后任务将标记为已完成，并记录到项目的完成进度与统计中。',
      fieldLabel: '审核说明（选填）',
      confirmLabel: '确认通过',
      required: false,
      onSubmit: (text) => vm.reviewTask('APPROVE', text),
    );
  }
  return _showReasonDialog(
    context,
    vm: vm,
    title: '退回修改',
    description: '退回后执行人可修改成果并重新提交，原提交轮次与本次审核意见都会保留。',
    fieldLabel: '退回原因',
    confirmLabel: '确认退回',
    required: true,
    danger: true,
    onSubmit: (text) => vm.reviewTask('RETURN', text),
  );
}

Future<bool> showDelayTaskDialog(BuildContext context, TaskViewModel vm) async {
  vm.clearActionFeedback();
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DelayTaskDialog(vm: vm),
  );
  return result ?? false;
}

class _DelayTaskDialog extends StatefulWidget {
  const _DelayTaskDialog({required this.vm});

  final TaskViewModel vm;

  @override
  State<_DelayTaskDialog> createState() => _DelayTaskDialogState();
}

class _DelayTaskDialogState extends State<_DelayTaskDialog> {
  final _reason = TextEditingController();
  DateTime? _newDueAt;
  String? _error;

  @override
  void initState() {
    super.initState();
    final current = widget.vm.task?.dueAt;
    final now = DateTime.now();
    _newDueAt = current != null && current.isAfter(now)
        ? current.add(const Duration(days: 1))
        : now.add(const Duration(days: 1));
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    final picked = await pickTaskDateTime(
      context,
      initial: _newDueAt,
      firstDate: DateTime.now(),
    );
    if (picked != null && mounted) setState(() => _newDueAt = picked);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final reason = _reason.text.trim();
    final original = widget.vm.task?.dueAt;
    if (_newDueAt == null) {
      setState(() => _error = '请选择新的截止时间');
      return;
    }
    final now = DateTime.now();
    if (!_newDueAt!.isAfter(now) ||
        (original != null && !_newDueAt!.isAfter(original))) {
      setState(() => _error = '新截止时间需晚于当前时间和原截止时间');
      return;
    }
    if (reason.isEmpty) {
      setState(() => _error = '请填写延期原因');
      return;
    }
    setState(() => _error = null);
    final ok = await widget.vm.delayTask(_newDueAt!, reason);
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.vm.task?.dueAt;
    return ListenableBuilder(
      listenable: widget.vm,
      builder: (context, _) {
        final busy = widget.vm.busy;
        return TaskDialogShell(
          title: '延期任务',
          subtitle: '原截止：${formatTaskDateTime(current)}',
          busy: busy,
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: busy ? null : _submit,
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('确认延期'),
            ),
          ],
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TaskDialogError(message: _error ?? widget.vm.actionError),
              TaskDateTimeField(
                label: '新的截止时间',
                value: _newDueAt,
                onTap: _pick,
              ),
              const SizedBox(height: 4),
              Text(
                '新的截止时间必须晚于当前时间和原截止时间。',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _reason,
                enabled: !busy,
                minLines: 2,
                maxLines: 4,
                maxLength: 1500,
                decoration: taskInputDecoration('延期原因'),
              ),
            ],
          ),
        );
      },
    );
  }
}

Future<bool> showTransferTaskDialog(
  BuildContext context,
  TaskViewModel vm,
  TaskDetail task,
) async {
  vm.clearActionFeedback();
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _TransferTaskDialog(vm: vm, task: task),
  );
  return result ?? false;
}

class _TransferTaskDialog extends StatefulWidget {
  const _TransferTaskDialog({required this.vm, required this.task});

  final TaskViewModel vm;
  final TaskDetail task;

  @override
  State<_TransferTaskDialog> createState() => _TransferTaskDialogState();
}

class _TransferTaskDialogState extends State<_TransferTaskDialog> {
  final _reason = TextEditingController();
  List<TaskCandidate> _candidates = const [];
  bool _loading = true;
  String? _loadError;
  String? _assigneeId;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCandidates();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _loadCandidates() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final data = await widget.vm.loadCandidates(
        projectId: widget.task.isProjectTask ? widget.task.projectId : null,
      );
      if (!mounted) return;
      final currentAssignee = widget.task.assignee?.id;
      setState(() {
        _candidates = data
            .where((candidate) => candidate.member.id != currentAssignee)
            .toList();
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = error.toString();
      });
    }
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final reason = _reason.text.trim();
    if (_assigneeId == null || _assigneeId!.isEmpty) {
      setState(() => _error = '请选择新执行人');
      return;
    }
    if (reason.isEmpty) {
      setState(() => _error = '请填写转派原因');
      return;
    }
    setState(() => _error = null);
    final ok = await widget.vm.transferTask(_assigneeId!, reason);
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  String _label(TaskCandidate candidate) {
    final member = candidate.member;
    final department = member.department.isEmpty
        ? member.roleLabel
        : member.department;
    return '${member.name} · $department${candidate.willJoinProject ? ' · 将加入项目' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final currentName = widget.task.assignee?.name ?? '未指派';
    return ListenableBuilder(
      listenable: widget.vm,
      builder: (context, _) {
        final busy = widget.vm.busy;
        return TaskDialogShell(
          title: '转派任务',
          subtitle: '当前执行人：$currentName',
          busy: busy,
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(context).pop(false),
              child: const Text('取消'),
            ),
            FilledButton(
              onPressed: busy ? null : _submit,
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('确认转派'),
            ),
          ],
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TaskDialogError(message: _error ?? widget.vm.actionError),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '转派后任务回到待执行，由新执行人重新开始；历史成果会保留。',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _buildCandidates(),
              const SizedBox(height: 12),
              TextField(
                controller: _reason,
                enabled: !busy,
                minLines: 2,
                maxLines: 4,
                maxLength: 1500,
                decoration: taskInputDecoration('转派原因'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCandidates() {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(),
      );
    }
    if (_loadError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '候选执行人加载失败：$_loadError',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Theme.of(context).colorScheme.error),
          ),
          TextButton(onPressed: _loadCandidates, child: const Text('重试')),
        ],
      );
    }
    if (_candidates.isEmpty) {
      return Text(
        '暂无可转派的候选成员。',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    return DropdownButtonFormField<String>(
      initialValue: _assigneeId,
      isExpanded: true,
      decoration: const InputDecoration(labelText: '新执行人'),
      hint: const Text('请选择新执行人'),
      items: _candidates
          .map(
            (candidate) => DropdownMenuItem<String>(
              value: candidate.member.id,
              child: Text(_label(candidate), overflow: TextOverflow.ellipsis),
            ),
          )
          .toList(),
      onChanged: widget.vm.busy
          ? null
          : (value) => setState(() => _assigneeId = value),
    );
  }
}

Future<bool> showCancelTaskDialog(BuildContext context, TaskViewModel vm) {
  return _showReasonDialog(
    context,
    vm: vm,
    title: '取消任务',
    description: '取消后任务不可再流转，也不计入有效子任务和完成率。若这是尚未调整的必需子任务，会阻止项目结项。',
    fieldLabel: '取消原因',
    confirmLabel: '确认取消',
    required: true,
    danger: true,
    onSubmit: (text) => vm.cancelTask(text),
  );
}

Future<bool> showReopenTaskDialog(BuildContext context, TaskViewModel vm) {
  return _showReasonDialog(
    context,
    vm: vm,
    title: '重开子任务',
    description: '重开后任务回到待执行并交由原执行人处理，当前完成时间会被清空；历史提交与审核记录仍保留。',
    fieldLabel: '重开原因',
    confirmLabel: '确认重开',
    required: true,
    onSubmit: (text) => vm.reopenTask(text),
  );
}

Future<bool> showChangeRequirementDialog(
  BuildContext context,
  TaskViewModel vm,
) {
  return _showReasonDialog(
    context,
    vm: vm,
    title: '调整为选做',
    description: '仅将这条已取消的必需子任务调整为选做，以解除其对结项的阻断。任务仍保持已取消，不会恢复执行。',
    fieldLabel: '调整原因',
    confirmLabel: '确认调整',
    required: true,
    onSubmit: (text) => vm.changeRequirement(text),
  );
}

Future<bool> showApplyClaimDialog(BuildContext context, TaskViewModel vm) {
  return _showReasonDialog(
    context,
    vm: vm,
    title: '申请认领',
    description: '申请不会立即改变任务状态或执行人，负责人通过后任务才会指派给你并进入待执行。每人每项任务只能申请一次。',
    fieldLabel: '申请说明（选填）',
    confirmLabel: '提交申请',
    required: false,
    onSubmit: (text) => vm.applyClaim(text),
  );
}

Future<bool> showApproveClaimDialog(
  BuildContext context,
  TaskViewModel vm,
  TaskClaim claim,
) {
  final name = claim.applicant?.name ?? '申请人';
  return _showReasonDialog(
    context,
    vm: vm,
    title: '通过认领申请',
    subtitle: '申请人：$name',
    description: '通过后任务将指派给申请人并进入待执行，其他待审批的认领申请会自动关闭。',
    fieldLabel: '通过说明（选填）',
    confirmLabel: '通过认领',
    required: false,
    onSubmit: (text) => vm.approveClaim(claim, text),
  );
}

Future<bool> showRejectClaimDialog(
  BuildContext context,
  TaskViewModel vm,
  TaskClaim claim,
) {
  final name = claim.applicant?.name ?? '申请人';
  return _showReasonDialog(
    context,
    vm: vm,
    title: '拒绝认领申请',
    subtitle: '申请人：$name',
    description: '拒绝后任务保持待分派，其他待审批的认领申请不受影响。',
    fieldLabel: '拒绝原因',
    confirmLabel: '确认拒绝',
    required: true,
    danger: true,
    onSubmit: (text) => vm.rejectClaim(claim, text),
  );
}

Future<bool> showCloseProjectDialog(
  BuildContext context,
  TaskViewModel vm,
) async {
  vm.clearActionFeedback();
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _CloseProjectDialog(vm: vm),
  );
  return result ?? false;
}

class _CloseProjectDialog extends StatefulWidget {
  const _CloseProjectDialog({required this.vm});

  final TaskViewModel vm;

  @override
  State<_CloseProjectDialog> createState() => _CloseProjectDialogState();
}

class _CloseProjectDialogState extends State<_CloseProjectDialog> {
  String? _error;

  Future<void> _submit() async {
    final project = widget.vm.project;
    if (project == null) return;
    setState(() => _error = null);
    final ok = await widget.vm.closeProject(project.version);
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final project = widget.vm.project;
    return ListenableBuilder(
      listenable: widget.vm,
      builder: (context, _) {
        final busy = widget.vm.busy;
        return TaskDialogShell(
          title: '确认项目结项',
          subtitle: project?.title,
          busy: busy,
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(context).pop(false),
              child: const Text('暂不结项'),
            ),
            FilledButton(
              onPressed: busy ? null : _submit,
              child: busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('确认结项'),
            ),
          ],
          content: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TaskDialogError(message: _error ?? widget.vm.actionError),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.tertiaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '结项后项目将关闭，所有必需子任务均已通过审核。尚未完成的选做子任务会在结项时自动取消，待审批的认领申请会同时关闭。',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onTertiaryContainer,
                    height: 1.45,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '结项操作会记录在项目变更记录中，且项目关闭后不能再新建、重开或调整子任务。',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
