import 'package:flutter/material.dart';
import 'package:icephone_mobile/views/common/empty_state.dart';

class CollaborationPlaceholder extends StatelessWidget {
  const CollaborationPlaceholder({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
  });

  final String title;
  final String description;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: EmptyState(title: title, subtitle: description, icon: icon),
        ),
      ),
    );
  }
}
