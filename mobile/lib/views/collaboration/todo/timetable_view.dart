import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/timetable_models.dart';
import 'package:icephone_mobile/data/repositories/timetable_repository.dart';
import 'package:icephone_mobile/viewmodels/timetable_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/todo/widgets/timetable_dialogs.dart';
import 'package:icephone_mobile/views/collaboration/todo/widgets/timetable_grid_shell.dart';

/// 个人课表页（学生及部门负责人）：复刻原型教学周 7×6 网格，支持新增/编辑/删除与 Excel 导入。
class TimetableView extends StatefulWidget {
  const TimetableView({super.key, required this.repository});

  final ITimetableRepository repository;

  @override
  State<TimetableView> createState() => _TimetableViewState();
}

class _TimetableViewState extends State<TimetableView> {
  late final TimetableViewModel _vm;

  @override
  void initState() {
    super.initState();
    _vm = TimetableViewModel(repository: widget.repository)..load();
  }

  @override
  void dispose() {
    _vm.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _addCourse({String? day, String? slot}) async {
    final msg = await showTimetableCourseFormDialog(
      context,
      viewModel: _vm,
      initialDay: day,
      initialSlot: slot,
    );
    if (msg != null && mounted) _showMessage(msg);
  }

  Future<void> _openCourse(TimetableCourse course) async {
    await showTimetableCourseDetailDialog(
      context,
      viewModel: _vm,
      course: course,
      onFeedback: _showMessage,
    );
  }

  Future<void> _importExcel() async {
    final msg = await showTimetableImportDialog(context, viewModel: _vm);
    if (msg != null && mounted) _showMessage(msg);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('我的课表')),
      body: ListenableBuilder(
        listenable: _vm,
        builder: (context, _) {
          final weekCourses = _vm.coursesInCurrentWeek;
          return RefreshIndicator(
            onRefresh: () => _vm.load(silent: true),
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 28),
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Text(
                        '教学周课表 · 含教务二维课表导入',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    _CompactSelect<String>(
                      label: '学年',
                      value: _vm.year,
                      items: TimetableConstants.years
                          .map(
                            (y) => DropdownMenuItem(
                              value: y,
                              child: Text('$y 学年'),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) _vm.changeYear(v);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: colors.outlineVariant),
                  ),
                  child: Row(
                    children: [
                      _WeekArrowButton(
                        icon: Icons.chevron_left_rounded,
                        tooltip: '上一教学周',
                        onPressed: _vm.week > 1 ? () => _vm.stepWeek(-1) : null,
                      ),
                      const SizedBox(width: 6),
                      Container(
                        height: 34,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: colors.surfaceContainer,
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(color: colors.outlineVariant),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<int>(
                            value: _vm.week,
                            isDense: true,
                            items: List.generate(
                              TimetableConstants.weekCount,
                              (i) => DropdownMenuItem(
                                value: i + 1,
                                child: Text(
                                  '第 ${i + 1} 周',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12.5,
                                  ),
                                ),
                              ),
                            ),
                            onChanged: (v) {
                              if (v != null) _vm.changeWeek(v);
                            },
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      _WeekArrowButton(
                        icon: Icons.chevron_right_rounded,
                        tooltip: '下一教学周',
                        onPressed: _vm.week < TimetableConstants.weekCount
                            ? () => _vm.stepWeek(1)
                            : null,
                      ),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: Text(
                          '${weekCourses.length} 堂课',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      onPressed: _vm.busy ? null : _addCourse,
                      icon: const Icon(Icons.add, size: 17),
                      label: const Text('新增课程'),
                    ),
                    OutlinedButton.icon(
                      onPressed: _vm.busy ? null : _importExcel,
                      icon: const Icon(Icons.upload_file_outlined, size: 16),
                      label: const Text('导入课表'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_vm.loading && _vm.courses.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 48),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_vm.error != null)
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
                else ...[
                  TimetableGridShell(
                    cornerLabel: '节次',
                    rowHeight: 60,
                    cellBuilder: (context, day, slot) => _CourseCell(
                      course: _vm.courseAt(day, slot),
                      onTapEmpty: () => _addCourse(day: day, slot: slot),
                      onTapCourse: _openCourse,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    weekCourses.isNotEmpty
                        ? '点课程看详情、编辑或删除，点 + 在对应节次新增。'
                        : '本周暂无课程，点任意 + 新增，或导入课表（.xlsx / .csv）。',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                      fontSize: 11.5,
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CourseCell extends StatelessWidget {
  const _CourseCell({
    required this.course,
    required this.onTapEmpty,
    required this.onTapCourse,
  });

  final TimetableCourse? course;
  final VoidCallback onTapEmpty;
  final ValueChanged<TimetableCourse> onTapCourse;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final item = course;
    if (item == null) {
      return InkWell(
        onTap: onTapEmpty,
        child: Center(
          child: Text(
            '+',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: colors.onSurfaceVariant.withValues(alpha: 0.45),
            ),
          ),
        ),
      );
    }

    final toneIndex =
        item.courseName.runes.fold<int>(0, (sum, r) => sum + r) % 3;
    final (bg, fg, bar) = switch (toneIndex) {
      1 => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
        colors.tertiary.withValues(alpha: 0.45),
      ),
      2 => (
        colors.surfaceContainerHigh,
        colors.onSurface,
        colors.outline,
      ),
      _ => (
        isDark
            ? colors.primary.withValues(alpha: 0.22)
            : colors.primaryContainer.withValues(alpha: 0.72),
        isDark ? colors.onPrimaryContainer : colors.primary,
        colors.primary.withValues(alpha: 0.42),
      ),
    };

    return InkWell(
      onTap: () => onTapCourse(item),
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          border: Border(top: BorderSide(color: bar, width: 2)),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 2.5, vertical: 3),
        alignment: Alignment.center,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              item.courseName,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 9.5,
                height: 1.15,
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
            if (item.place != null && item.place!.isNotEmpty) ...[
              const SizedBox(height: 1.5),
              Text(
                item.place!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 8,
                  height: 1.1,
                  color: fg.withValues(alpha: 0.85),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _WeekArrowButton extends StatelessWidget {
  const _WeekArrowButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        minimumSize: const Size(34, 34),
        padding: EdgeInsets.zero,
        backgroundColor: colors.surfaceContainer,
        foregroundColor: colors.primary,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(9),
          side: BorderSide(color: colors.outlineVariant),
        ),
      ),
      icon: Icon(icon, size: 19),
    );
  }
}

class _CompactSelect<T> extends StatelessWidget {
  const _CompactSelect({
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
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: colors.surfaceContainer,
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: colors.outlineVariant),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<T>(
              value: value,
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
