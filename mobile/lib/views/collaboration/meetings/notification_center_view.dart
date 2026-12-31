import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/notification_model.dart';
import 'package:icephone_mobile/viewmodels/meeting_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/notification_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_detail_view.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_widgets.dart';
import 'package:provider/provider.dart';

/// 协作模块消息通知中心
/// 与待办模块职责分离：只展示任务/会议关键变动提醒，点击粗略跳回任务或会议板块
class NotificationCenterView extends StatefulWidget {
  const NotificationCenterView({super.key, this.host, this.onOpenSection});

  /// 可选：直接从会议页打开时复用详情跳转
  final MeetingViewModel? host;

  /// 粗糙跳转回调：`'meeting'` -> 会议页签，`'task'`/`'project'` -> 任务页签
  final ValueChanged<String>? onOpenSection;

  @override
  State<NotificationCenterView> createState() => _NotificationCenterViewState();
}

class _NotificationCenterViewState extends State<NotificationCenterView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<NotificationViewModel>().load();
    });
  }

  Future<void> _tap(AppNotification item) async {
    final vm = context.read<NotificationViewModel>();
    if (item.isRevoked) {
      showMeetingSnack(context, '这条提醒已失效，请以最新安排为准');
      return;
    }
    if (item.isUnread) {
      final ok = await vm.markRead(item.id);
      if (!mounted) return;
      if (!ok) {
        showMeetingSnack(context, vm.errorMessage ?? '该提醒状态已变更，已为你刷新');
        await vm.load();
        return;
      }
    }
    if (!mounted) return;
    final objectType = (item.objectType ?? '').toUpperCase();
    final isMeeting = objectType == 'MEETING' || item.meetingId != null;
    final isTaskOrProject = objectType == 'TASK' ||
        objectType == 'PROJECT' ||
        item.eventType.startsWith('TASK_') ||
        item.eventType.startsWith('PROJECT_');
    final onOpenSection = widget.onOpenSection;
    if (onOpenSection != null) {
      if (isMeeting) {
        onOpenSection('meeting');
        Navigator.of(context).maybePop();
        return;
      }
      if (isTaskOrProject) {
        onOpenSection('task');
        Navigator.of(context).maybePop();
        return;
      }
    }
    final meetingId = item.meetingId;
    final host = widget.host;
    if (meetingId == null || host == null) return;
    if (host.meetingById(meetingId) == null) {
      await host.load();
      if (!mounted) return;
    }
    if (host.meetingById(meetingId) == null) {
      showMeetingSnack(context, '这条会议已不在你的可见范围内');
      return;
    }
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChangeNotifierProvider<MeetingViewModel>.value(
          value: host,
          child: MeetingDetailView(meetingId: meetingId),
        ),
      ),
    );
  }

  Future<void> _markAllRead(NotificationViewModel vm) async {
    final ok = await vm.markAllRead();
    if (!mounted) return;
    if (!ok) {
      showMeetingSnack(context, vm.errorMessage ?? '操作失败，请稍后重试');
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final vm = context.watch<NotificationViewModel>();
    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context, vm),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => vm.load(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: _body(context, vm),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context, NotificationViewModel vm) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: Icon(Icons.arrow_back, size: 20, color: scheme.onSurface),
              ),
              Expanded(
                child: Text(
                  '通知',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: scheme.onSurface,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (vm.unreadCount > 0)
                TextButton(
                  onPressed: vm.isLoading ? null : () => _markAllRead(vm),
                  style: TextButton.styleFrom(
                    foregroundColor: scheme.primary,
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('全部已读'),
                ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8, bottom: 2),
            child: Row(
              children: [
                _filterChip(
                  context,
                  '全部',
                  !vm.unreadOnly,
                  () => vm.load(unreadOnly: false),
                ),
                const SizedBox(width: 7),
                _filterChip(
                  context,
                  '未读 ${vm.unreadCount}',
                  vm.unreadOnly,
                  () => vm.load(unreadOnly: true),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterChip(
    BuildContext context,
    String label,
    bool selected,
    VoidCallback onTap,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
      ),
      selectedColor: scheme.primary,
      backgroundColor: scheme.surfaceContainer,
      side: BorderSide(color: scheme.outlineVariant),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      onSelected: (_) => onTap(),
    );
  }

  List<Widget> _body(BuildContext context, NotificationViewModel vm) {
    if (vm.isLoading && vm.items.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 60),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (vm.errorMessage != null && vm.items.isEmpty) {
      return [
        MeetingNote('通知加载失败：${vm.errorMessage}', tone: MeetingTone.amber),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: () => vm.load(),
            style: meetingOutlineStyle(context),
            child: const Text('重试'),
          ),
        ),
      ];
    }
    if (vm.items.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.only(top: 12),
          child: MeetingEmpty(
            title: '暂无通知',
            subtitle: '任务分派、延期、退回、取消及会议邀请、改期、取消会在这里提醒你。',
          ),
        ),
      ];
    }
    return [
      for (var i = 0; i < vm.items.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        _tile(context, vm.items[i]),
      ],
    ];
  }

  Widget _tile(BuildContext context, AppNotification item) {
    final scheme = Theme.of(context).colorScheme;
    final unread = item.isUnread;
    final revoked = item.isRevoked;
    return Material(
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => _tap(item),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            border: Border.all(
              color: unread
                  ? scheme.primary.withValues(alpha: 0.35)
                  : scheme.outlineVariant,
            ),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: revoked
                      ? scheme.surfaceContainerHigh
                      : unread
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _iconOf(item.eventType),
                  size: 17,
                  color: revoked
                      ? scheme.onSurfaceVariant
                      : unread
                      ? scheme.primary
                      : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.35,
                              fontWeight: unread
                                  ? FontWeight.w700
                                  : FontWeight.w600,
                              color: scheme.onSurface,
                            ),
                          ),
                        ),
                        if (unread)
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.only(left: 6),
                            decoration: BoxDecoration(
                              color: scheme.error,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.body,
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.55,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (item.createdAt != null)
                          meetingStamp(item.createdAt!),
                        if (revoked) '已失效',
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: 10,
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconOf(String eventType) {
    switch (eventType) {
      case 'MEETING_INVITED':
        return Icons.mail_outline;
      case 'MEETING_RESCHEDULED':
        return Icons.update;
      case 'MEETING_CANCELED':
        return Icons.event_busy_outlined;
      case 'PROJECT_ASSIGNED':
        return Icons.folder_shared_outlined;
      case 'TASK_ASSIGNED':
      case 'TASK_REASSIGNED':
        return Icons.assignment_ind_outlined;
      case 'TASK_DELAYED':
        return Icons.schedule_outlined;
      case 'TASK_RETURNED':
        return Icons.assignment_return_outlined;
      case 'TASK_CANCELED':
        return Icons.cancel_outlined;
      default:
        return Icons.notifications_none;
    }
  }
}
