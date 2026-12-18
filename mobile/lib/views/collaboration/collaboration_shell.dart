import 'package:flutter/material.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meetings_view.dart';
import 'package:icephone_mobile/views/collaboration/tasks/tasks_view.dart';
import 'package:icephone_mobile/views/collaboration/todo/todo_view.dart';

enum _CollaborationTab {
  todo('待办', CollaborationTodoView()),
  tasks('任务', CollaborationTasksView()),
  meetings('会议', CollaborationMeetingsView());

  const _CollaborationTab(this.label, this.page);

  final String label;
  final Widget page;
}

class CollaborationShell extends StatelessWidget {
  const CollaborationShell({super.key});

  @override
  Widget build(BuildContext context) {
    const tabs = _CollaborationTab.values;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return DefaultTabController(
      length: tabs.length,
      initialIndex: _CollaborationTab.todo.index,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: Text(
                '协作',
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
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
              child: TabBarView(children: [for (final tab in tabs) tab.page]),
            ),
          ],
        ),
      ),
    );
  }
}
