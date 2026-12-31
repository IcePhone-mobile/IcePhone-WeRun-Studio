import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/meeting_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/viewmodels/meeting_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/tasks/widgets/task_form_widgets.dart';
import 'package:provider/provider.dart';

/// 发起会议预约（对齐任务模块的高级表单弹窗设计）
Future<bool> showMeetingCreateDialog(BuildContext context) async {
  final vm = context.read<MeetingViewModel>();
  final created = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => ChangeNotifierProvider<MeetingViewModel>.value(
      value: vm,
      child: const _CreateMeetingDialog(),
    ),
  );
  return created ?? false;
}

/// 改期（沿用同一套弹窗设计）
Future<bool> showMeetingRescheduleDialog(
  BuildContext context,
  MeetingModel meeting,
) async {
  final vm = context.read<MeetingViewModel>();
  final done = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => ChangeNotifierProvider<MeetingViewModel>.value(
      value: vm,
      child: _RescheduleDialog(meeting: meeting),
    ),
  );
  return done ?? false;
}

class _CreateMeetingDialog extends StatefulWidget {
  const _CreateMeetingDialog();

  @override
  State<_CreateMeetingDialog> createState() => _CreateMeetingDialogState();
}

class _CreateMeetingDialogState extends State<_CreateMeetingDialog> {
  final _title = TextEditingController();
  final _venue = TextEditingController();
  final _agenda = TextEditingController();
  MeetingType _type = MeetingType.group;
  DateTime? _startAt;
  DateTime? _endAt;
  final Set<String> _inviteeIds = {};
  String? _department;
  String? _error;
  bool _submitting = false;

  /// 同一次填表的重试复用同一个幂等键，避免重复建会
  late final String _requestId =
      'mr_${DateTime.now().microsecondsSinceEpoch}';

