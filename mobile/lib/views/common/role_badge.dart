import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/user_model.dart';

class RoleBadge extends StatelessWidget {
  final UserRole role;
  final bool departmentLead;

  const RoleBadge({super.key, required this.role, this.departmentLead = false});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isTeacher = role == UserRole.teacher;

    final bgColor = isTeacher
        ? theme.colorScheme.primary.withValues(alpha: 0.12)
        : theme.colorScheme.secondary.withValues(alpha: 0.10);

    final textColor = isTeacher
        ? theme.colorScheme.primary
        : theme.colorScheme.secondary;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        role.memberLabel(departmentLead: departmentLead),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: textColor,
        ),
      ),
    );
  }
}
