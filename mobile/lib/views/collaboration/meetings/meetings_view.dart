import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/mock/mock_meeting_repository.dart';
import 'package:icephone_mobile/data/models/meeting_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/meeting_repository.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/meeting_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/notification_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_detail_view.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_form_view.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_stats_view.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_widgets.dart';
import 'package:icephone_mobile/views/collaboration/meetings/notification_center_view.dart';
import 'package:provider/provider.dart';

/// 读取可选的 Provider：独立预览时允许没有登录态与仓储
T? _maybeRead<T>(BuildContext context) {
  try {
    return Provider.of<T>(context, listen: false);
  } catch (_) {
    return null;
  }
}

/// 协作 · 会议
/// 版式与 docs/prototypes/lab-workspace 的「会议预约」严格对齐
class CollaborationMeetingsView extends StatefulWidget {
  const CollaborationMeetingsView({super.key});

  @override
  State<CollaborationMeetingsView> createState() =>
      _CollaborationMeetingsViewState();
}

class _CollaborationMeetingsViewState extends State<CollaborationMeetingsView> {
  late final MeetingViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    final user = _maybeRead<AuthViewModel>(context)?.currentUser;
    final isTeacher = user?.role.isTeacher ?? false;
    final actor = MeetingActor(
      id: user?.id ?? 'guest',
      name: user?.name ?? '未登录',
      department: user?.department ?? '',
      // 会议管理权：部门负责人限本部门，管理员／教师可跨部门
      canManage: (user?.isDepartmentLead ?? false) || isTeacher,
      isTeacher: isTeacher,
    );
    _viewModel = MeetingViewModel(
      repository:
          _maybeRead<IMeetingRepository>(context) ?? MockMeetingRepository(),
      actor: actor,
    )..load();
    // 进入会议页顺带拉一次未读数，失败不阻塞
    _maybeRead<NotificationViewModel>(context)?.refreshUnreadCount();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider<MeetingViewModel>.value(
      value: _viewModel,
      child: const _MeetingsBody(),
    );
  }
}