  static const String _labScope = '实验室';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final base = DateTime(now.year, now.month, now.day, now.hour + 1);
    _startAt = base;
    _endAt = base.add(const Duration(hours: 1));
  }

  List<MeetingMember> _visibleMembers(MeetingViewModel vm) {
    if (!vm.actor.isTeacher) return vm.members;
    final dept = _department;
    if (dept == null || dept.isEmpty) return const [];
    if (dept == _labScope) return vm.members;
    return vm.members.where((m) => m.department == dept).toList();
  }

  @override
  void dispose() {
    _title.dispose();
    _venue.dispose();
    _agenda.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MeetingViewModel>();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final visibleMembers = _visibleMembers(vm);
    final visibleIds = visibleMembers.map((m) => m.id).toSet();
    final selectedInVisible =
        _inviteeIds.where((id) => visibleIds.contains(id)).length;
    final allSelected =
        visibleMembers.isNotEmpty && selectedInVisible == visibleMembers.length;

    return TaskDialogShell(
      title: '发起会议预约',
      subtitle: vm.actor.isTeacher
          ? '部门会议限本部门学生，实验室会议可选两部门学生'
          : '仅可邀请本部门学生',
      busy: _submitting,
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('发送邀请'),
        ),
      ],
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TaskDialogError(message: _error),
          if (vm.actor.isTeacher) ...[
            DropdownButtonFormField<String>(
              initialValue: _department,
              isExpanded: true,
              decoration: const InputDecoration(labelText: '归属范围'),
              hint: const Text('请选择部门或实验室会议'),
              items: const [
                DropdownMenuItem(
                  value: DepartmentConstants.icePhone,
                  child: Text('IcePhone'),
                ),
                DropdownMenuItem(
                  value: DepartmentConstants.weRun,
                  child: Text('WeRun'),
                ),
                DropdownMenuItem(
                  value: _labScope,
                  child: Text('实验室（两部门全体）'),
                ),
              ],
              onChanged: _submitting
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() {
                          _department = value;
                          final allowed = _visibleMembers(vm)
                              .map((m) => m.id)
                              .toSet();
                          _inviteeIds.removeWhere((id) => !allowed.contains(id));
                        });
                      }
                    },
            ),
            const SizedBox(height: 12),
          ],
          DropdownButtonFormField<MeetingType>(
            initialValue: _type,
            isExpanded: true,
            decoration: const InputDecoration(labelText: '会议类型'),
            items: [
              for (final type in MeetingType.values)
                DropdownMenuItem(
                  value: type,
                  child: Text(type.label, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: _submitting
                ? null
                : (value) {
                    if (value != null) setState(() => _type = value);
                  },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            maxLength: 100,
            textInputAction: TextInputAction.next,
            decoration: taskInputDecoration(
              '会议名称',
              hint: '例如：研发部第 12 次组会',
            ),
          ),
          const SizedBox(height: 12),
          TaskDateTimeField(
            label: '开始时间',
            value: _startAt,
            enabled: !_submitting,
            onTap: () async {
              final picked = await pickTaskDateTime(
                context,
                initial: _startAt ?? DateTime.now().add(const Duration(hours: 1)),
              );
              if (picked == null || !mounted) return;
              setState(() {
                _startAt = picked;
                if (_endAt == null || !_endAt!.isAfter(picked)) {
                  _endAt = picked.add(const Duration(hours: 1));
                }
              });
            },
          ),
          const SizedBox(height: 12),
          TaskDateTimeField(
            label: '结束时间',
            value: _endAt,
            enabled: !_submitting,
            onTap: () async {
              final picked = await pickTaskDateTime(
                context,
                initial: _endAt ??
                    (_startAt ?? DateTime.now()).add(const Duration(hours: 1)),
              );
              if (picked == null || !mounted) return;
              setState(() => _endAt = picked);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _venue,
            maxLength: 100,
            textInputAction: TextInputAction.next,
            decoration: taskInputDecoration(
              '地点或线上链接',
              hint: '例如：实验楼 B402',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _agenda,
            maxLines: 4,
            minLines: 2,
            maxLength: 1500,
            decoration: taskInputDecoration(
              '会议议题',
              hint: '会议目标、拟讨论事项与参会准备',
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        '邀请成员',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    if (visibleMembers.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: selectedInVisible > 0
                              ? colors.primaryContainer
                              : colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '$selectedInVisible/${visibleMembers.length}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: selectedInVisible > 0
                                ? colors.onPrimaryContainer
                                : colors.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (visibleMembers.isNotEmpty)
                TextButton.icon(
                  onPressed: _submitting
                      ? null
                      : () => setState(() {
                          if (allSelected) {
                            _inviteeIds.removeAll(visibleIds);
                          } else {
                            _inviteeIds.addAll(visibleIds);
                          }
                        }),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: Icon(
                    allSelected
                        ? Icons.deselect_rounded
                        : Icons.done_all_rounded,
                    size: 16,
                  ),
                  label: Text(allSelected ? '取消全选' : '全选'),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: colors.outlineVariant),
            ),
            child: _buildInviteePicker(
              theme: theme,
              colors: colors,
              vm: vm,
              visibleMembers: visibleMembers,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInviteePicker({
    required ThemeData theme,
    required ColorScheme colors,
    required MeetingViewModel vm,
    required List<MeetingMember> visibleMembers,
  }) {
    if (vm.actor.isTeacher && (_department == null || _department!.isEmpty)) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          '请先选择归属范围后再邀请成员。',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      );
    }
    if (visibleMembers.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          '当前范围暂无可邀请的成员。',
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      );
    }
    final isLab = vm.actor.isTeacher && _department == _labScope;
    if (!isLab) {
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final member in visibleMembers)
            _memberChip(colors, member, showDept: false),
        ],
      );
    }
    final grouped = <String, List<MeetingMember>>{};
    for (final member in visibleMembers) {
      final key = member.department.isEmpty ? '其他' : member.department;
      grouped.putIfAbsent(key, () => []).add(member);
    }
    final entries = grouped.entries.toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < entries.length; i++) ...[
          if (i > 0) ...[
            const SizedBox(height: 10),
            Divider(height: 1, color: colors.outlineVariant),
            const SizedBox(height: 10),
          ],
          _departmentGroup(theme, colors, entries[i].key, entries[i].value),
        ],
      ],
    );
  }

  Widget _departmentGroup(
    ThemeData theme,
    ColorScheme colors,
    String department,
    List<MeetingMember> members,
  ) {
    final ids = members.map((m) => m.id).toSet();
    final groupSelected = members.every((m) => _inviteeIds.contains(m.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                '$department（${members.length}）',
                style: theme.textTheme.labelMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(6),
              onTap: _submitting
                  ? null
                  : () => setState(() {
                      if (groupSelected) {
                        _inviteeIds.removeAll(ids);
                      } else {
                        _inviteeIds.addAll(ids);
                      }
                    }),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  groupSelected ? '取消本组' : '全选本组',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final member in members)
              _memberChip(colors, member, showDept: false),
          ],
        ),
      ],
    );
  }

  Widget _memberChip(
    ColorScheme colors,
    MeetingMember member, {
    required bool showDept,
  }) {
    final selected = _inviteeIds.contains(member.id);
    return FilterChip(
      label: Text(
        showDept ? member.label : member.name,
        overflow: TextOverflow.ellipsis,
      ),
      selected: selected,
      showCheckmark: true,
      checkmarkColor: colors.onPrimaryContainer,
      selectedColor: colors.primaryContainer,
      backgroundColor: colors.surface,
      side: BorderSide(
        color: selected ? colors.primary.withValues(alpha: 0.45) : colors.outlineVariant,
      ),
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      onSelected: _submitting
          ? null
          : (value) => setState(() {
              if (value) {
                _inviteeIds.add(member.id);
              } else {
                _inviteeIds.remove(member.id);
              }
            }),
    );
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final vm = context.read<MeetingViewModel>();
    if (vm.actor.isTeacher && (_department == null || _department!.isEmpty)) {
      setState(() => _error = '请选择归属部门');
      return;
    }
    if (_title.text.trim().isEmpty) {
      setState(() => _error = '请填写会议名称');
      return;
    }
    if (_venue.text.trim().isEmpty) {
      setState(() => _error = '请填写地点或线上链接');
      return;
    }
    if (_agenda.text.trim().isEmpty) {
      setState(() => _error = '请填写议题');
      return;
    }
    if (_startAt == null || _endAt == null) {
      setState(() => _error = '请选择开始与结束时间');
      return;
    }
    if (!_endAt!.isAfter(_startAt!)) {
      setState(() => _error = '结束时间必须晚于开始时间');
      return;
    }
    if (_inviteeIds.isEmpty) {
      setState(() => _error = '请至少选择一位受邀成员');
      return;
    }
    setState(() {
      _error = null;
      _submitting = true;
    });
    final ok = await vm.create(
      title: _title.text.trim(),
      type: _type,
      startAt: _startAt!,
      endAt: _endAt!,
      venue: _venue.text.trim(),
      agenda: _agenda.text.trim(),
      inviteeIds: _inviteeIds.toList(),
      department: vm.actor.isTeacher ? _department : null,
      requestId: _requestId,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _error = vm.actionMessage ?? '提交失败');
    }
  }
}

