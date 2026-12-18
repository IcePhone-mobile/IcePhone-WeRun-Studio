import 'package:flutter/material.dart';
import 'package:icephone_mobile/views/collaboration/widgets/collaboration_placeholder.dart';

class CollaborationMeetingsView extends StatelessWidget {
  const CollaborationMeetingsView({super.key});

  @override
  Widget build(BuildContext context) {
    return const CollaborationPlaceholder(
      title: '会议功能准备中',
      description: '这里将展示与你相关的会议安排和参会事项。',
      icon: Icons.event_outlined,
    );
  }
}