class _MeetingsBody extends StatelessWidget {
  const _MeetingsBody();

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<MeetingViewModel>();
    return RefreshIndicator(
      onRefresh: vm.load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          _head(context, vm),
          ..._content(context, vm),
        ],
      ),
    );
  }

  Widget _head(BuildContext context, MeetingViewModel vm) {
    final subtitle = vm.canManage
        ? '${vm.actor.department.isEmpty ? '本部门' : vm.actor.department} · 组织与管理'
        : '我的会议邀请、签到和产出';
    NotificationViewModel? inbox;
    try {
      inbox = context.watch<NotificationViewModel>();
    } catch (_) {
      inbox = null;
    }
    final unread = inbox?.unreadCount ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Expanded(
                child: Text(
                  '会议预约',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    height: 1.3,
                    color: MeetingColors.ink,
                    letterSpacing: -0.4,
                  ),
                ),
              ),
              if (inbox != null)
                _bell(context, vm, unread),
              if (vm.canManage)
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 2),
                  child: FilledButton.icon(
                    onPressed: () => _openCreate(context, vm),
                    icon: const Icon(Icons.add, size: 15),
                    label: const Text('发起预约'),
                    style: meetingPrimaryStyle(),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              Expanded(
                child: Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.4,
                    color: MeetingColors.muted,
                  ),
                ),
              ),
              if (vm.canManage)
                TextButton(
                  onPressed: () => _openStats(context, vm),
                  style: TextButton.styleFrom(
                    foregroundColor: MeetingColors.primary,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    minimumSize: const Size(0, 28),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('部门统计 ›'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bell(BuildContext context, MeetingViewModel vm, int unread) {
    return IconButton(
      onPressed: () => _openNotifications(context, vm),
      padding: const EdgeInsets.only(right: 2, left: 6),
      constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
      icon: Stack(
        clipBehavior: Clip.none,
        children: [
          const Icon(
            Icons.notifications_none,
            size: 21,
            color: MeetingColors.sub,
          ),
          if (unread > 0)
            Positioned(
              right: -4,
              top: -3,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                constraints: const BoxConstraints(minWidth: 14),
                decoration: BoxDecoration(
                  color: MeetingColors.bad,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  unread > 99 ? '99+' : '$unread',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 9,
                    height: 1.3,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
        ],
      ),
      tooltip: '通知',
    );
  }

  void _openNotifications(BuildContext context, MeetingViewModel vm) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider<MeetingViewModel>.value(
          value: vm,
          child: NotificationCenterView(host: vm),
        ),
      ),
    );
  }

  void _openStats(BuildContext context, MeetingViewModel vm) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider<MeetingViewModel>.value(
          value: vm,
          child: MeetingStatsView(
            repository: vm.repository,
            actor: vm.actor,
            host: vm,
          ),
        ),
      ),
    );
  }

  List<Widget> _content(BuildContext context, MeetingViewModel vm) {
    if (vm.isLoading && vm.meetings.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (vm.errorMessage != null && vm.meetings.isEmpty) {
      return [
        MeetingNote('加载失败：${vm.errorMessage}', tone: MeetingTone.amber),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: vm.load,
            style: meetingOutlineStyle(),
            child: const Text('重试'),
          ),
        ),
      ];
    }

    final now = DateTime.now();
    final visible = vm.meetings;
    final live = visible
        .where((m) => !m.canceled && m.endAt.isAfter(now))
        .toList()
      ..sort((a, b) => a.startAt.compareTo(b.startAt));
    final history = visible.where((m) => !live.contains(m)).toList()
      ..sort((a, b) => b.startAt.compareTo(a.startAt));

    return [
      MeetingSectionTitle(title: '进行中与即将开始', trailing: '${live.length} 场'),
      if (live.isEmpty)
        const MeetingEmpty(title: '暂无即将开始的会议')
      else
        ..._tiles(context, vm, live),
      const SizedBox(height: 8),
      MeetingSectionTitle(title: '历史与取消', trailing: '${history.length} 场'),
      if (history.isEmpty)
        const MeetingEmpty(title: '暂无历史会议')
      else
        ..._tiles(context, vm, history),
    ];
  }

  List<Widget> _tiles(
    BuildContext context,
    MeetingViewModel vm,
    List<MeetingModel> meetings,
  ) {
    final now = DateTime.now();
    return [
      for (var i = 0; i < meetings.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        _tile(context, vm, meetings[i], now),
      ],
    ];
  }

  Widget _tile(
    BuildContext context,
    MeetingViewModel vm,
    MeetingModel meeting,
    DateTime now,
  ) {
    final stage = meeting.stageAt(now);
    final me = meeting.inviteeOf(vm.actor.id);
    final pending =
        me != null &&
        me.response == MeetingResponse.invited &&
        !meeting.canceled &&
        meeting.endAt.isAfter(now);
    final tag = pending
        ? (meeting.needsReconfirm ? '改期待确认' : '待回应')
        : stage.label;
    return MeetingItemTile(
      tone: stageTone(stage),
      title: meeting.title,
      source: '${meeting.type.label} · ${meeting.venue}',
      meta: meetingRange(meeting),
      tag: tag,
      tagTone: stageTone(stage),
      onTap: () => _openDetail(context, vm, meeting.id),
    );
  }

  Future<void> _openCreate(BuildContext context, MeetingViewModel vm) async {
    await vm.loadMembers();
    if (!context.mounted) return;
    final created = await showMeetingCreateDialog(context);
    if (created && context.mounted) {
      showMeetingSnack(context, '邀请已发出');
    }
  }

  void _openDetail(BuildContext context, MeetingViewModel vm, String id) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider<MeetingViewModel>.value(
          value: vm,
          child: MeetingDetailView(meetingId: id),
        ),
      ),
    );
  }
}
