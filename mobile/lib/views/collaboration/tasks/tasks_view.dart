import 'package:flutter/material.dart';
import 'package:icephone_mobile/views/collaboration/widgets/collaboration_placeholder.dart';

class CollaborationTasksView extends StatelessWidget {
  const CollaborationTasksView({super.key});

  @override
  Widget build(BuildContext context) {
    return const CollaborationPlaceholder(
      title: '任务功能准备中',
      description: '这里将展示你有权查看的项目、任务及执行进度。',
      icon: Icons.assignment_outlined,
    );
  }
}
