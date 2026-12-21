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
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 13, 12, 13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      task.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        height: 1.3,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  TaskStatusChip(status: task.status, compact: true),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: colors.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  if (showProject && task.isProjectTask)
                    TaskMetaChip(
                      label: task.projectTitle,
                      icon: Icons.folder_outlined,
                    ),
                  TaskMetaChip(
                    label: assignee,
                    icon: Icons.person_outline_rounded,
                  ),
                  TaskMetaChip(
                    label: formatTaskDateTime(task.dueAt, withYear: false),
                    icon: Icons.event_outlined,
                  ),
                  if (showRequirement && task.isProjectTask)
                    TaskMetaChip(
                      label: task.requiredForClose ? '必需子任务' : '选做子任务',
                      icon: task.requiredForClose
                          ? Icons.priority_high_rounded
                          : Icons.remove_circle_outline_rounded,
                    ),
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
          ),
        ),
      ),
    );
  }
}
