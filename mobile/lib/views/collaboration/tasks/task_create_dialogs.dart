import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/task_models.dart';
import 'package:icephone_mobile/viewmodels/task_viewmodel.dart';

import 'widgets/task_form_widgets.dart';

String _newRequestId(String prefix) =>
    '$prefix-${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

String _candidateLabel(TaskCandidate candidate) {
  final member = candidate.member;
  final department = member.department.isEmpty
      ? member.roleLabel
      : member.department;
  return '${member.name} · $department';
}

String? _validateTitle(String? value, String label) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return '请填写$label';
  if (text.contains('\n') || text.contains('\r')) return '$label不能包含换行';
  if (text.length > 100) return '$label不能超过 100 个字符';
  return null;
}

String? _validateLongText(String? value, String label) {
  final text = (value ?? '').trim();
  if (text.isEmpty) return '请填写$label';
  if (text.length > 1500) return '$label不能超过 1500 个字符';
  return null;
}

Future<bool> showCreateProjectDialog(
  BuildContext context,
  TaskViewModel vm, {
  required bool isTeacher,
  String? leadDepartment,
}) async {
  vm.clearActionFeedback();
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _CreateProjectDialog(
      vm: vm,
      isTeacher: isTeacher,
      leadDepartment: leadDepartment,
    ),
  );
  return result ?? false;
}

class _CreateProjectDialog extends StatefulWidget {
  const _CreateProjectDialog({
    required this.vm,
    required this.isTeacher,
    this.leadDepartment,
  });

  final TaskViewModel vm;
  final bool isTeacher;
  final String? leadDepartment;

  @override
  State<_CreateProjectDialog> createState() => _CreateProjectDialogState();
}

