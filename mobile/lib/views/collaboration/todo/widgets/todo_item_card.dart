import 'package:flutter/material.dart';
import 'package:icephone_mobile/core/theme/app_theme.dart';
import 'package:icephone_mobile/data/models/todo_models.dart';

/// 复刻原型 `.item` 待办行卡片：左侧圆角图标块、标题 + 状态胶囊、来源与时间说明。
class TodoItemCard extends StatelessWidget {
  const TodoItemCard({super.key, required this.item, this.onTap});

  final TodoItem item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final palette = _resolveTone(context, item.tone);
    final iconData = switch (item.icon) {
      'calendar' => Icons.calendar_today_outlined,
      'checkCircle' => Icons.check_circle_outline_rounded,
      'file' => Icons.description_outlined,
      _ => Icons.assignment_outlined,
    };

    final sourceLine = item.actorName.isNotEmpty
        ? '${item.source} · ${item.actorName}'
        : item.source;
    final metaBuffer = StringBuffer()
      ..write(item.timeLabel)
      ..write(' ')
      ..write(formatTodoStamp(item.time));
    if (item.detail.isNotEmpty) {
      metaBuffer
        ..write(' · ')
        ..write(item.detail);
    }

    return Material(
      color: colors.surfaceContainer,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: item.canOpenDetail ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: palette.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                alignment: Alignment.center,
                child: Icon(iconData, size: 18, color: palette.foreground),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              height: 1.35,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: palette.background,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            item.tag,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: palette.foreground,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      sourceLine,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      metaBuffer.toString(),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11,
                        color: colors.onSurfaceVariant.withValues(alpha: 0.85),
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              if (item.canOpenDetail) ...[
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: colors.onSurfaceVariant.withValues(alpha: 0.7),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

({Color background, Color foreground}) _resolveTone(
  BuildContext context,
  String tone,
) {
  final theme = Theme.of(context);
  final colors = theme.colorScheme;
  final isDark = theme.brightness == Brightness.dark;
  switch (tone) {
    case 'teal':
      return (
        background: colors.tertiaryContainer,
        foreground: colors.onTertiaryContainer,
      );
    case 'amber':
      return (
        background: AppTheme.getWarningBgColor(context),
        foreground: AppTheme.getWarningTextColor(context),
      );
    case 'gray':
      return (
        background: colors.surfaceContainerHigh,
        foreground: colors.onSurfaceVariant,
      );
    default:
      return (
        background: isDark
            ? colors.primary.withValues(alpha: 0.18)
            : colors.primaryContainer.withValues(alpha: 0.6),
        foreground: colors.primary,
      );
  }
}
