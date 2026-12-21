import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/task_models.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/task_repository.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/task_viewmodel.dart';

import 'task_detail_view.dart';
import 'widgets/task_summary_tile.dart';
import 'widgets/task_widgets.dart';

import 'package:provider/provider.dart';

/// 任务统计面板：按部门、项目与截止日期范围统计，并支持点击指标下钻至任务详情。
class TaskStatisticsView extends StatefulWidget {
  const TaskStatisticsView({super.key, required this.repository});

  final ITaskRepository repository;

  @override
  State<TaskStatisticsView> createState() => _TaskStatisticsViewState();
}

class _TaskStatisticsViewState extends State<TaskStatisticsView> {
  static const List<String> _departments = ['WeRun', 'IcePhone', '合作项目'];
  static const Map<String, String> _taskTypes = {
    'ALL': '全部任务',
    'STANDALONE': '独立任务',
    'PROJECT': '项目任务',
  };

  late final TaskViewModel _vm;
  late final bool _isTeacher;
  late final bool _isLead;
  late final bool _eligible;
  String? _department;
  String _taskFilter = 'ALL';
  String? _projectId;
  late DateTime _fromDate;
  late DateTime _toDate;

  @override
  void initState() {
    super.initState();
    _vm = TaskViewModel(repository: widget.repository);
    final user = context.read<AuthViewModel>().currentUser;
    _isTeacher = user?.role == UserRole.teacher;
    _isLead = !_isTeacher && user?.isDepartmentLead == true;
    final organization = user?.organization ?? '';
    _department = _isTeacher
        ? 'WeRun'
        : _isLead && organization.isNotEmpty
        ? organization
        : null;
    _eligible = _isTeacher || (_isLead && _department != null);
    final now = DateTime.now();
    _fromDate = DateTime(now.year, now.month, 1);
    _toDate = DateTime(now.year, now.month + 1, 0);
    if (_eligible) {
      _vm.loadWorkspace();
      _fetchStatistics();
    }
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  String _dateText(DateTime value) {
    String two(int number) => number.toString().padLeft(2, '0');
    return '${value.year}-${two(value.month)}-${two(value.day)}';
  }

  List<TaskProjectSummary> _projectOptions() {
    final all = _vm.workspace?.projects ?? const <TaskProjectSummary>[];
    final result = all
        .where((project) => project.scope == _department)
        .toList();
    if (_projectId != null &&
        !result.any((project) => project.id == _projectId)) {
      final stats = _vm.statistics;
      if (stats != null && stats.projectId == _projectId) {
        result.add(
          TaskProjectSummary(
            id: _projectId!,
            title: stats.projectTitle ?? '当前项目',
            scope: _department ?? '',
            status: 'OPEN',
            closed: false,
            closedAt: null,
            dueAt: null,
            createdAt: null,
            canManage: false,
            isParticipant: true,
          ),
        );
      }
    }
    return result;
  }

  Future<void> _fetchStatistics({TaskMetric? restoreMetric}) async {
    final department = _department;
    if (!_eligible || department == null) return;
    final from = _dateOnly(_fromDate);
    final to = _dateOnly(_toDate).add(const Duration(days: 1));
    await _vm.loadStatistics(
      department: department,
      taskFilter: _taskFilter,
      projectId: _taskFilter == 'PROJECT' ? _projectId : null,
      from: from,
      to: to,
    );
    if (mounted && restoreMetric != null) _vm.setMetric(restoreMetric);
  }

  Future<void> _refresh() async {
    if (!_eligible) return;
    final metric = _vm.selectedMetric;
    await _vm.loadWorkspace();
    if (!mounted) return;
    await _fetchStatistics(restoreMetric: metric);
  }

  Future<void> _onDepartmentChanged(String? value) async {
    if (value == null || value == _department) return;
    setState(() {
      _department = value;
      if (_taskFilter == 'PROJECT') {
        _taskFilter = 'ALL';
        _projectId = null;
      }
    });
    _vm.loadWorkspace();
    await _fetchStatistics();
  }

  void _onTaskFilterChanged(String? value) {
    if (value == null || value == _taskFilter) return;
    if (value == 'PROJECT') {
      final projects = _projectOptions()
          .where((project) => project.scope == _department)
          .toList();
      if (projects.isEmpty) {
        showTaskSnackBar(context, '当前部门暂无可统计的项目，请稍后再试', isError: true);
        return;
      }
      setState(() {
        _taskFilter = value;
        _projectId = projects.first.id;
      });
    } else {
      setState(() {
        _taskFilter = value;
        _projectId = null;
      });
    }
    _fetchStatistics();
  }

  void _onProjectChanged(String? value) {
    if (value == null || value == _projectId) return;
    setState(() => _projectId = value);
    _fetchStatistics();
  }

  Future<void> _pickDate(bool start) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: start ? _fromDate : _toDate,
      firstDate: DateTime(2020, 1, 1),
      lastDate: DateTime(now.year + 2, 12, 31),
      helpText: start ? '选择起始日期' : '选择结束日期',
    );
    if (picked == null || !mounted) return;
    final date = _dateOnly(picked);
    if (start && date.isAfter(_toDate)) {
      showTaskSnackBar(context, '起始日期不能晚于结束日期', isError: true);
      return;
    }
    if (!start && date.isBefore(_fromDate)) {
      showTaskSnackBar(context, '结束日期不能早于起始日期', isError: true);
      return;
    }
    setState(() {
      if (start) {
        _fromDate = date;
      } else {
        _toDate = date;
      }
    });
    await _fetchStatistics();
  }

  Future<void> _resetFilters() async {
    if (_vm.statisticsLoading) return;
    final now = DateTime.now();
    setState(() {
      _taskFilter = 'ALL';
      _projectId = null;
      _fromDate = DateTime(now.year, now.month, 1);
      _toDate = DateTime(now.year, now.month + 1, 0);
    });
    await _fetchStatistics();
  }

  Future<void> _openTask(TaskSummary task) async {
    final metric = _vm.selectedMetric;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            TaskDetailView(taskId: task.id, repository: widget.repository),
      ),
    );
    if (!mounted) return;
    await _fetchStatistics(restoreMetric: metric);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        return Scaffold(
          appBar: AppBar(
            title: const Text('任务统计'),
            actions: [
              IconButton(
                tooltip: '刷新统计',
                onPressed: _eligible && !_vm.statisticsLoading
                    ? _refresh
                    : null,
                icon: const Icon(Icons.refresh_rounded),
              ),
            ],
          ),
          body: !_eligible
              ? ListView(
                  padding: const EdgeInsets.fromLTRB(16, 72, 16, 32),
                  children: const [
                    TaskEmptyState(
                      icon: Icons.lock_outline_rounded,
                      title: '仅教师与部门负责人可查看统计面板',
                      description: '如需查看本部门任务统计，请联系部门负责人或教师管理员。',
                    ),
                  ],
                )
              : _buildBody(context),
        );
      },
    );
  }

  Widget _buildBody(BuildContext context) {
    final stats = _vm.statistics;
    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          _buildFilters(context),
          if (_vm.statisticsLoading && stats != null) ...[
            const SizedBox(height: 8),
            const LinearProgressIndicator(minHeight: 2),
          ],
          const SizedBox(height: 12),
          if (stats == null)
            if (_vm.statisticsLoading)
              const TaskLoadingPane(label: '正在汇总任务统计…')
            else if (_vm.statisticsError != null)
              TaskErrorPane(
                message: _vm.statisticsError!,
                onRetry: () => _fetchStatistics(),
              )
            else
              const TaskLoadingPane(label: '正在准备统计范围…')
          else ...[
            _CompletionOverview(statistics: stats),
            const SizedBox(height: 12),
            _buildMetrics(context, stats),
            const SizedBox(height: 12),
            _buildDrilldown(context, stats),
          ],
        ],
      ),
    );
  }

  Widget _buildFilters(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final stats = _vm.statistics;
    final projects = _projectOptions();
    return TaskPanel(
      title: '统计范围',
      subtitle: _isTeacher
          ? '教师可按部门、项目及截止日期范围查看，点击指标即可下钻任务明细'
          : '默认统计所在部门；可按项目及截止日期范围查看并下钻任务明细',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              const gap = 10.0;
              final twoColumns = constraints.maxWidth >= 520;
              final width = twoColumns
                  ? (constraints.maxWidth - gap) / 2
                  : constraints.maxWidth;
              return Wrap(
                spacing: gap,
                runSpacing: 12,
                children: [
                  if (_isTeacher)
                    SizedBox(
                      width: width,
                      child: _FilterSelect<String>(
                        label: '部门',
                        value: _department ?? _departments.first,
                        items: [
                          for (final department in _departments)
                            DropdownMenuItem<String>(
                              value: department,
                              child: Text(_departmentLabel(department)),
                            ),
                        ],
                        onChanged: _vm.statisticsLoading
                            ? null
                            : _onDepartmentChanged,
                      ),
                    )
                  else
                    SizedBox(
                      width: width,
                      child: _ReadonlyFilter(
                        label: '部门（本部门）',
                        value: _departmentLabel(_department ?? ''),
                        icon: Icons.apartment_rounded,
                      ),
                    ),
                  SizedBox(
                    width: width,
                    child: _FilterSelect<String>(
                      label: '任务类型',
                      value: _taskFilter,
                      items: [
                        for (final entry in _taskTypes.entries)
                          DropdownMenuItem<String>(
                            value: entry.key,
                            child: Text(entry.value),
                          ),
                      ],
                      onChanged: _vm.statisticsLoading
                          ? null
                          : _onTaskFilterChanged,
                    ),
                  ),
                  if (_taskFilter == 'PROJECT')
                    SizedBox(
                      width: width,
                      child: _FilterSelect<String>(
                        label: '项目',
                        value:
                            projects.any((project) => project.id == _projectId)
                            ? _projectId
                            : null,
                        hint: '请选择项目',
                        items: [
                          for (final project in projects)
                            DropdownMenuItem<String>(
                              value: project.id,
                              child: Text(
                                project.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: _vm.statisticsLoading
                            ? null
                            : _onProjectChanged,
                      ),
                    ),
                  SizedBox(
                    width: width,
                    child: _DateBox(
                      label: '起始日期（含当日）',
                      date: _dateText(_fromDate),
                      onTap: _vm.statisticsLoading
                          ? null
                          : () => _pickDate(true),
                    ),
                  ),
                  SizedBox(
                    width: width,
                    child: _DateBox(
                      label: '结束日期（含当日）',
                      date: _dateText(_toDate),
                      onTap: _vm.statisticsLoading
                          ? null
                          : () => _pickDate(false),
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 10),
          Text(
            '统计按子任务截止时间归入所选日期范围；统计范围包含独立任务及所选项目任务。',
            style: theme.textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
              height: 1.4,
            ),
          ),
          if (stats != null) ...[
            const SizedBox(height: 4),
            Text(
              '当前结果：${_departmentLabel(stats.department)} · ${_taskTypes[stats.taskFilter] ?? stats.taskFilter}'
              '${stats.projectTitle == null ? '' : ' · ${stats.projectTitle}'}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: colors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              FilledButton.tonalIcon(
                onPressed: _vm.statisticsLoading
                    ? null
                    : () => _fetchStatistics(restoreMetric: _vm.selectedMetric),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('刷新统计'),
              ),
              TextButton.icon(
                onPressed: _vm.statisticsLoading ? null : _resetFilters,
                icon: const Icon(Icons.restart_alt_rounded, size: 18),
                label: const Text('重置筛选'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  String _departmentLabel(String department) {
    switch (department) {
      case 'WeRun':
        return 'WeRun 部门';
      case 'IcePhone':
        return 'IcePhone 部门';
      case '合作项目':
        return '合作项目';
      default:
        return department;
    }
  }

  Widget _buildMetrics(BuildContext context, TaskStatistics stats) {
    return TaskPanel(
      title: '事项概览',
      subtitle: '点击卡片筛选指标并查看任务明细；当前逾期与逾期完成分开统计',
      child: LayoutBuilder(
        builder: (context, constraints) {
          const gap = 8.0;
          final columns = constraints.maxWidth >= 680 ? 4 : 2;
          final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final metric in TaskMetric.values)
                SizedBox(
                  width: width,
                  child: _MetricCard(
                    metric: metric,
                    count: metric.count(stats),
                    selected: _vm.selectedMetric == metric,
                    onTap: () => _vm.setMetric(metric),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDrilldown(BuildContext context, TaskStatistics stats) {
    final selected = _vm.selectedMetric;
    final items = selected.filter(stats.items);
    return TaskPanel(
      title: '任务明细',
      subtitle: selected == TaskMetric.all
          ? '全部有效任务 · 共 ${items.length} 项'
          : '${selected.label} · 共 ${items.length} 项',
      trailing: selected == TaskMetric.all
          ? null
          : TextButton(
              onPressed: () => _vm.setMetric(TaskMetric.all),
              child: const Text('查看全部'),
            ),
      child: items.isEmpty
          ? TaskEmptyState(
              icon: selected == TaskMetric.all
                  ? Icons.inbox_outlined
                  : Icons.filter_alt_off_outlined,
              title: selected == TaskMetric.all
                  ? '当前统计范围内没有有效任务'
                  : '「${selected.label}」下暂无任务',
              description: selected == TaskMetric.all
                  ? '请调整部门、项目或日期范围，或确认相关任务是否已取消（取消项不计入有效任务）。'
                  : '可切换其他指标查看，或调整上方筛选条件。',
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var index = 0; index < items.length; index++) ...[
                  if (index > 0) const SizedBox(height: 9),
                  TaskSummaryTile(
                    task: items[index],
                    showProject: true,
                    showRequirement: true,
                    onTap: () => _openTask(items[index]),
                  ),
                ],
              ],
            ),
    );
  }
}

class _FilterSelect<T> extends StatelessWidget {
  const _FilterSelect({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.8),
            ),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              hint: hint == null ? null : Text(hint!),
              isExpanded: true,
              borderRadius: BorderRadius.circular(12),
              dropdownColor: colors.surfaceContainerHigh,
              icon: const Icon(Icons.expand_more_rounded),
              items: items,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

class _ReadonlyFilter extends StatelessWidget {
  const _ReadonlyFilter({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: colors.outlineVariant.withValues(alpha: 0.8),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, size: 18, color: colors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  value,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Icon(
                Icons.lock_outline_rounded,
                size: 15,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DateBox extends StatelessWidget {
  const _DateBox({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final String date;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: colors.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 5),
        Material(
          color: colors.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: BorderSide(
              color: colors.outlineVariant.withValues(alpha: 0.8),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Row(
                children: [
                  Icon(
                    Icons.calendar_month_outlined,
                    size: 18,
                    color: colors.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      date,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.edit_calendar_outlined,
                    size: 17,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _CompletionOverview extends StatelessWidget {
  const _CompletionOverview({required this.statistics});

  final TaskStatistics statistics;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final foreground = colors.onPrimaryContainer;
    final rate = statistics.completionRate;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            colors.primaryContainer,
            Color.lerp(
                  colors.primaryContainer,
                  colors.tertiaryContainer,
                  0.35,
                ) ??
                colors.primaryContainer,
          ],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '完成率',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: foreground,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '已完成子任务数 ÷ 纳入统计的有效子任务数',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: foreground.withValues(alpha: 0.82),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Text(
                formatTaskPercent(rate),
                style: theme.textTheme.headlineMedium?.copyWith(
                  color: foreground,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              minHeight: 8,
              value: (rate ?? 0).clamp(0.0, 1.0),
              color: colors.primary,
              backgroundColor: foreground.withValues(alpha: 0.14),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 7,
            children: [
              _OverviewStat(
                label: '有效任务',
                value: '${statistics.validCount} 项',
                foreground: foreground,
              ),
              _OverviewStat(
                label: '已完成',
                value: '${statistics.doneCount} 项',
                foreground: foreground,
              ),
              _OverviewStat(
                label: '已取消（不计入）',
                value: '${statistics.canceledCount} 项',
                foreground: foreground,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            rate == null
                ? '当前统计范围内有效子任务数为 0，完成率显示为「—」（不按 0% 或 100% 处理）。已取消事项已排除。'
                : '当前统计范围内有 ${statistics.validCount} 项有效任务，其中 ${statistics.doneCount} 项已完成；已取消 ${statistics.canceledCount} 项，不纳入分母。',
            style: theme.textTheme.bodySmall?.copyWith(
              color: foreground.withValues(alpha: 0.86),
              height: 1.4,
            ),
          ),
          if (statistics.generatedAt != null) ...[
            const SizedBox(height: 5),
            Text(
              '统计生成时间：${formatTaskDateTime(statistics.generatedAt)}',
              style: theme.textTheme.labelSmall?.copyWith(
                color: foreground.withValues(alpha: 0.72),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OverviewStat extends StatelessWidget {
  const _OverviewStat({
    required this.label,
    required this.value,
    required this.foreground,
  });

  final String label;
  final String value;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: foreground.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(
        '$label $value',
        style: Theme.of(context).textTheme.labelSmall
            ?.copyWith(color: foreground, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.metric,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final TaskMetric metric;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  IconData get _icon {
    switch (metric) {
      case TaskMetric.all:
        return Icons.view_list_rounded;
      case TaskMetric.unassigned:
        return Icons.person_search_rounded;
      case TaskMetric.todo:
        return Icons.assignment_outlined;
      case TaskMetric.doing:
        return Icons.autorenew_rounded;
      case TaskMetric.review:
        return Icons.rate_review_outlined;
      case TaskMetric.done:
        return Icons.task_alt_rounded;
      case TaskMetric.overdue:
        return Icons.warning_amber_rounded;
      case TaskMetric.lateDone:
        return Icons.history_toggle_off_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = selected
        ? colors.onPrimaryContainer
        : metric == TaskMetric.overdue
        ? colors.error
        : metric == TaskMetric.lateDone
        ? colors.tertiary
        : metric == TaskMetric.done
        ? colors.primary
        : colors.onSurfaceVariant;
    return Material(
      color: selected ? colors.primaryContainer : colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected
              ? colors.primary
              : colors.outlineVariant.withValues(alpha: 0.65),
          width: selected ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 11, 12, 11),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(_icon, size: 18, color: accent),
                  const Spacer(),
                  if (selected)
                    Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: colors.onPrimaryContainer,
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '$count',
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: selected
                      ? colors.onPrimaryContainer
                      : count > 0
                      ? colors.onSurface
                      : colors.onSurfaceVariant,
                  fontWeight: FontWeight.w800,
                  height: 1,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                metric.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: selected
                      ? colors.onPrimaryContainer
                      : colors.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