class _RescheduleDialog extends StatefulWidget {
  final MeetingModel meeting;

  const _RescheduleDialog({required this.meeting});

  @override
  State<_RescheduleDialog> createState() => _RescheduleDialogState();
}

class _RescheduleDialogState extends State<_RescheduleDialog> {
  final _reason = TextEditingController();
  late DateTime _startAt = widget.meeting.startAt;
  late DateTime _endAt = widget.meeting.endAt;
  String? _error;
  bool _submitting = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TaskDialogShell(
      title: '会议改期',
      subtitle: widget.meeting.title,
      busy: _submitting,
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Text('确认改期'),
        ),
      ],
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TaskDialogError(message: _error),
          Text(
            '原时间：${_formatSpan(widget.meeting.startAt)} — ${_formatSpan(widget.meeting.endAt)}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),
          TaskDateTimeField(
            label: '开始时间',
            value: _startAt,
            enabled: !_submitting,
            onTap: () async {
              final picked = await pickTaskDateTime(context, initial: _startAt);
              if (picked == null || !mounted) return;
              setState(() {
                _startAt = picked;
                if (!_endAt.isAfter(picked)) {
                  _endAt = picked.add(const Duration(hours: 1));
                }
              });
            },
          ),
          const SizedBox(height: 12),
          TaskDateTimeField(
            label: '结束时间',
            value: _endAt,
            enabled: !_submitting,
            onTap: () async {
              final picked = await pickTaskDateTime(context, initial: _endAt);
              if (picked == null || !mounted) return;
              setState(() => _endAt = picked);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            maxLines: 3,
            minLines: 2,
            maxLength: 1500,
            decoration: taskInputDecoration('改期原因', hint: '说明为什么改期'),
          ),
        ],
      ),
    );
  }

  String _formatSpan(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final vm = context.read<MeetingViewModel>();
    if (_startAt == widget.meeting.startAt && _endAt == widget.meeting.endAt) {
      setState(() => _error = '新时间与当前安排相同，无需改期');
      return;
    }
    if (!_endAt.isAfter(_startAt)) {
      setState(() => _error = '结束时间必须晚于开始时间');
      return;
    }
    if (_reason.text.trim().isEmpty) {
      setState(() => _error = '请填写改期原因');
      return;
    }
    setState(() {
      _error = null;
      _submitting = true;
    });
    final ok = await vm.reschedule(
      widget.meeting.id,
      startAt: _startAt,
      endAt: _endAt,
      reason: _reason.text.trim(),
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _error = vm.actionMessage ?? '提交失败');
    }
  }
}
