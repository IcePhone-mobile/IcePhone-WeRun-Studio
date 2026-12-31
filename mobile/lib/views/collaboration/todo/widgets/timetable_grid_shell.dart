import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/timetable_models.dart';

/// 复用的 7×6 教学周课表/空闲时间网格骨架：含表头、上午/下午/晚上分段与节次时间列。
class TimetableGridShell extends StatelessWidget {
  const TimetableGridShell({
    super.key,
    required this.cornerLabel,
    required this.rowHeight,
    required this.cellBuilder,
  });

  final String cornerLabel;
  final double rowHeight;
  final Widget Function(BuildContext context, String day, String slot)
  cellBuilder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final line = colors.outlineVariant;

    return LayoutBuilder(
      builder: (context, constraints) {
        final headingWidth = (constraints.maxWidth * 0.13).clamp(44.0, 56.0);

        return Container(
          decoration: BoxDecoration(
            color: colors.surfaceContainer,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: line),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: line)),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: headingWidth,
                      height: 28,
                      child: Center(
                        child: Text(
                          cornerLabel,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    for (var i = 0; i < TimetableConstants.days.length; i++)
                      Expanded(
                        child: Container(
                          height: 28,
                          decoration: BoxDecoration(
                            color: i >= 5 ? colors.surfaceContainerHigh : null,
                            border: Border(left: BorderSide(color: line)),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            TimetableConstants.days[i].substring(1),
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              for (final period in TimetableConstants.periods) ...[
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHigh,
                    border: Border(bottom: BorderSide(color: line)),
                  ),
                  child: Text(
                    period.label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                for (final slot in period.slots)
                  Container(
                    decoration: BoxDecoration(
                      border: slot == '11-12'
                          ? null
                          : Border(bottom: BorderSide(color: line)),
                    ),
                    child: Row(
                      children: [
                        SizedBox(
                          width: headingWidth,
                          height: rowHeight,
                          child: _SlotHeadingCell(slot: slot),
                        ),
                        for (final day in TimetableConstants.days)
                          Expanded(
                            child: Container(
                              height: rowHeight,
                              decoration: BoxDecoration(
                                border: Border(left: BorderSide(color: line)),
                              ),
                              child: cellBuilder(context, day, slot),
                            ),
                          ),
                      ],
                    ),
                  ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SlotHeadingCell extends StatelessWidget {
  const _SlotHeadingCell({required this.slot});

  final String slot;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final range = TimetableConstants.slotTimes[slot];
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          slot,
          style: theme.textTheme.labelSmall?.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: 10,
            color: colors.onSurface,
          ),
        ),
        if (range != null) ...[
          const SizedBox(height: 1.5),
          Text(
            range.start,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 8.3,
              height: 1.15,
              color: colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            range.end,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: 8.3,
              height: 1.15,
              color: colors.onSurfaceVariant,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ],
    );
  }
}
