import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/task_models.dart';

/// 项目与子任务共用的变更时间线，突出操作人、原因和关键值变化。
class TaskEventTimeline extends StatelessWidget {
  const TaskEventTimeline({super.key, required this.events});

  final List<TaskEvent> events;

  String? _changeText(TaskEvent event) {
    if (event.fromStatus != null || event.toStatus != null) {
      return '${taskStatusLabel(event.fromStatus ?? '')} → ${taskStatusLabel(event.toStatus ?? '')}';
    }
    final from = event.fromValue;
    final to = event.toValue;
    if ((from == null || from.isEmpty) && (to == null || to.isEmpty)) {
      return null;
    }
    return '${from == null || from.isEmpty ? '—' : from} → ${to == null || to.isEmpty ? '—' : to}';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var index = 0; index < events.length; index++)
          Padding(
            padding: EdgeInsets.only(
              bottom: index == events.length - 1 ? 0 : 16,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      color: colors.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 3,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Text(
                            events[index].label,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            formatTaskDateTime(events[index].createdAt),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '操作人：${events[index].actor?.name ?? '系统'}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      if (_changeText(events[index]) != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _changeText(events[index])!,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                      if ((events[index].reason ?? '').isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: colors.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            '原因：${events[index].reason}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurfaceVariant,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
