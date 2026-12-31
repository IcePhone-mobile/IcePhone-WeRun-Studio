import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/meeting_model.dart';
import 'package:icephone_mobile/data/repositories/meeting_repository.dart';
import 'package:icephone_mobile/viewmodels/meeting_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_form_view.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_widgets.dart';
import 'package:icephone_mobile/views/common/app_background.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// 会议详情：版式与原型「会议详情」一致
class MeetingDetailView extends StatelessWidget {
  final String meetingId;

  const MeetingDetailView({super.key, required this.meetingId});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final vm = context.watch<MeetingViewModel>();
    final meeting = vm.meetingById(meetingId);

    return AppBackground(
      opacity: 0.1,
      scaleFactor: 0.5,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          titleSpacing: 0,
          iconTheme: IconThemeData(color: scheme.onSurface),
          title: Text(
            '会议详情',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: scheme.onSurface,
              letterSpacing: -0.3,
            ),
          ),
        ),
        body: meeting == null
            ? const Padding(
                padding: EdgeInsets.all(16),
                child: MeetingNote('会议不存在或已不可访问。'),
              )
            : _DetailBody(meeting: meeting),
      ),
    );
  }
}

class _DetailBody extends StatelessWidget {
  final MeetingModel meeting;

  const _DetailBody({required this.meeting});

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MeetingViewModel>();
    final now = DateTime.now();
    final stage = meeting.stageAt(now);
    final me = meeting.inviteeOf(vm.actor.id);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        _details(context, stage),
        if (meeting.canceled)
          MeetingNote('取消原因：${meeting.cancelReason ?? '未填写原因'}'),
        if (me != null) _myParticipation(context, vm, me, stage, now),
        if (_manages(vm)) _attendance(context, vm, stage, now),
        ..._output(context, vm, stage),
        _logs(vm),
      ],
    );
  }

  /// 会议管理权：管理部门负责人限本部门，管理员／教师可跨部门
  bool _manages(MeetingViewModel vm) {
    if (!vm.canManage) return false;
    if (vm.actor.isTeacher) return true;
    final own = vm.actor.department;
    return own.isEmpty || meeting.department == own;
  }

  /// 会议信息卡：阶段与类型标签、标题、议题、关键字段
  Widget _details(BuildContext context, MeetingStage stage) {
    final scheme = Theme.of(context).colorScheme;
    return MeetingPanel(
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            MeetingPill(text: stage.label, tone: stageTone(stage)),
            MeetingPill(text: meeting.type.label),
            if (meeting.needsReconfirm && !meeting.canceled)
              const MeetingPill(text: '已改期', tone: MeetingTone.amber),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          meeting.title,
          style: TextStyle(
            fontSize: 21,
            height: 1.35,
            fontWeight: FontWeight.w800,
            color: scheme.onSurface,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          meeting.agenda,
          style: TextStyle(
            fontSize: 12,
            height: 1.55,
            color: scheme.onSurfaceVariant,
          ),
        ),
        MeetingKv(
          rows: [
            ('时间', meetingSpan(meeting)),
            ('地点或链接', meeting.venue),
            ('组织方', meeting.department),
            ('签到窗口', '从会议开始到会议结束'),
            (
              '会后要求',
              meeting.type.requiresOutput
                  ? '需提交${meeting.type.outputTitle}；纪要可选'
                  : '纪要与行动项按需填写',
            ),
          ],
        ),
      ],
    );
  }

  /// 我的参会：状态标签与可用操作
  Widget _myParticipation(
    BuildContext context,
    MeetingViewModel vm,
    MeetingInvitee me,
    MeetingStage stage,
    DateTime now,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final status = me.attendance;
    final ended = stage == MeetingStage.ended;
    final notEnded = stage == MeetingStage.upcoming ||
        stage == MeetingStage.checkin;

    String label;
    if (meeting.canceled) {
      label = '邀请已撤回';
    } else if (notEnded && me.response == MeetingResponse.invited) {
      label = '待回应';
    } else if (stage == MeetingStage.upcoming &&
        me.response == MeetingResponse.accepted) {
      label = '已确认';
    } else {
      label = status.label;
    }

    final buttons = <Widget>[];
    if (!meeting.canceled) {
      if (!ended && me.response == MeetingResponse.invited) {
        buttons.add(
          FilledButton(
            onPressed: () => _respond(context, vm, MeetingResponse.accepted),
            style: meetingPrimaryStyle(context),
            child: Text(meeting.needsReconfirm ? '重新确认参加' : '接受邀请'),
          ),
        );
      }
      if (meeting.startAt.isAfter(now) &&
          me.response != MeetingResponse.leave) {
        buttons.add(
          OutlinedButton(
            onPressed: () => _leave(context, vm),
            style: meetingOutlineStyle(context),
            child: const Text('登记请假'),
          ),
        );
      }
      if (stage == MeetingStage.checkin &&
          me.response == MeetingResponse.accepted &&
          me.signedAt == null) {
        buttons.add(
          FilledButton.icon(
            onPressed: () => _checkIn(context, vm),
            icon: const Icon(Icons.check_circle_outline, size: 16),
            label: const Text('现在签到'),
            style: meetingPrimaryStyle(context),
          ),
        );
      }
      if (ended &&
          (status == AttendanceStatus.absent ||
              status == AttendanceStatus.makeupRejected)) {
        buttons.add(
          FilledButton(
            onPressed: () => _requestMakeup(context, vm),
            style: meetingPrimaryStyle(context),
            child: Text(
              status == AttendanceStatus.makeupRejected ? '重新申请补签' : '申请补签',
            ),
          ),
        );
      }
    }

    final makeup = me.makeup;
    return MeetingPanel(
      title: '我的参会',
      trailing: MeetingPill(
        text: label,
        tone: meeting.canceled ? MeetingTone.gray : attendanceTone(status),
      ),
      children: [
        if (makeup != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
              [
                '原始签到：未签到',
                '补签申请：${makeup.reason}',
                if ((makeup.decisionReason ?? '').isNotEmpty)
                  '审批说明：${makeup.decisionReason}',
              ].join('\n'),
              style: TextStyle(
                fontSize: 12,
                height: 1.55,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ),
        if (buttons.isNotEmpty)
          Wrap(spacing: 6, runSpacing: 6, children: buttons),
      ],
    );
  }

  /// 负责人：出席与补签
  Widget _attendance(
    BuildContext context,
    MeetingViewModel vm,
    MeetingStage stage,
    DateTime now,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final admin = <Widget>[];
    if (!meeting.canceled && meeting.startAt.isAfter(now)) {
      admin.add(
        OutlinedButton(
          onPressed: () => _reschedule(context, vm),
          style: meetingOutlineStyle(context),
          child: const Text('改期'),
        ),
      );
      admin.add(
        OutlinedButton(
          onPressed: () => _cancel(context, vm),
          style: meetingOutlineStyle(context, color: scheme.error),
          child: const Text('取消会议'),
        ),
      );
    }
    if (stage == MeetingStage.ended && meeting.output == null) {
      admin.add(
        FilledButton.icon(
          onPressed: () => _submitOutput(context, vm),
          icon: const Icon(Icons.description_outlined, size: 16),
          label: Text('提交${meeting.type.outputTitle}'),
          style: meetingPrimaryStyle(context),
        ),
      );
    }

    return MeetingPanel(
      title: '出席与补签',
      trailing: meeting.canceled
          ? const MeetingPill(text: '不计入统计')
          : Text(
              '应到 ${meeting.expectedCount} · 正常 ${meeting.signedCount} · '
              '补签 ${meeting.makeupApprovedCount}',
              style: TextStyle(fontSize: 12, color: scheme.onSurfaceVariant),
            ),
      children: [
        for (final invitee in meeting.invitees)
          _attendeeRow(context, vm, invitee),
        if (admin.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Wrap(spacing: 6, runSpacing: 6, children: admin),
          ),
      ],
    );
  }

  Widget _attendeeRow(
    BuildContext context,
    MeetingViewModel vm,
    MeetingInvitee invitee,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final status = invitee.attendance;
    final reason = invitee.makeup?.reason;
    final pending = status == AttendanceStatus.makeupPending;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      invitee.name,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    MeetingPill(
                      text: status.label,
                      tone: attendanceTone(status),
                    ),
                  ],
                ),
                if (reason != null && reason.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      reason,
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (pending && !meeting.canceled) ...[
            const SizedBox(width: 6),
            FilledButton(
              onPressed: () => _decideMakeup(
                context,
                vm,
                invitee.userId,
                approve: true,
              ),
              style: meetingPrimaryStyle(context),
              child: const Text('通过'),
            ),
            const SizedBox(width: 6),
            OutlinedButton(
              onPressed: () => _decideMakeup(
                context,
                vm,
                invitee.userId,
                approve: false,
              ),
              style: meetingOutlineStyle(context),
              child: const Text('退回'),
            ),
          ],
        ],
      ),
    );
  }

  /// 会后产出
  List<Widget> _output(
    BuildContext context,
    MeetingViewModel vm,
    MeetingStage stage,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final output = meeting.output;
    if (output != null) {
      return [
        MeetingPanel(
          title: meeting.type.outputTitle,
          trailing: const MeetingPill(
            text: '已归档',
            tone: MeetingTone.teal,
          ),
          children: [
            Text(
              output.content.isEmpty ? '未填写' : output.content,
              style: TextStyle(
                fontSize: 12,
                height: 1.55,
                color: scheme.onSurfaceVariant,
              ),
            ),
            MeetingKv(
              rows: [
                ('会议纪要', output.minutes.isEmpty ? '未填写' : output.minutes),
                ('会后行动', output.actions.isEmpty ? '未填写' : output.actions),
                (
                  '归档时间',
                  DateFormat('MM-dd HH:mm').format(output.submittedAt),
                ),
              ],
            ),
          ],
        ),
      ];
    }
    if (meeting.canceled || stage != MeetingStage.ended) return const [];
    if (!meeting.type.requiresOutput) return const [];
    return [MeetingNote('${meeting.type.outputTitle}尚未归档。')];
  }

  /// 变更记录
  Widget _logs(MeetingViewModel vm) {
    if (meeting.logs.isEmpty) return const SizedBox.shrink();
    final visible = _manages(vm)
        ? meeting.logs
        : meeting.logs.where((log) => _visibleLog(log, vm.actor)).toList();
    if (visible.isEmpty) return const SizedBox.shrink();
    return MeetingPanel(
      title: '变更记录',
      children: [MeetingTimeline(logs: visible)],
    );
  }

  /// 成员只看与自己相关的签到、请假与补签结果，负责人看全部
  bool _visibleLog(MeetingLog log, MeetingActor actor) {
    if (log.label == '补签通过' || log.label == '补签退回') {
      return log.detail.startsWith('${actor.name}：');
    }
    const own = {'提交补签', '会议签到', '登记请假', '接受会议邀请'};
    if (own.contains(log.label)) return log.actorId == actor.id;
    return false;
  }

  Future<void> _respond(
    BuildContext context,
    MeetingViewModel vm,
    MeetingResponse response,
  ) async {
    final ok = await vm.respond(meeting.id, response);
    if (!context.mounted) return;
    showMeetingSnack(
      context,
      ok ? '已接受邀请。签到窗口开放后可签到。' : (vm.actionMessage ?? '操作失败'),
    );
  }

  Future<void> _leave(BuildContext context, MeetingViewModel vm) async {
    final reason = await showMeetingTextDialog(
      context,
      title: '登记请假',
      hint: '说明请假原因，例如课程冲突',
      confirmText: '提交',
    );
    if (reason == null || !context.mounted) return;
    final ok = await vm.respond(
      meeting.id,
      MeetingResponse.leave,
      reason: reason,
    );
    if (!context.mounted) return;
    showMeetingSnack(context, ok ? '已登记请假' : (vm.actionMessage ?? '操作失败'));
  }

  Future<void> _checkIn(BuildContext context, MeetingViewModel vm) async {
    final ok = await vm.checkIn(meeting.id);
    if (!context.mounted) return;
    showMeetingSnack(context, ok ? '签到成功。' : (vm.actionMessage ?? '操作失败'));
  }

  Future<void> _requestMakeup(
    BuildContext context,
    MeetingViewModel vm,
  ) async {
    final reason = await showMeetingTextDialog(
      context,
      title: '申请补签',
      hint: '说明未签到的原因',
      confirmText: '提交',
    );
    if (reason == null || !context.mounted) return;
    final ok = await vm.requestMakeup(meeting.id, reason: reason);
    if (!context.mounted) return;
    showMeetingSnack(
      context,
      ok ? '补签申请已提交' : (vm.actionMessage ?? '操作失败'),
    );
  }

  Future<void> _decideMakeup(
    BuildContext context,
    MeetingViewModel vm,
    String inviteeId, {
    required bool approve,
  }) async {
    String? reason;
    if (!approve) {
      reason = await showMeetingTextDialog(
        context,
        title: '退回补签',
        hint: '说明退回原因',
        confirmText: '退回',
      );
      if (reason == null || !context.mounted) return;
    }
    final ok = await vm.decideMakeup(
      meeting.id,
      inviteeId,
      approve: approve,
      reason: reason,
    );
    if (!context.mounted) return;
    showMeetingSnack(
      context,
      ok ? (approve ? '已通过补签' : '已退回补签') : (vm.actionMessage ?? '操作失败'),
    );
  }

  Future<void> _reschedule(BuildContext context, MeetingViewModel vm) async {
    final ok = await showMeetingRescheduleDialog(context, meeting);
    if (!context.mounted) return;
    showMeetingSnack(context, ok ? '已改期并同步邀请' : (vm.actionMessage ?? '操作失败'));
  }

  Future<void> _cancel(BuildContext context, MeetingViewModel vm) async {
    final reason = await showMeetingTextDialog(
      context,
      title: '取消会议',
      hint: '说明取消原因',
      confirmText: '确认取消',
    );
    if (reason == null || !context.mounted) return;
    final ok = await vm.cancel(meeting.id, reason: reason);
    if (!context.mounted) return;
    showMeetingSnack(context, ok ? '会议已取消' : (vm.actionMessage ?? '操作失败'));
  }

  Future<void> _submitOutput(BuildContext context, MeetingViewModel vm) async {
    final result = await showDialog<_OutputDraft>(
      context: context,
      builder: (_) => _OutputDialog(
        typeLabel: meeting.type.outputTitle,
        requiresContent: meeting.type.requiresOutput,
      ),
    );
    if (result == null || !context.mounted) return;
    final ok = await vm.submitOutput(
      meeting.id,
      content: result.content,
      minutes: result.minutes,
      actions: result.actions,
    );
    if (!context.mounted) return;
    showMeetingSnack(context, ok ? '产出已归档' : (vm.actionMessage ?? '操作失败'));
  }
}

