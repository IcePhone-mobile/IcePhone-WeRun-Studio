import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/meeting_model.dart';
import 'package:intl/intl.dart';

/// 胶囊与提示色调（由当前主题 ColorScheme 动态解析，适配浅/深色）
enum MeetingTone { blue, teal, amber, gray, red }

extension MeetingToneStyle on MeetingTone {
  Color foreground(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    switch (this) {
      case MeetingTone.blue:
        return scheme.primary;
      case MeetingTone.teal:
        return scheme.onTertiaryContainer;
      case MeetingTone.amber:
        return isDark ? const Color(0xFFFCD34D) : const Color(0xFF925221);
      case MeetingTone.gray:
        return scheme.onSurfaceVariant;
      case MeetingTone.red:
        return scheme.error;
    }
  }

  Color background(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = scheme.brightness == Brightness.dark;
    switch (this) {
      case MeetingTone.blue:
        return scheme.primaryContainer;
      case MeetingTone.teal:
        return scheme.tertiaryContainer;
      case MeetingTone.amber:
        return isDark ? const Color(0xFF451A03) : const Color(0xFFFFF2E5);
      case MeetingTone.gray:
        return scheme.surfaceContainerHigh;
      case MeetingTone.red:
        return scheme.error.withValues(alpha: isDark ? 0.22 : 0.12);
    }
  }
}

MeetingTone stageTone(MeetingStage stage) {
  switch (stage) {
    case MeetingStage.upcoming:
      return MeetingTone.blue;
    case MeetingStage.checkin:
      return MeetingTone.teal;
    case MeetingStage.ended:
    case MeetingStage.canceled:
      return MeetingTone.gray;
  }
}

MeetingTone attendanceTone(AttendanceStatus status) {
  switch (status) {
    case AttendanceStatus.signed:
    case AttendanceStatus.makeupApproved:
      return MeetingTone.teal;
    case AttendanceStatus.makeupPending:
    case AttendanceStatus.makeupRejected:
      return MeetingTone.amber;
    case AttendanceStatus.absent:
    case AttendanceStatus.leave:
      return MeetingTone.gray;
  }
}

/// 列表里的时间：`12-19 16:00–17:00`
String meetingRange(MeetingModel meeting) =>
    '${DateFormat('MM-dd HH:mm').format(meeting.startAt)}'
    '–${DateFormat('HH:mm').format(meeting.endAt)}';

/// 详情里的时间：跨天时结束时间带日期
String meetingSpan(MeetingModel meeting) {
  final sameDay =
      meeting.startAt.year == meeting.endAt.year &&
      meeting.startAt.month == meeting.endAt.month &&
      meeting.startAt.day == meeting.endAt.day;
  final end = sameDay
      ? DateFormat('HH:mm').format(meeting.endAt)
      : DateFormat('yyyy-MM-dd HH:mm').format(meeting.endAt);
  return '${DateFormat('yyyy-MM-dd HH:mm').format(meeting.startAt)} — $end';
}

String meetingStamp(DateTime time) => DateFormat('MM-dd HH:mm').format(time);

String meetingDateTime(DateTime time) =>
    DateFormat('yyyy/MM/dd HH:mm').format(time);

/// 胶囊标签
class MeetingPill extends StatelessWidget {
  final String text;
  final MeetingTone tone;

  const MeetingPill({super.key, required this.text, this.tone = MeetingTone.gray});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: tone.background(context),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10,
          height: 1.3,
          fontWeight: FontWeight.w700,
          color: tone.foreground(context),
        ),
      ),
    );
  }
}

/// 分区标题：左侧标题，右侧数量
class MeetingSectionTitle extends StatelessWidget {
  final String title;
  final String? trailing;