class _CreateProjectDialogState extends State<_CreateProjectDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _goal = TextEditingController();
  final _deliverable = TextEditingController();
  final String _requestId = _newRequestId('project');
  String? _scope;
  DateTime? _dueAt;
  final Set<String> _participants = <String>{};
  List<TaskCandidate> _candidates = const [];
  bool _loadingCandidates = true;
  String? _candidateError;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scope = widget.isTeacher ? null : (widget.leadDepartment ?? 'WeRun');
    _loadCandidates();
  }

  List<TaskCandidate> get _filteredCandidates {
    final scope = _scope;
    if (scope == null || scope.isEmpty) return const [];
    if (scope == '合作项目') return _candidates;
    return _candidates.where((c) {
      final org = c.member.organization.isNotEmpty
          ? c.member.organization
          : c.member.department;
      return org == scope;
    }).toList();
  }

  @override
  void dispose() {
    _title.dispose();
    _goal.dispose();
    _deliverable.dispose();
    super.dispose();
  }

  Future<void> _loadCandidates() async {
    setState(() {
      _loadingCandidates = true;
      _candidateError = null;
    });
    try {
      final data = await widget.vm.loadCandidates();
      if (!mounted) return;
      setState(() {
        _candidates = data;
        _loadingCandidates = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingCandidates = false;
        _candidateError = error.toString();
      });
    }
  }

  Future<void> _pickDueAt() async {
    final picked = await pickTaskDateTime(
      context,
      initial: _dueAt ?? DateTime.now().add(const Duration(days: 7)),
    );
    if (picked != null && mounted) setState(() => _dueAt = picked);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_scope == null || _scope!.isEmpty) {
      setState(() => _error = '请选择项目归属');
      return;
    }
    if (_dueAt == null) {
      setState(() => _error = '请选择项目截止时间');
      return;
    }
    if (!_dueAt!.isAfter(DateTime.now())) {
      setState(() => _error = '项目截止时间需晚于当前时间');
      return;
    }
    if (_participants.isEmpty) {
      setState(() => _error = '请至少选择一名参与成员');
      return;
    }
    final ok = await widget.vm.createProject(
      NewProjectDraft(
        title: _title.text,
        goal: _goal.text,
        deliverable: _deliverable.text,
        scope: _scope!,
        dueAt: _dueAt!,
        participantIds: _participants.toList(),
        requestId: _requestId,
      ),
    );
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.vm,
      builder: (context, _) {
        final busy = widget.vm.busy;
        final error = _error ?? widget.vm.actionError;
        return TaskDialogShell(
          title: '新建项目',
          subtitle: widget.isTeacher ? '部门项目限本部门学生，合作项目可选两部门学生' : '部门负责人仅可组建本部门项目',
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
                  : const Text('创建项目'),
            ),
          ],
          content: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TaskDialogError(message: error),
                DropdownButtonFormField<String>(
                  initialValue: _scope,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '项目归属'),
                  hint: const Text('请选择项目归属'),
                  items: const ['IcePhone', 'WeRun', '合作项目']
                      .map(
                        (scope) => DropdownMenuItem<String>(
                          value: scope,
                          child: Text(scope, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: widget.isTeacher
                      ? (value) {
                          if (value != null) {
                            setState(() {
                              _scope = value;
                              final allowedIds = _filteredCandidates
                                  .map((c) => c.member.id)
                                  .toSet();
                              _participants.removeWhere(
                                (id) => !allowedIds.contains(id),
                              );
                            });
                          }
                        }
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _title,
                  maxLength: 100,
                  decoration: taskInputDecoration('项目名称'),
                  textInputAction: TextInputAction.next,
                  validator: (value) => _validateTitle(value, '项目名称'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _goal,
                  maxLength: 1500,
                  decoration: taskInputDecoration('项目目标'),
                  minLines: 2,
                  maxLines: 4,
                  validator: (value) => _validateLongText(value, '项目目标'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _deliverable,
                  maxLength: 1500,
                  decoration: taskInputDecoration('交付要求'),
                  minLines: 2,
                  maxLines: 4,
                  validator: (value) => _validateLongText(value, '交付要求'),
                ),
                const SizedBox(height: 12),
                TaskDateTimeField(
                  label: '项目截止时间',
                  value: _dueAt,
                  onTap: _pickDueAt,
                ),
                const SizedBox(height: 16),
                Text(
                  '参与成员（至少 1 人）',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                _buildCandidates(context),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildCandidates(BuildContext context) {
    if (_loadingCandidates) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: LinearProgressIndicator(),
      );
    }
    if (_candidateError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '候选成员加载失败：$_candidateError',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Theme.of(context).colorScheme.error),
          ),
          TextButton(onPressed: _loadCandidates, child: const Text('重试')),
        ],
      );
    }
    if (_scope == null || _scope!.isEmpty) {
      return Text(
        '请先选择项目归属后再选择参与成员。',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    final filtered = _filteredCandidates;
    if (filtered.isEmpty) {
      return Text(
        '暂无可选成员，请确认当前归属范围。',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: filtered.map((candidate) {
        final member = candidate.member;
        final selected = _participants.contains(member.id);
        return FilterChip(
          label: Text(
            _candidateLabel(candidate),
            overflow: TextOverflow.ellipsis,
          ),
          selected: selected,
          onSelected: widget.vm.busy
              ? null
              : (value) {
                  setState(() {
                    if (value) {
                      _participants.add(member.id);
                    } else {
                      _participants.remove(member.id);
                    }
                  });
                },
        );
      }).toList(),
    );
  }
}

Future<bool> showCreateProjectTaskDialog(
  BuildContext context,
  TaskViewModel vm,
  TaskProjectDetail project,
) async {
  vm.clearActionFeedback();
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _CreateProjectTaskDialog(vm: vm, project: project),
  );
  return result ?? false;
}

class _CreateProjectTaskDialog extends StatefulWidget {
  const _CreateProjectTaskDialog({required this.vm, required this.project});

  final TaskViewModel vm;
  final TaskProjectDetail project;

  @override
  State<_CreateProjectTaskDialog> createState() =>
      _CreateProjectTaskDialogState();
}

