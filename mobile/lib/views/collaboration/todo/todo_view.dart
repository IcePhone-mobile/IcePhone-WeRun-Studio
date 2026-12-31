import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/mock/mock_meeting_repository.dart';
import 'package:icephone_mobile/data/mock/mock_task_repository.dart';
import 'package:icephone_mobile/data/mock/mock_timetable_repository.dart';
import 'package:icephone_mobile/data/mock/mock_todo_repository.dart';
import 'package:icephone_mobile/data/models/todo_models.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/meeting_repository.dart';
import 'package:icephone_mobile/data/repositories/task_repository.dart';
import 'package:icephone_mobile/data/repositories/timetable_repository.dart';
import 'package:icephone_mobile/data/repositories/todo_repository.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/meeting_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/todo_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_detail_view.dart';
import 'package:icephone_mobile/views/collaboration/tasks/task_detail_view.dart';
import 'package:icephone_mobile/views/collaboration/todo/availability_view.dart';
import 'package:icephone_mobile/views/collaboration/todo/timetable_view.dart';
import 'package:icephone_mobile/views/collaboration/todo/widgets/todo_hero_card.dart';
import 'package:icephone_mobile/views/collaboration/todo/widgets/todo_item_card.dart';
import 'package:provider/provider.dart';

T? _maybeRead<T>(BuildContext context) {
  try {
    return Provider.of<T>(context, listen: false);
  } catch (_) {
    return null;
  }
}

/// 协作 · 待办：复刻原型版式与交互，汇聚任务与会议的待处理项/已处理记录，以及课表与空闲时间表入口。
class CollaborationTodoView extends StatefulWidget {
  const CollaborationTodoView({super.key});

  @override
  State<CollaborationTodoView> createState() => _CollaborationTodoViewState();
}

class _CollaborationTodoViewState extends State<CollaborationTodoView> {
  ITodoRepository? _todoRepository;
  ITimetableRepository? _timetableRepository;
  TodoViewModel? _vm;
  String? _boundUserId;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    AuthViewModel? authVm;
    try {
      authVm = Provider.of<AuthViewModel>(context);
    } catch (_) {
      authVm = null;
    }
    final user = authVm?.currentUser;
    final nextUserId = user?.id;
    if (_initialized && nextUserId == _boundUserId) return;

