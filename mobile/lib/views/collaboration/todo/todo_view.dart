import 'package:flutter/material.dart';
import 'package:icephone_mobile/views/collaboration/widgets/collaboration_placeholder.dart';

class CollaborationTodoView extends StatelessWidget {
  const CollaborationTodoView({super.key});

  @override
  Widget build(BuildContext context) {
    return const CollaborationPlaceholder(
      title: '待办功能准备中',
      description: '这里将集中展示需要你处理的任务和会议事项。',
      icon: Icons.fact_check_outlined,
    );
  }
}