  const MeetingSectionTitle({super.key, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: scheme.onSurface,
                letterSpacing: -0.3,
              ),
            ),
          ),
          if (trailing != null)
            Text(
              trailing!,
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

/// 卡片面板
class MeetingPanel extends StatelessWidget {
  final String? title;
  final Widget? trailing;
  final List<Widget> children;

  const MeetingPanel({
    super.key,
    this.title,
    this.trailing,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      title!,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
          ...children,
        ],
      ),
    );
  }
}

/// 键值行
class MeetingKv extends StatelessWidget {
  final List<(String, String)> rows;

  const MeetingKv({super.key, required this.rows});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ConstrainedBox(
                    constraints: const BoxConstraints(minWidth: 63),
                    child: Text(
                      rows[i].$1,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      rows[i].$2,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.45,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// 列表项：图标 + 标题 + 两行说明 + 标签 + 箭头
class MeetingItemTile extends StatelessWidget {
  final IconData icon;
  final MeetingTone tone;
  final String title;
  final String source;
  final String meta;
  final String tag;
  final MeetingTone tagTone;
  final VoidCallback onTap;

  const MeetingItemTile({
    super.key,
    this.icon = Icons.calendar_today_outlined,
    required this.tone,
    required this.title,
    required this.source,
    required this.meta,
    required this.tag,
    required this.tagTone,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surfaceContainer,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          constraints: const BoxConstraints(minHeight: 70),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
          decoration: BoxDecoration(
            border: Border.all(color: scheme.outlineVariant),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: tone.background(context),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 18, color: tone.foreground(context)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.35,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      source,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    Text(
                      meta,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              MeetingPill(text: tag, tone: tagTone),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right,
                size: 15,
                color: scheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 变更记录时间线
class MeetingTimeline extends StatelessWidget {
  final List<MeetingLog> logs;

  const MeetingTimeline({super.key, required this.logs});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final log in logs)
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                margin: const EdgeInsets.only(left: 3),
                padding: const EdgeInsets.fromLTRB(13, 5, 0, 8),
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(color: scheme.outlineVariant),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      log.label,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.4,
                        color: scheme.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        meetingStamp(log.time),
                        if (log.actorName.isNotEmpty) log.actorName,
                        if (log.detail.isNotEmpty) log.detail,
                      ].join(' · '),
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: -3.6,
                top: 9,
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: scheme.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

/// 虚线边框空态
class MeetingEmpty extends StatelessWidget {
  final String title;
  final String? subtitle;

  const MeetingEmpty({super.key, required this.title, this.subtitle});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return CustomPaint(
      painter: _DashedBorderPainter(color: scheme.outline, radius: 14),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 21),
        alignment: Alignment.center,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.calendar_today_outlined,
              size: 20,
              color: scheme.primary,
            ),
            const SizedBox(height: 4),
            Text(
              title,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: scheme.onSurface,
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 4),
              Text(
                subtitle!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.5,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// 提示条
class MeetingNote extends StatelessWidget {
  final String text;
  final MeetingTone tone;

  const MeetingNote(this.text, {super.key, this.tone = MeetingTone.gray});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tinted = tone != MeetingTone.gray;
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
      decoration: BoxDecoration(
        color: tinted ? tone.background(context) : scheme.surfaceContainerHigh,
        border: Border.all(
          color: tinted ? Colors.transparent : scheme.outlineVariant,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          height: 1.6,
          color: tinted ? tone.foreground(context) : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

class _DashedBorderPainter extends CustomPainter {
  final Color color;
  final double radius;

  const _DashedBorderPainter({required this.color, required this.radius});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      );
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final end = distance + 5;
        canvas.drawPath(
          metric.extractPath(distance, end > metric.length ? metric.length : end),
          paint,
        );
        distance = end + 4;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

/// 主按钮（小）
ButtonStyle meetingPrimaryStyle(BuildContext context, {bool small = true}) {
  final scheme = Theme.of(context).colorScheme;
  return FilledButton.styleFrom(
    backgroundColor: scheme.primary,
    foregroundColor: scheme.onPrimary,
    elevation: 0,
    minimumSize: Size(0, small ? 36 : 42),
    padding: EdgeInsets.symmetric(horizontal: small ? 12 : 16),
    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
  );
}

/// 次要按钮（小）
ButtonStyle meetingOutlineStyle(
  BuildContext context, {
  bool small = true,
  Color? color,
}) {
  final scheme = Theme.of(context).colorScheme;
  final tone = color ?? scheme.onSurface;
  final isError = tone == scheme.error;
  return OutlinedButton.styleFrom(
    foregroundColor: tone,
    minimumSize: Size(0, small ? 36 : 42),
    padding: EdgeInsets.symmetric(horizontal: small ? 12 : 16),
    textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
    side: BorderSide(
      color: isError ? scheme.error.withValues(alpha: 0.4) : scheme.outline,
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(9)),
  );
}

/// 表单字段标题
class MeetingFieldLabel extends StatelessWidget {
  final String text;

  const MeetingFieldLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          color: scheme.onSurface,
        ),
      ),
    );
  }
}

InputDecoration meetingInputDecoration(BuildContext context, {String? hint}) {
  final scheme = Theme.of(context).colorScheme;
  return InputDecoration(
    hintText: hint,
    counterText: '',
    hintStyle: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
    isDense: true,
    filled: true,
    fillColor: scheme.surfaceContainer,
    contentPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 11),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: scheme.outline),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: scheme.outline),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(8),
      borderSide: BorderSide(color: scheme.primary, width: 1.6),
    ),
  );
}

/// 通用弹窗外壳
class MeetingDialogShell extends StatelessWidget {
  final String title;
  final List<Widget> fields;
  final List<Widget> actions;

  const MeetingDialogShell({
    super.key,
    required this.title,
    required this.fields,
    required this.actions,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dialog(
      backgroundColor: scheme.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 398, maxHeight: 620),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 19,
                  height: 1.25,
                  fontWeight: FontWeight.w700,
                  color: scheme.onSurface,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 12),
              ...fields,
              const SizedBox(height: 13),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  for (var i = 0; i < actions.length; i++) ...[
                    if (i > 0) const SizedBox(width: 7),
                    Flexible(child: actions[i]),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 输入原因的通用弹窗
Future<String?> showMeetingTextDialog(
  BuildContext context, {
  required String title,
  String hint = '',
  String initialValue = '',
  String confirmText = '确定',
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _MeetingTextDialog(
      title: title,
      hint: hint,
      initialValue: initialValue,
      confirmText: confirmText,
    ),
  );
}

class _MeetingTextDialog extends StatefulWidget {
  final String title;
  final String hint;
  final String initialValue;
  final String confirmText;

  const _MeetingTextDialog({
    required this.title,
    required this.hint,
    required this.initialValue,
    required this.confirmText,
  });

  @override
  State<_MeetingTextDialog> createState() => _MeetingTextDialogState();
}

class _MeetingTextDialogState extends State<_MeetingTextDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialValue,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MeetingDialogShell(
      title: widget.title,
      fields: [
        TextField(
          controller: _controller,
          autofocus: true,
          maxLines: 3,
          minLines: 3,
          maxLength: 1500,
          style: const TextStyle(fontSize: 13, height: 1.5),
          decoration: meetingInputDecoration(context, hint: widget.hint),
        ),
      ],
      actions: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pop(),
          style: meetingOutlineStyle(context),
          child: const Text('返回'),
        ),
        FilledButton(
          onPressed: () {
            final text = _controller.text.trim();
            if (text.isEmpty) {
              showMeetingSnack(context, '请填写内容');
              return;
            }
            Navigator.of(context).pop(text);
          },
          style: meetingPrimaryStyle(context),
          child: Text(widget.confirmText),
        ),
      ],
    );
  }
}

void showMeetingSnack(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
      ),
    );
}