    _initialized = true;
    _boundUserId = nextUserId;
    _todoRepository =
        _maybeRead<ITodoRepository>(context) ??
        MockTodoRepository(
          isTeacher: user?.role.isTeacher ?? false,
          userName: user?.name ?? '演示成员',
          userDepartment: user?.organization ?? 'WeRun',
        );
    _timetableRepository =
        _maybeRead<ITimetableRepository>(context) ??
        MockTimetableRepository(defaultDepartment: user?.organization ?? 'WeRun');
    _vm?.dispose();
    _vm = TodoViewModel(repository: _todoRepository!)..load();
  }

  @override
  void dispose() {
    _vm?.dispose();
    super.dispose();
  }

  UserModel? get _currentUser => _maybeRead<AuthViewModel>(context)?.currentUser;

  Future<void> _openTimetable() async {
    final repo = _timetableRepository;
    if (repo == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TimetableView(repository: repo),
      ),
    );
    if (!mounted) return;
    await _vm?.load(silent: true);
  }

  Future<void> _openAvailability() async {
    final repo = _timetableRepository;
    if (repo == null) return;
    final user = _currentUser;
    final initialScope = (user != null && user.role.isStudent)
        ? user.organization
        : 'all';
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AvailabilityView(
          repository: repo,
          initialScope: initialScope,
        ),
      ),
    );
  }

  Future<void> _openItem(TodoItem item) async {
    if (!item.canOpenDetail) return;
    if (item.isTask) {
      final taskRepo = _maybeRead<ITaskRepository>(context) ?? MockTaskRepository();
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => TaskDetailView(
            taskId: item.targetId,
            repository: taskRepo,
          ),
        ),
      );
    } else if (item.isMeeting) {
      final meetingRepo =
          _maybeRead<IMeetingRepository>(context) ?? MockMeetingRepository();
      final user = _currentUser;
      final isTeacher = user?.role.isTeacher ?? false;
      final meetingVm = MeetingViewModel(
        repository: meetingRepo,
        actor: MeetingActor(
          id: user?.id ?? 'guest',
          name: user?.name ?? '未登录',
          department: user?.department ?? '',
          canManage: (user?.isDepartmentLead ?? false) || isTeacher,
          isTeacher: isTeacher,
        ),
      );
      await meetingVm.load();
      if (!mounted) {
        meetingVm.dispose();
        return;
      }
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ChangeNotifierProvider<MeetingViewModel>.value(
            value: meetingVm,
            child: MeetingDetailView(meetingId: item.targetId),
          ),
        ),
      );
      meetingVm.dispose();
    }
    if (!mounted) return;
    await _vm?.load(silent: true);
  }

  @override
  Widget build(BuildContext context) {
    final vm = _vm;
    if (vm == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final user = _maybeRead<AuthViewModel>(context)?.currentUser;

    return ListenableBuilder(
      listenable: vm,
      builder: (context, _) {
        final summary = vm.summary;
        final deptText = summary?.userDepartment.isNotEmpty == true
            ? summary!.userDepartment
            : (user?.role.isTeacher == true
                  ? '全部部门'
                  : (user?.organization ?? '—'));
        final dateText = formatTodoHeroDate(
          summary?.serverNow ?? DateTime.now(),
        );
        final displayName = summary?.userName.isNotEmpty == true
            ? summary!.userName
            : (user?.name ?? '成员');
        final canUseTimetable =
            summary?.canUseTimetable ?? !(user?.role.isTeacher ?? false);
        final canViewAvailability = summary?.canViewAvailability ?? true;
        final pendingCount = summary?.pendingCount ?? 0;
        final todayCount = summary?.todayCount ?? 0;
        final doneCount = summary?.doneCount ?? 0;

        return RefreshIndicator(
          onRefresh: () => vm.load(silent: summary != null),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
            children: [
              TodoHeroCard(
                kicker: '$deptText · $dateText',
                title: '我的待办',
                pendingCount: pendingCount,
                todayCount: todayCount,
              ),
              if (canUseTimetable || canViewAvailability) ...[
                const SizedBox(height: 10),
                _EntryCard(
                  showTimetable: canUseTimetable,
                  showAvailability: canViewAvailability,
                  onOpenTimetable: _openTimetable,
                  onOpenAvailability: _openAvailability,
                ),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '事项清单',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        letterSpacing: -0.2,
                      ),
                    ),
                  ),
                  Text(
                    '$displayName的事项',
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontSize: 11,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _StatusChip(
                          label: '待处理 $pendingCount',
                          selected: vm.status == 'pending',
                          onTap: () => vm.selectStatus('pending'),
                        ),
                        _StatusChip(
                          label: '已处理 $doneCount',
                          selected: vm.status == 'done',
                          onTap: () => vm.selectStatus('done'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  _SortChip(
                    isDoneTab: vm.status == 'done',
                    order: vm.order,
                    onChanged: vm.selectOrder,
                  ),
                ],
              ),
              if (vm.error != null && summary != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '刷新失败：${vm.error}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onErrorContainer,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              if (vm.loading && summary == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 40),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (vm.error != null && summary == null)
                _EmptyCard(
                  icon: Icons.error_outline_rounded,
                  title: '待办加载失败',
                  description: vm.error!,
                  actionLabel: '重试',
                  onAction: vm.load,
                )
              else if (vm.items.isEmpty)
                _EmptyCard(
                  icon: Icons.inbox_outlined,
                  title: vm.status == 'pending' ? '没有待处理事项' : '暂无已处理事项',
                  description: '处理结果会随任务与会议更新。',
                )
              else
                Column(
                  children: [
                    for (var i = 0; i < vm.items.length; i++) ...[
                      TodoItemCard(
                        key: ValueKey(vm.items[i].key),
                        item: vm.items[i],
                        onTap: () => _openItem(vm.items[i]),
                      ),
                      if (i != vm.items.length - 1) const SizedBox(height: 8),
                    ],
                  ],
                ),
            ],
          ),
        );
      },
    );
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({
    required this.showTimetable,
    required this.showAvailability,
    required this.onOpenTimetable,
    required this.onOpenAvailability,
  });

  final bool showTimetable;
  final bool showAvailability;
  final VoidCallback onOpenTimetable;
  final VoidCallback onOpenAvailability;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          if (showTimetable)
            _EntryRow(
              icon: Icons.calendar_view_week_outlined,
              label: '我的课表',
              onTap: onOpenTimetable,
            ),
          if (showTimetable && showAvailability)
            Divider(height: 1, thickness: 0.6, color: colors.outlineVariant),
          if (showAvailability)
            _EntryRow(
              icon: Icons.groups_outlined,
              label: '成员空闲时间表',
              onTap: onOpenAvailability,
            ),
        ],
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          children: [
            Icon(icon, size: 17, color: colors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: colors.primary,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded, size: 18, color: colors.primary),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final bg = selected
        ? (isDark
              ? colors.primary.withValues(alpha: 0.22)
              : colors.primaryContainer.withValues(alpha: 0.65))
        : colors.surfaceContainer;
    final border = selected
        ? colors.primary.withValues(alpha: 0.45)
        : colors.outlineVariant;
    final fg = selected ? colors.primary : colors.onSurfaceVariant;

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(999),
        side: BorderSide(color: border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          child: Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w700,
              fontSize: 11.5,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _SortChip extends StatelessWidget {
  const _SortChip({
    required this.isDoneTab,
    required this.order,
    required this.onChanged,
  });

  final bool isDoneTab;
  final String order;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: order,
          isDense: true,
          borderRadius: BorderRadius.circular(12),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 16,
            color: colors.onSurfaceVariant,
          ),
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: colors.onSurface,
          ),
          items: [
            DropdownMenuItem(
              value: 'soon',
              child: Text(isDoneTab ? '处理时间升序' : '相关时间升序'),
            ),
            DropdownMenuItem(
              value: 'recent',
              child: Text(isDoneTab ? '最近处理优先' : '相关时间降序'),
            ),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard({
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String description;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      decoration: BoxDecoration(
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: colors.outline),
      ),
      child: Column(
        children: [
          Icon(icon, size: 28, color: colors.primary),
          const SizedBox(height: 6),
          Text(
            title,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
              color: colors.onSurface,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            description,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              fontSize: 11.5,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 10),
            OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
          ],
        ],
      ),
    );
  }
}
