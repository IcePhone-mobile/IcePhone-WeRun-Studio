import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/task_models.dart';

import 'task_widgets.dart';

/// 工作台、项目详情与统计下钻共用的任务摘要卡片。
class TaskSummaryTile extends StatelessWidget {
  const TaskSummaryTile({
    super.key,
    required this.task,
    required this.onTap,
    this.showProject = true,
    this.showRequirement = false,
  });

  final TaskSummary task;
  final VoidCallback onTap;
  final bool showProject;
  final bool showRequirement;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final assignee = task.assigneeName.isEmpty ? '待分派' : task.assigneeName;
    final metaParts = <String>[
      if (showProject && task.isProjectTask && task.projectTitle.isNotEmpty)
        task.projectTitle,
      assignee,
      '截止 ${formatTaskDateTime(task.dueAt, withYear: false)}',
      if (showRequirement && task.isProjectTask)
        task.requiredForClose ? '必需' : '选做',
    ];
    final hasExtraChips =
        task.isOpenForClaim ||
        task.hasAppliedClaim ||
        task.currentOverdue ||
        task.overdueDone;

    return Material(
      color: colors.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: colors.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            task.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colors.onSurface,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        TaskStatusChip(status: task.status, compact: true),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      metaParts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontSize: 11.5,
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    if (hasExtraChips) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          if (task.isOpenForClaim)
                            const TaskMetaChip(
                              label: '可申请认领',
                              icon: Icons.campaign_outlined,
                              emphasized: true,
                            ),
                          if (task.hasAppliedClaim)
                            TaskMetaChip(
                              label:
                                  '我的申请 · ${taskClaimStatusLabel(task.myClaimStatus)}',
                              icon: Icons.assignment_outlined,
                              emphasized: true,
                            ),
                          if (task.currentOverdue || task.overdueDone)
                            TaskOverdueBadges(
                              currentOverdue: task.currentOverdue,
                              overdueDone: task.overdueDone,
                            ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: colors.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