class _OutputDraft {
  final String content;
  final String minutes;
  final String actions;

  const _OutputDraft(this.content, this.minutes, this.actions);
}

class _OutputDialog extends StatefulWidget {
  final String typeLabel;
  final bool requiresContent;

  const _OutputDialog({required this.typeLabel, required this.requiresContent});

  @override
  State<_OutputDialog> createState() => _OutputDialogState();
}

class _OutputDialogState extends State<_OutputDialog> {
  final _content = TextEditingController();
  final _minutes = TextEditingController();
  final _actions = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _content.dispose();
    _minutes.dispose();
    _actions.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return MeetingDialogShell(
      title: '提交${widget.typeLabel}',
      fields: [
        MeetingFieldLabel(widget.typeLabel),
        TextField(
          controller: _content,
          maxLines: 4,
          minLines: 3,
          maxLength: 1500,
          style: const TextStyle(fontSize: 13, height: 1.5),
          decoration: meetingInputDecoration(
            context,
            hint: widget.requiresContent ? '必填' : '选填',
          ),
        ),
        const SizedBox(height: 10),
        const MeetingFieldLabel('会议纪要（选填）'),
        TextField(
          controller: _minutes,
          maxLines: 2,
          minLines: 2,
          maxLength: 1500,
          style: const TextStyle(fontSize: 13, height: 1.5),
          decoration: meetingInputDecoration(context),
        ),
        const SizedBox(height: 10),
        const MeetingFieldLabel('会后行动（选填）'),
        TextField(
          controller: _actions,
          maxLines: 2,
          minLines: 2,
          maxLength: 1500,
          style: const TextStyle(fontSize: 13, height: 1.5),
          decoration: meetingInputDecoration(context),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              _error!,
              style: TextStyle(fontSize: 12, color: scheme.error),
            ),
          ),
      ],
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          style: meetingOutlineStyle(context),
          child: const Text('返回'),
        ),
        FilledButton(
          onPressed: _submit,
          style: meetingPrimaryStyle(context),
          child: const Text('提交归档'),
        ),
      ],
    );
  }

  void _submit() {
    final content = _content.text.trim();
    final minutes = _minutes.text.trim();
    final actions = _actions.text.trim();
    if (widget.requiresContent && content.isEmpty) {
      setState(() => _error = '请填写${widget.typeLabel}正文');
      return;
    }
    if (!widget.requiresContent &&
        content.isEmpty &&
        minutes.isEmpty &&
        actions.isEmpty) {
      setState(() => _error = '至少填写一项内容');
      return;
    }
    Navigator.of(context).pop(_OutputDraft(content, minutes, actions));
  }
}
