/// 统一待办模块数据实体，与后端 `/api/todos` 视图对齐。
library;

class TodoItem {
  const TodoItem({
    required this.key,
    required this.targetType,
    required this.targetId,
    required this.title,
    required this.tag,
    required this.tone,
    required this.icon,
    required this.source,
    required this.actorName,
    required this.detail,
    required this.time,
    required this.timeLabel,
    required this.status,
    required this.canOpenDetail,
  });

  final String key;
  final String targetType; // task / meeting
  final String targetId;
  final String title;
  final String tag;
  final String tone; // blue / amber / teal / gray
  final String icon; // clipboard / calendar / checkCircle / file
  final String source;
  final String actorName;
  final String detail;
  final DateTime? time;
  final String timeLabel;
  final String status; // pending / done
  final bool canOpenDetail;

  bool get isTask => targetType == 'task';
  bool get isMeeting => targetType == 'meeting';

  factory TodoItem.fromJson(Map<String, dynamic> json) => TodoItem(
    key: json['key']?.toString() ?? '',
    targetType: json['targetType']?.toString() ?? '',
    targetId: json['targetId']?.toString() ?? '',
    title: json['title']?.toString() ?? '',
    tag: json['tag']?.toString() ?? '',
    tone: json['tone']?.toString() ?? 'blue',
    icon: json['icon']?.toString() ?? 'clipboard',
    source: json['source']?.toString() ?? '',
    actorName: json['actorName']?.toString() ?? '',
    detail: json['detail']?.toString() ?? '',
    time: json['time'] == null
        ? null
        : DateTime.tryParse(json['time'].toString())?.toLocal(),
    timeLabel: json['timeLabel']?.toString() ?? '截止',
    status: json['status']?.toString() ?? 'pending',
    canOpenDetail: json['canOpenDetail'] == true,
  );
}

class TodoSummary {
  const TodoSummary({
    required this.serverNow,
    required this.userName,
    required this.userDepartment,
    required this.canUseTimetable,
    required this.canViewAvailability,
    required this.pendingCount,
    required this.todayCount,
    required this.doneCount,
    required this.items,
  });

  final DateTime serverNow;
  final String userName;
  final String userDepartment;
  final bool canUseTimetable;
  final bool canViewAvailability;
  final int pendingCount;
  final int todayCount;
  final int doneCount;
  final List<TodoItem> items;

  factory TodoSummary.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map>()
              .map((e) => TodoItem.fromJson(Map<String, dynamic>.from(e)))
              .toList()
        : const <TodoItem>[];
    return TodoSummary(
      serverNow: json['serverNow'] == null
          ? DateTime.now()
          : (DateTime.tryParse(json['serverNow'].toString())?.toLocal() ??
                DateTime.now()),
      userName: json['userName']?.toString() ?? '',
      userDepartment: json['userDepartment']?.toString() ?? '',
      canUseTimetable: json['canUseTimetable'] == true,
      canViewAvailability: json['canViewAvailability'] != false,
      pendingCount: (json['pendingCount'] as num?)?.toInt() ?? 0,
      todayCount: (json['todayCount'] as num?)?.toInt() ?? 0,
      doneCount: (json['doneCount'] as num?)?.toInt() ?? 0,
      items: items,
    );
  }
}

String formatTodoStamp(DateTime? value, {bool withYear = false}) {
  if (value == null) return '—';
  final local = value.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  final md = '${two(local.month)}-${two(local.day)}';
  final hm = '${two(local.hour)}:${two(local.minute)}';
  return withYear ? '${local.year}-$md $hm' : '$md $hm';
}

String formatTodoHeroDate(DateTime value) {
  final local = value.toLocal();
  const weekdays = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  final weekday = weekdays[(local.weekday - 1).clamp(0, 6)];
  return '${local.month} 月 ${local.day} 日 $weekday';
}