class _CreateProjectTaskDialogState extends State<_CreateProjectTaskDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _goal = TextEditingController();
  final _deliverable = TextEditingController();
  final String _requestId = _newRequestId('subtask');
  DateTime? _dueAt;
  String _assignmentMode = 'ASSIGN';
  String? _assigneeId;
  bool _requiredForClose = true;
  List<TaskCandidate> _candidates = const [];
  bool _loadingCandidates = true;
  String? _candidateError;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCandidates();
  }

  @override
  void dispose() {
    _title.dispose();
    _goal.dispose();
    _deliverable.dispose();
    super.dispose();
  }

  Future<void> _loadCandidates() async {
    setState(() {
      _loadingCandidates = true;
      _candidateError = null;
    });
    try {
      final data = await widget.vm.loadCandidates(projectId: widget.project.id);
      if (!mounted) return;
      setState(() {
        _candidates = data;
        _loadingCandidates = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingCandidates = false;
        _candidateError = error.toString();
      });
    }
  }

  Future<void> _pickDueAt() async {
    final picked = await pickTaskDateTime(
      context,
      initial: _dueAt ?? DateTime.now().add(const Duration(days: 7)),
    );
    if (picked != null && mounted) setState(() => _dueAt = picked);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_dueAt == null) {
      setState(() => _error = '请选择子任务截止时间');
      return;
    }
    if (!_dueAt!.isAfter(DateTime.now())) {
      setState(() => _error = '截止时间需晚于当前时间');
      return;
    }
    if (_assignmentMode == 'ASSIGN' &&
        (_assigneeId == null || _assigneeId!.isEmpty)) {
      setState(() => _error = '直接指派时请选择执行人');
      return;
    }
    final ok = await widget.vm.createProjectTask(
      widget.project.id,
      NewProjectTaskDraft(
        title: _title.text,
        goal: _goal.text,
        deliverable: _deliverable.text,
        dueAt: _dueAt!,
        assignmentMode: _assignmentMode,
        assigneeId: _assignmentMode == 'ASSIGN' ? _assigneeId : null,
        requiredForClose: _requiredForClose,
        requestId: _requestId,
      ),
    );
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.vm,
      builder: (context, _) {
        final busy = widget.vm.busy;
        final error = _error ?? widget.vm.actionError;
        return TaskDialogShell(
          title: '新建子任务',
          subtitle: widget.project.title,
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
                  : const Text('创建子任务'),
            ),
          ],
          content: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TaskDialogError(message: error),
                TextFormField(
                  controller: _title,
                  maxLength: 100,
                  decoration: taskInputDecoration('子任务名称'),
                  textInputAction: TextInputAction.next,
                  validator: (value) => _validateTitle(value, '子任务名称'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _goal,
                  maxLength: 1500,
                  decoration: taskInputDecoration('任务目标'),
                  minLines: 2,
                  maxLines: 4,
                  validator: (value) => _validateLongText(value, '任务目标'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _deliverable,
                  maxLength: 1500,
                  decoration: taskInputDecoration('交付要求'),
                  minLines: 2,
                  maxLines: 4,
                  validator: (value) => _validateLongText(value, '交付要求'),
                ),
                const SizedBox(height: 12),
                TaskDateTimeField(
                  label: '截止时间',
                  value: _dueAt,
                  onTap: _pickDueAt,
                ),
                const SizedBox(height: 16),
                Text(
                  '分派方式',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'ASSIGN',
                      label: Text('直接指派'),
                      icon: Icon(Icons.person_add_alt_1_rounded, size: 17),
                    ),
                    ButtonSegment(
                      value: 'CLAIM',
                      label: Text('开放认领'),
                      icon: Icon(Icons.campaign_outlined, size: 17),
                    ),
                  ],
                  selected: <String>{_assignmentMode},
                  onSelectionChanged: busy
                      ? null
                      : (selection) {
                          setState(() {
                            _assignmentMode = selection.first;
                            _error = null;
                          });
                        },
                ),
                const SizedBox(height: 12),
                if (_assignmentMode == 'ASSIGN') _buildAssigneeField(),
                if (_assignmentMode == 'CLAIM')
                  Text(
                    '开放认领：任务进入待分派，项目参与成员可提交认领申请，由负责人审批。',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                const SizedBox(height: 6),
                CheckboxListTile(
                  value: _requiredForClose,
                  onChanged: busy
                      ? null
                      : (value) =>
                            setState(() => _requiredForClose = value ?? true),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  title: const Text('必需子任务（影响结项）'),
                  subtitle: const Text('未完成时项目不能结项；已取消的必需项需调整或重开。'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAssigneeField() {
    if (_loadingCandidates) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(),
      );
    }
    if (_candidateError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '候选执行人加载失败：$_candidateError',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Theme.of(context).colorScheme.error),
          ),
          TextButton(onPressed: _loadCandidates, child: const Text('重试')),
        ],
      );
    }
    if (_candidates.isEmpty) {
      return Text(
        '暂无可指派成员，可改用开放认领。',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    return DropdownButtonFormField<String>(
      initialValue: _assigneeId,
      isExpanded: true,
      decoration: const InputDecoration(labelText: '执行人'),
      hint: const Text('请选择执行人'),
      items: _candidates
          .map(
            (candidate) => DropdownMenuItem<String>(
              value: candidate.member.id,
              child: Text(
                _candidateLabel(candidate),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: widget.vm.busy
          ? null
          : (value) => setState(() => _assigneeId = value),
    );
  }
}

Future<bool> showCreateStandaloneTaskDialog(
  BuildContext context,
  TaskViewModel vm, {
  required bool isTeacher,
  String? leadDepartment,
}) async {
  vm.clearActionFeedback();
  final result = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _CreateStandaloneTaskDialog(
      vm: vm,
      isTeacher: isTeacher,
      leadDepartment: leadDepartment,
    ),
  );
  return result ?? false;
}

class _CreateStandaloneTaskDialog extends StatefulWidget {
  const _CreateStandaloneTaskDialog({
    required this.vm,
    required this.isTeacher,
    this.leadDepartment,
  });

  final TaskViewModel vm;
  final bool isTeacher;
  final String? leadDepartment;

  @override
  State<_CreateStandaloneTaskDialog> createState() =>
      _CreateStandaloneTaskDialogState();
}

class _CreateStandaloneTaskDialogState
    extends State<_CreateStandaloneTaskDialog> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _goal = TextEditingController();
  final _deliverable = TextEditingController();
  final String _requestId = _newRequestId('standalone');
  String? _scope;
  DateTime? _dueAt;
  String? _assigneeId;
  List<TaskCandidate> _candidates = const [];
  bool _loadingCandidates = true;
  String? _candidateError;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scope = widget.isTeacher
        ? null
        : (widget.leadDepartment == 'IcePhone' ? 'IcePhone' : 'WeRun');
    _loadCandidates();
  }

  List<TaskCandidate> get _filteredCandidates {
    final scope = _scope;
    if (scope == null || scope.isEmpty) return const [];
    return _candidates.where((c) {
      final org = c.member.organization.isNotEmpty
          ? c.member.organization
          : c.member.department;
      return org == scope;
    }).toList();
  }

  @override
  void dispose() {
    _title.dispose();
    _goal.dispose();
    _deliverable.dispose();
    super.dispose();
  }

  Future<void> _loadCandidates() async {
    setState(() {
      _loadingCandidates = true;
      _candidateError = null;
    });
    try {
      final data = await widget.vm.loadCandidates();
      if (!mounted) return;
      setState(() {
        _candidates = data;
        _loadingCandidates = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadingCandidates = false;
        _candidateError = error.toString();
      });
    }
  }

  Future<void> _pickDueAt() async {
    final picked = await pickTaskDateTime(
      context,
      initial: _dueAt ?? DateTime.now().add(const Duration(days: 7)),
    );
    if (picked != null && mounted) setState(() => _dueAt = picked);
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_scope == null || _scope!.isEmpty) {
      setState(() => _error = '请选择任务归属');
      return;
    }
    if (_dueAt == null) {
      setState(() => _error = '请选择任务截止时间');
      return;
    }
    if (!_dueAt!.isAfter(DateTime.now())) {
      setState(() => _error = '截止时间需晚于当前时间');
      return;
    }
    if (_assigneeId == null || _assigneeId!.isEmpty) {
      setState(() => _error = '请选择执行人');
      return;
    }
    final ok = await widget.vm.createStandaloneTask(
      NewStandaloneTaskDraft(
        title: _title.text,
        goal: _goal.text,
        deliverable: _deliverable.text,
        dueAt: _dueAt!,
        scope: _scope!,
        assigneeId: _assigneeId!,
        requestId: _requestId,
      ),
    );
    if (ok && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.vm,
      builder: (context, _) {
        final busy = widget.vm.busy;
        final error = _error ?? widget.vm.actionError;
        return TaskDialogShell(
          title: '新建独立任务',
          subtitle: widget.isTeacher ? '独立任务不参与任何项目结项' : '仅可指派本部门成员',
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
                  : const Text('创建任务'),
            ),
          ],
          content: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TaskDialogError(message: error),
                DropdownButtonFormField<String>(
                  initialValue: _scope,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '任务归属'),
                  hint: const Text('请选择任务归属'),
                  items: const ['IcePhone', 'WeRun']
                      .map(
                        (scope) => DropdownMenuItem<String>(
                          value: scope,
                          child: Text(scope, overflow: TextOverflow.ellipsis),
                        ),
                      )
                      .toList(),
                  onChanged: widget.isTeacher
                      ? (value) {
                          if (value != null) {
                            setState(() {
                              _scope = value;
                              final allowedIds = _filteredCandidates
                                  .map((c) => c.member.id)
                                  .toSet();
                              if (_assigneeId != null &&
                                  !allowedIds.contains(_assigneeId)) {
                                _assigneeId = null;
                              }
                            });
                          }
                        }
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _title,
                  maxLength: 100,
                  decoration: taskInputDecoration('任务名称'),
                  textInputAction: TextInputAction.next,
                  validator: (value) => _validateTitle(value, '任务名称'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _goal,
                  maxLength: 1500,
                  decoration: taskInputDecoration('任务目标'),
                  minLines: 2,
                  maxLines: 4,
                  validator: (value) => _validateLongText(value, '任务目标'),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _deliverable,
                  maxLength: 1500,
                  decoration: taskInputDecoration('交付要求'),
                  minLines: 2,
                  maxLines: 4,
                  validator: (value) => _validateLongText(value, '交付要求'),
                ),
                const SizedBox(height: 12),
                TaskDateTimeField(
                  label: '截止时间',
                  value: _dueAt,
                  onTap: _pickDueAt,
                ),
                const SizedBox(height: 12),
                _buildAssigneeField(),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildAssigneeField() {
    if (_loadingCandidates) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: LinearProgressIndicator(),
      );
    }
    if (_candidateError != null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '候选执行人加载失败：$_candidateError',
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: Theme.of(context).colorScheme.error),
          ),
          TextButton(onPressed: _loadCandidates, child: const Text('重试')),
        ],
      );
    }
    if (_scope == null || _scope!.isEmpty) {
      return Text(
        '请先选择任务归属后再选择执行人。',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    final filtered = _filteredCandidates;
    if (filtered.isEmpty) {
      return Text(
        '当前部门暂无可指派成员，请联系管理员确认账号信息。',
        style: Theme.of(context).textTheme.bodySmall
            ?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant),
      );
    }
    return DropdownButtonFormField<String>(
      key: ValueKey('standalone-assignee-$_scope'),
      initialValue: _assigneeId,
      isExpanded: true,
      decoration: const InputDecoration(labelText: '执行人'),
      hint: const Text('请选择执行人'),
      items: filtered
          .map(
            (candidate) => DropdownMenuItem<String>(
              value: candidate.member.id,
              child: Text(
                _candidateLabel(candidate),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          )
          .toList(),
      onChanged: widget.vm.busy
          ? null
          : (value) => setState(() => _assigneeId = value),
    );
  }
}
