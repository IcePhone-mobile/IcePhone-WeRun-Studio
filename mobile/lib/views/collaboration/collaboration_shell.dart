import 'package:flutter/material.dart';
import 'package:icephone_mobile/viewmodels/notification_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meetings_view.dart';
import 'package:icephone_mobile/views/collaboration/meetings/notification_center_view.dart';
import 'package:icephone_mobile/views/collaboration/tasks/tasks_view.dart';
import 'package:icephone_mobile/views/collaboration/todo/todo_view.dart';
import 'package:provider/provider.dart';

enum _CollaborationTab {
  todo('待办', CollaborationTodoView()),
  tasks('任务', CollaborationTasksView()),
  meetings('会议', CollaborationMeetingsView());

  const _CollaborationTab(this.label, this.page);

  final String label;
  final Widget page;
}

class CollaborationShell extends StatefulWidget {
  const CollaborationShell({super.key});

  @override
  State<CollaborationShell> createState() => _CollaborationShellState();
}

class _CollaborationShellState extends State<CollaborationShell>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: _CollaborationTab.values.length,
      initialIndex: _CollaborationTab.todo.index,
      vsync: this,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _maybeReadNotificationVm(context)?.refreshUnreadCount();
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  NotificationViewModel? _maybeReadNotificationVm(BuildContext context) {
    try {
      return Provider.of<NotificationViewModel>(context, listen: false);
    } catch (_) {
      return null;
    }
  }

  NotificationViewModel? _maybeWatchNotificationVm(BuildContext context) {
    try {
      return Provider.of<NotificationViewModel>(context);
    } catch (_) {
      return null;
    }
  }

  Future<void> _openNotifications() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NotificationCenterView(
          onOpenSection: (section) {
            if (!mounted) return;
            final target = section == 'meeting'
                ? _CollaborationTab.meetings.index
                : _CollaborationTab.tasks.index;
            _tabController.animateTo(target);
          },
        ),
      ),
    );
    if (!mounted) return;
    _maybeReadNotificationVm(context)?.refreshUnreadCount();
  }

  @override
  Widget build(BuildContext context) {
    const tabs = _CollaborationTab.values;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final inbox = _maybeWatchNotificationVm(context);
    final unread = inbox?.unreadCount ?? 0;

    return SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '协作',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                if (inbox != null)
                  IconButton(
                    tooltip: '通知中心',
                    onPressed: _openNotifications,
                    icon: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Icon(
                          Icons.notifications_none_rounded,
                          color: colors.onSurface,
                        ),
                        if (unread > 0)
                          Positioned(
                            right: -4,
                            top: -3,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                                vertical: 1,
                              ),
                              constraints: const BoxConstraints(minWidth: 14),
                              decoration: BoxDecoration(
                                color: colors.error,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                unread > 99 ? '99+' : '$unread',
                                textAlign: TextAlign.center,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: colors.onError,
                                  fontSize: 9,
                                  height: 1.2,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Material(
              color: colors.surfaceContainerHigh,
              borderRadius: BorderRadius.circular(10),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: TabBar(
                  controller: _tabController,
                  dividerColor: Colors.transparent,
                  indicatorSize: TabBarIndicatorSize.tab,
                  indicator: BoxDecoration(
                    color: colors.surfaceContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  labelColor: colors.primary,
                  unselectedLabelColor: colors.onSurfaceVariant,
                  tabs: [
                    for (final tab in tabs)
                      Tab(key: ValueKey(tab), text: tab.label),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [for (final tab in tabs) tab.page],
            ),
          ),
        ],
      ),
    );
  }
}
