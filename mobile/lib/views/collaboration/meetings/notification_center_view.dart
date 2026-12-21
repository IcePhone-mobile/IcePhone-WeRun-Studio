import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/notification_model.dart';
import 'package:icephone_mobile/viewmodels/meeting_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/notification_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_detail_view.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_widgets.dart';
import 'package:provider/provider.dart';

/// 协作 · 会议 · 通知中心
/// 文案由服务端固定模板下发，这里只展示与标记已读；已读不代表已处理
class NotificationCenterView extends StatefulWidget {
  const NotificationCenterView({super.key, this.host});

  /// 会议页传入，点击会议类通知可直接打开同一份详情
  final MeetingViewModel? host;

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
    if (item.isUnread) await vm.markRead(item.id);
    if (!mounted) return;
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

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<NotificationViewModel>();
    return Scaffold(
      backgroundColor: MeetingColors.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(vm),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => vm.load(),
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: _body(vm),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(NotificationViewModel vm) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconButton(
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(
                  Icons.arrow_back,
                  size: 20,
                  color: MeetingColors.ink,
                ),
              ),
              const Expanded(
                child: Text(
                  '通知',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: MeetingColors.ink,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              if (vm.unreadCount > 0)
                TextButton(
                  onPressed: vm.isLoading ? null : vm.markAllRead,
                  style: TextButton.styleFrom(
                    foregroundColor: MeetingColors.primary,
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
                _filterChip('全部', !vm.unreadOnly, () => vm.load(unreadOnly: false)),
                const SizedBox(width: 7),
                _filterChip(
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

  Widget _filterChip(String label, bool selected, VoidCallback onTap) {
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 11.5,
        fontWeight: FontWeight.w700,
        color: selected ? Colors.white : MeetingColors.sub,
      ),
      selectedColor: MeetingColors.primary,
      backgroundColor: MeetingColors.card,
      side: const BorderSide(color: MeetingColors.line),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      onSelected: (_) => onTap(),
    );
  }

  List<Widget> _body(NotificationViewModel vm) {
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
            style: meetingOutlineStyle(),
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
            subtitle: '会议邀请、改期和取消会在这里提醒你。',
          ),
        ),
      ];
    }
    return [
      for (var i = 0; i < vm.items.length; i++) ...[
        if (i > 0) const SizedBox(height: 8),
        _tile(vm.items[i]),
      ],
    ];
  }

  Widget _tile(AppNotification item) {
    final unread = item.isUnread;
    final revoked = item.isRevoked;
    return Material(
      color: MeetingColors.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => _tap(item),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            border: Border.all(
              color: unread ? MeetingColors.primaryLine : MeetingColors.line,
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
                      ? MeetingColors.soft
                      : unread
                      ? MeetingColors.primarySoft
                      : MeetingColors.soft,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  _iconOf(item.eventType),
                  size: 17,
                  color: revoked
                      ? MeetingColors.muted
                      : unread
                      ? MeetingColors.primary
                      : MeetingColors.sub,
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
                              color: MeetingColors.ink,
                            ),
                          ),
                        ),
                        if (unread)
                          Container(
                            width: 6,
                            height: 6,
                            margin: const EdgeInsets.only(left: 6),
                            decoration: const BoxDecoration(
                              color: MeetingColors.bad,
                              shape: BoxShape.circle,
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.body,
                      style: const TextStyle(
                        fontSize: 11,
                        height: 1.55,
                        color: MeetingColors.muted,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      [
                        if (item.createdAt != null)
                          meetingStamp(item.createdAt!),
                        if (revoked) '已失效',
                      ].join(' · '),
                      style: const TextStyle(
                        fontSize: 10,
                        color: MeetingColors.faint,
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
      default:
        return Icons.notifications_none;
    }
  }
}
