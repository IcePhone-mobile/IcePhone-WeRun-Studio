/// 部门会议统计中的单场明细
class MeetingStatsItem {
  final String id;
  final String title;
  final String type;
  final String department;
  final DateTime? startAt;
  final bool canceled;
  final bool finished;
  final int expected;
  final int checkedIn;
  final int makeup;
  final bool outputArchived;

  const MeetingStatsItem({
    required this.id,
    required this.title,
    required this.type,
    required this.department,
    this.startAt,
    this.canceled = false,
    this.finished = false,
    this.expected = 0,
    this.checkedIn = 0,
    this.makeup = 0,
    this.outputArchived = false,
  });

  factory MeetingStatsItem.fromJson(Map<String, dynamic> json) {
    return MeetingStatsItem(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      type: json['type'] as String? ?? '',
      department: json['department'] as String? ?? '',
      startAt: DateTime.tryParse(json['startAt'] as String? ?? ''),
      canceled: json['canceled'] == true,
      finished: json['finished'] == true,
      expected: (json['expected'] as num?)?.toInt() ?? 0,
      checkedIn: (json['checkedIn'] as num?)?.toInt() ?? 0,
      makeup: (json['makeup'] as num?)?.toInt() ?? 0,
      outputArchived: json['outputArchived'] == true,
    );
  }
}

/// 部门内会议统计，口径见需求文档 §7
class MeetingStats {
  final String department;
  final DateTime? from;
  final DateTime? to;
  final int sessions;
  final int finishedSessions;
  final int expectedAttendances;
  final int normalCheckins;
  final int makeupCheckins;

  /// 零分母为 null，前端显示「—」
  final double? attendanceRate;
  final int outputRequired;
  final int outputArchived;
  final List<MeetingStatsItem> items;

  const MeetingStats({
    this.department = '',
    this.from,
    this.to,
    this.sessions = 0,
    this.finishedSessions = 0,
    this.expectedAttendances = 0,
    this.normalCheckins = 0,
    this.makeupCheckins = 0,
    this.attendanceRate,
    this.outputRequired = 0,
    this.outputArchived = 0,
    this.items = const [],
  });

  String get attendanceRateLabel {
    final rate = attendanceRate;
    if (rate == null) return '—';
    return '${(rate * 100).round()}%';
  }

  String get rangeLabel {
    String fmt(DateTime? value) {
      if (value == null) return '';
      String two(int v) => v.toString().padLeft(2, '0');
      return '${value.year}-${two(value.month)}-${two(value.day)}';
    }

    final start = fmt(from);
    final end = fmt(to);
    if (start.isEmpty || end.isEmpty) return '全部时间';
    return '$start 至 $end';
  }

  factory MeetingStats.fromJson(Map<String, dynamic> json) {
    final rawItems = json['items'];
    return MeetingStats(
      department: json['department'] as String? ?? '',
      from: DateTime.tryParse(json['from'] as String? ?? ''),
      to: DateTime.tryParse(json['to'] as String? ?? ''),
      sessions: (json['sessions'] as num?)?.toInt() ?? 0,
      finishedSessions: (json['finishedSessions'] as num?)?.toInt() ?? 0,
      expectedAttendances: (json['expectedAttendances'] as num?)?.toInt() ?? 0,
      normalCheckins: (json['normalCheckins'] as num?)?.toInt() ?? 0,
      makeupCheckins: (json['makeupCheckins'] as num?)?.toInt() ?? 0,
      attendanceRate: (json['attendanceRate'] as num?)?.toDouble(),
      outputRequired: (json['outputRequired'] as num?)?.toInt() ?? 0,
      outputArchived: (json['outputArchived'] as num?)?.toInt() ?? 0,
      items: rawItems is List
          ? rawItems
                .whereType<Map<String, dynamic>>()
                .map(MeetingStatsItem.fromJson)
                .toList()
          : const [],
    );
  }
}
