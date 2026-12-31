import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/task_models.dart';

/// 让用户选择日期和时分，并组合为本地 DateTime。
Future<DateTime?> pickTaskDateTime(
  BuildContext context, {
  DateTime? initial,
  DateTime? firstDate,
}) async {
  final now = DateTime.now();
  final start = firstDate ?? DateTime(now.year, now.month, now.day);
  var seed = initial ?? now.add(const Duration(days: 7));
  if (seed.isBefore(start)) seed = start;
  final date = await showDatePicker(
    context: context,
    initialDate: seed,
    firstDate: start,
    lastDate: DateTime(now.year + 5, 12, 31),
    helpText: '选择日期',
    cancelText: '取消',
    confirmText: '下一步',
  );
  if (date == null || !context.mounted) return null;
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(seed),
    helpText: '选择时间',
    cancelText: '取消',
    confirmText: '完成',
  );
  if (time == null) return null;
  return DateTime(date.year, date.month, date.day, time.hour, time.minute);
}

class TaskDateTimeField extends StatelessWidget {
  const TaskDateTimeField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.errorText,
    this.hint = '请选择日期与时间',
    this.enabled = true,
  });

  final String label;
  final DateTime? value;
  final VoidCallback onTap;
  final String? errorText;
  final String hint;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: enabled ? onTap : null,
      borderRadius: BorderRadius.circular(8),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: errorText,
          prefixIcon: const Icon(Icons.event_rounded, size: 20),
          suffixIcon: const Icon(Icons.expand_more_rounded, size: 20),
          enabled: enabled,
        ),
        child: Text(
          value == null ? hint : formatTaskDateTime(value),
          style: theme.textTheme.bodyMedium?.copyWith(
            color: value == null
                ? theme.colorScheme.onSurfaceVariant
                : theme.colorScheme.onSurface,
          ),
        ),
      ),
    );
  }
}

class TaskDialogShell extends StatelessWidget {
  const TaskDialogShell({
    super.key,
    required this.title,
    required this.content,
    required this.actions,
    this.subtitle,
    this.busy = false,
  });

  final String title;
  final String? subtitle;
  final Widget content;
  final List<Widget> actions;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      titlePadding: const EdgeInsets.fromLTRB(20, 18, 8, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      title: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleLarge),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    subtitle!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: '关闭',
            onPressed: busy ? null : () => Navigator.of(context).pop(false),
            icon: const Icon(Icons.close_rounded),
          ),
        ],
      ),
      content: SizedBox(
        width: 500,
        child: SingleChildScrollView(
          padding: const EdgeInsets.only(top: 10, bottom: 8),
          child: content,
        ),
      ),
      actions: actions,
    );
  }
}

class TaskDialogError extends StatelessWidget {
  const TaskDialogError({super.key, this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    if (message == null || message!.isEmpty) return const SizedBox.shrink();
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: colors.errorContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 18,
            color: colors.onErrorContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: colors.onErrorContainer,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

InputDecoration taskInputDecoration(String label, {String? hint}) =>
    InputDecoration(labelText: label, hintText: hint);
