import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/meeting_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/viewmodels/meeting_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_widgets.dart';
import 'package:provider/provider.dart';

/// 发起会议预约（原型里的弹窗表单）
Future<bool> showMeetingCreateDialog(BuildContext context) async {
  final vm = context.read<MeetingViewModel>();
  final created = await showDialog<bool>(
    context: context,
    builder: (_) => ChangeNotifierProvider<MeetingViewModel>.value(
      value: vm,
      child: const _CreateMeetingDialog(),
    ),
  );
  return created ?? false;
}

/// 改期（沿用同一套弹窗样式）
Future<bool> showMeetingRescheduleDialog(
  BuildContext context,
  MeetingModel meeting,
) async {
  final vm = context.read<MeetingViewModel>();
  final done = await showDialog<bool>(
    context: context,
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
  String _department = DepartmentConstants.weRun;
  String? _error;
  bool _submitting = false;

  /// 同一次填表的重试复用同一个幂等键，避免重复建会
  late final String _requestId =
      'mr_${DateTime.now().microsecondsSinceEpoch}';

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final base = DateTime(now.year, now.month, now.day, now.hour + 1);
    _startAt = base;
    _endAt = base.add(const Duration(hours: 1));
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
    return MeetingDialogShell(
      title: '发起会议预约',
      fields: [
        const MeetingFieldLabel('会议名称'),
        TextField(
          controller: _title,
          maxLength: 100,
          style: const TextStyle(fontSize: 13),
          decoration: meetingInputDecoration(hint: '例如：研发部第 12 次组会'),
        ),
        const SizedBox(height: 10),
        const MeetingFieldLabel('会议类型'),
        DropdownButtonFormField<MeetingType>(
          initialValue: _type,
          isDense: true,
          style: const TextStyle(fontSize: 13, color: MeetingColors.ink),
          decoration: meetingInputDecoration(),
          items: [
            for (final type in MeetingType.values)
              DropdownMenuItem(value: type, child: Text(type.label)),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _type = value);
          },
        ),
        const SizedBox(height: 10),
        _timeField(context,
          label: '开始时间',
          value: _startAt,
          onPick: (picked) => setState(() {
            _startAt = picked;
            if (_endAt == null || !_endAt!.isAfter(picked)) {
              _endAt = picked.add(const Duration(hours: 1));
            }
          }),
        ),
        const SizedBox(height: 10),
        _timeField(context,
          label: '结束时间',
          value: _endAt,
          onPick: (picked) => setState(() => _endAt = picked),
        ),
        const SizedBox(height: 10),
        const MeetingFieldLabel('地点或线上链接'),
        TextField(
          controller: _venue,
          maxLength: 100,
          style: const TextStyle(fontSize: 13),
          decoration: meetingInputDecoration(hint: '例如：实验楼 B402'),
        ),
        const SizedBox(height: 10),
        if (vm.actor.isTeacher) ...[
          const MeetingFieldLabel('归属部门'),
          DropdownButtonFormField<String>(
            initialValue: _department,
            isDense: true,
            style: const TextStyle(fontSize: 13, color: MeetingColors.ink),
            decoration: meetingInputDecoration(),
            items: [
              for (final dept in DepartmentConstants.studentOrganizations)
                DropdownMenuItem(value: dept, child: Text(dept)),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _department = value);
            },
          ),
          const SizedBox(height: 10),
        ],
        const MeetingFieldLabel('邀请成员（至少一人）'),
        Container(
          decoration: BoxDecoration(
            color: MeetingColors.card,
            border: Border.all(color: MeetingColors.lineStrong),
            borderRadius: BorderRadius.circular(9),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          child: vm.members.isEmpty
              ? const Padding(
                  padding: EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    '暂无可邀请的成员',
                    style: TextStyle(fontSize: 12, color: MeetingColors.muted),
                  ),
                )
              : Column(
                  children: [
                    for (final member in vm.members)
                      InkWell(
                        onTap: () => setState(() {
                          if (_inviteeIds.contains(member.id)) {
                            _inviteeIds.remove(member.id);
                          } else {
                            _inviteeIds.add(member.id);
                          }
                        }),
                        child: Row(
                          children: [
                            Checkbox(
                              value: _inviteeIds.contains(member.id),
                              activeColor: MeetingColors.primary,
                              visualDensity: VisualDensity.compact,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              onChanged: (checked) => setState(() {
                                if (checked == true) {
                                  _inviteeIds.add(member.id);
                                } else {
                                  _inviteeIds.remove(member.id);
                                }
                              }),
                            ),
                            Expanded(
                              child: Text(
                                member.label,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: MeetingColors.ink,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
        ),
        const SizedBox(height: 10),
        const MeetingFieldLabel('议题'),
        TextField(
          controller: _agenda,
          maxLines: 4,
          minLines: 3,
          maxLength: 1500,
          style: const TextStyle(fontSize: 13, height: 1.5),
          decoration: meetingInputDecoration(hint: '会议目标、拟讨论事项与参会准备'),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _error!,
              style: const TextStyle(fontSize: 12, color: MeetingColors.bad),
            ),
          ),
      ],
      actions: [
        OutlinedButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(false),
          style: meetingOutlineStyle(),
          child: const Text('返回'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          style: meetingPrimaryStyle(),
          child: _submitting
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('发送邀请'),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final vm = context.read<MeetingViewModel>();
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
    return MeetingDialogShell(
      title: '会议改期',
      fields: [
        Text(
          widget.meeting.title,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: MeetingColors.ink,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          '原时间：${meetingDateTime(widget.meeting.startAt)} — '
          '${meetingDateTime(widget.meeting.endAt)}',
          style: const TextStyle(fontSize: 11, color: MeetingColors.muted),
        ),
        const SizedBox(height: 10),
        _timeField(context,
          label: '开始时间',
          value: _startAt,
          onPick: (picked) => setState(() {
            _startAt = picked;
            if (!_endAt.isAfter(picked)) {
              _endAt = picked.add(const Duration(hours: 1));
            }
          }),
        ),
        const SizedBox(height: 10),
        _timeField(context,
          label: '结束时间',
          value: _endAt,
          onPick: (picked) => setState(() => _endAt = picked),
        ),
        const SizedBox(height: 10),
        const MeetingFieldLabel('改期原因'),
        TextField(
          controller: _reason,
          maxLines: 3,
          minLines: 3,
          maxLength: 1500,
          style: const TextStyle(fontSize: 13, height: 1.5),
          decoration: meetingInputDecoration(hint: '说明为什么改期'),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _error!,
              style: const TextStyle(fontSize: 12, color: MeetingColors.bad),
            ),
          ),
      ],
      actions: [
        OutlinedButton(
          onPressed: _submitting
              ? null
              : () => Navigator.of(context).pop(false),
          style: meetingOutlineStyle(),
          child: const Text('返回'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          style: meetingPrimaryStyle(),
          child: _submitting
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Text('确认改期'),
        ),
      ],
    );
  }

  Future<void> _submit() async {
    final vm = context.read<MeetingViewModel>();
    if (_startAt == widget.meeting.startAt && _endAt == widget.meeting.endAt) {
      setState(() => _error = '新时间与当前安排相同，无需改期');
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

Widget _timeField(
  BuildContext context, {
  required String label,
  required DateTime? value,
  required ValueChanged<DateTime> onPick,
}) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      MeetingFieldLabel(label),
      InkWell(
        onTap: () => _pickDateTime(context, value, onPick),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
          decoration: BoxDecoration(
            color: MeetingColors.card,
            border: Border.all(color: MeetingColors.lineStrong),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  value == null ? '请选择' : meetingDateTime(value),
                  style: TextStyle(
                    fontSize: 13,
                    color: value == null
                        ? MeetingColors.faint
                        : MeetingColors.ink,
                  ),
                ),
              ),
              const Icon(
                Icons.event_outlined,
                size: 15,
                color: MeetingColors.faint,
              ),
            ],
          ),
        ),
      ),
    ],
  );
}

Future<void> _pickDateTime(
  BuildContext context,
  DateTime? initial,
  ValueChanged<DateTime> onPick,
) async {
  final now = DateTime.now();
  final base = initial ?? now.add(const Duration(days: 1));
  final date = await showDatePicker(
    context: context,
    initialDate: base.isBefore(now) ? now : base,
    firstDate: DateTime(now.year, now.month, now.day),
    lastDate: now.add(const Duration(days: 365)),
  );
  if (date == null || !context.mounted) return;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(base),
  );
  if (time == null) return;
  onPick(DateTime(date.year, date.month, date.day, time.hour, time.minute));
}
