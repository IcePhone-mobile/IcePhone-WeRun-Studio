import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/timetable_models.dart';
import 'package:icephone_mobile/data/repositories/timetable_repository.dart';
import 'package:icephone_mobile/viewmodels/availability_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/todo/widgets/timetable_grid_shell.dart';

/// 成员空闲时间表（全员可见）：仅展示已知无课人数/总人数汇总与状态，绝不展示个人课程明细。
class AvailabilityView extends StatefulWidget {
  const AvailabilityView({
    super.key,
    required this.repository,
    this.initialScope,
  });

  final ITimetableRepository repository;
  final String? initialScope;

  @override
  State<AvailabilityView> createState() => _AvailabilityViewState();
}

class _AvailabilityViewState extends State<AvailabilityView> {
  late final AvailabilityViewModel _vm;

  @override
  void initState() {
    super.initState();
    _vm = AvailabilityViewModel(
      repository: widget.repository,
      initialScope: widget.initialScope,
    )..load();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('成员空闲时间表')),
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          final report = _vm.report;
          return RefreshIndicator(
            onRefresh: () => _vm.load(silent: true),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
              children: [
                Text(
                  '按成员课表汇总（仅统计人数，不展示个人课程明细）',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _FilterDropdown<String>(
                        label: '部门范围',
                        value: _vm.scope,
                        items: _vm.availableScopes
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(
                                  TimetableConstants.scopeLabel(s),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) _vm.changeScope(v);
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _FilterDropdown<String>(
                        label: '学年',
                        value: _vm.year,
                        items: TimetableConstants.years
                            .map(
                              (y) => DropdownMenuItem(
                                value: y,
                                child: Text(y, overflow: TextOverflow.ellipsis),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) _vm.changeYear(v);
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: _FilterDropdown<int>(
                        label: '教学周',
                        value: _vm.week,
                        items: List.generate(
                          TimetableConstants.weekCount,
                          (i) => DropdownMenuItem(
                            value: i + 1,
                            child: Text('第 ${i + 1} 周'),
                          ),
                        ),
                        onChanged: (v) {
                          if (v != null) _vm.changeWeek(v);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_vm.loading && report == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_vm.error != null && report == null)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: colors.errorContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            _vm.error!,
                            style: TextStyle(color: colors.onErrorContainer),
                          ),
                        ),
                        TextButton(onPressed: _vm.load, child: const Text('重试')),
                      ],
                    ),
                  )
                else if (report != null) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: colors.outlineVariant),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${report.total} 人 · 已录课表 ${report.recorded} 人',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            fontSize: 12.5,
                            color: colors.onSurface,
                          ),
                        ),
                        if (report.unknown > 0) ...[
                          const SizedBox(height: 2),
                          Text(
                            '${report.unknown} 人未录入所选学年课表，空闲待确认',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 11,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (report.total == 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 28,
                      ),
                      decoration: BoxDecoration(
                        color: colors.surfaceContainer,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: colors.outline),
                      ),
                      child: const Center(child: Text('该范围没有可汇总的成员')),
                    )
                  else ...[
                    Text(
                      '格内数字为「已知无课人数 / 所选成员人数」，仅供排期参考，不包含会议或其他安排。',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TimetableGridShell(
                      cornerLabel: '时段',
                      rowHeight: 48,
                      cellBuilder: (context, day, slot) =>
                          _AvailabilityCellView(
                            cell: report.cellAt(day, slot),
                            total: report.total,
                          ),
                    ),
                  ],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AvailabilityCellView extends StatelessWidget {
  const _AvailabilityCellView({required this.cell, required this.total});

  final AvailabilityCell? cell;
  final int total;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final status = cell?.status ?? 'unknown';
    final free = cell?.free ?? 0;
    final label = cell?.statusLabel ?? '待确认';

    final (bg, fg) = switch (status) {
      'common' => (colors.tertiaryContainer, colors.onTertiaryContainer),
      'partial' => (
        isDark
            ? colors.primary.withValues(alpha: 0.2)
            : colors.primaryContainer.withValues(alpha: 0.65),
        isDark ? colors.onPrimaryContainer : colors.primary,
      ),
      'busy' => (colors.surfaceContainer, colors.onSurface),
      _ => (colors.surfaceContainerHigh, colors.onSurfaceVariant),
    };

    return Semantics(
      label: '$label，$free/$total 人无课',
      child: Container(
        color: bg,
        padding: const EdgeInsets.symmetric(horizontal: 1, vertical: 3),
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
            const SizedBox(height: 1),
            Text(
              '$free/$total',
              style: TextStyle(
                fontSize: 9.5,
                color: fg,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterDropdown<T> extends StatelessWidget {
  const _FilterDropdown({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: colors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 2),
        Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: colors.surfaceContainer,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
              isExpanded: true,
              isDense: true,
              items: items,
              onChanged: onChanged,
              style: theme.textTheme.bodySmall?.copyWith(
                fontSize: 12,
                color: colors.onSurface,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
