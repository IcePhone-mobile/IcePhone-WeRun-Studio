/// 个人课表与成员空闲时间表数据实体与常量。
library;

class TimetableConstants {
  const TimetableConstants._();

  static const List<String> years = ['2025-2026', '2026-2027', '2027-2028'];
  static const String defaultYear = '2026-2027';
  static const int defaultWeek = 12;
  static const int weekCount = 30;
  static const int maxFileSizeBytes = 1024 * 1024;
  static const int maxRows = 200;

  static const List<String> days = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
  static const List<String> slots = [
    '1-2',
    '3-4',
    '5-6',
    '7-8',
    '9-10',
    '11-12',
  ];

  static const List<({String label, List<String> slots})> periods = [
    (label: '上午', slots: ['1-2', '3-4']),
    (label: '下午', slots: ['5-6', '7-8']),
    (label: '晚上', slots: ['9-10', '11-12']),
  ];

  static const Map<String, ({String start, String end})> slotTimes = {
    '1-2': (start: '08:00', end: '08:45'),
    '3-4': (start: '10:05', end: '11:50'),
    '5-6': (start: '14:00', end: '15:45'),
    '7-8': (start: '16:05', end: '17:50'),
    '9-10': (start: '18:40', end: '20:25'),
    '11-12': (start: '20:45', end: '22:30'),
  };

  static const List<String> availabilityScopes = ['all', 'IcePhone', 'WeRun'];

  static String scopeLabel(String scope) => scope == 'all' ? '全部成员' : scope;

  static String slotRange(String slot) {
    final t = slotTimes[slot];
    return t == null ? slot : '${t.start}–${t.end}';
  }
}

class TimetableCourse {
  const TimetableCourse({
    required this.id,
    required this.academicYear,
    required this.courseName,
    required this.dayOfWeek,
    required this.slotCode,
    required this.weeks,
    required this.weeksText,
    this.place,
  });

  final String id;
  final String academicYear;
  final String courseName;
  final String dayOfWeek;
  final String slotCode;
  final List<int> weeks;
  final String weeksText;
  final String? place;

  factory TimetableCourse.fromJson(Map<String, dynamic> json) {
    final rawWeeks = json['weeks'];
    final weeks = rawWeeks is List
        ? rawWeeks.whereType<num>().map((e) => e.toInt()).toList()
        : const <int>[];
    final place = json['place']?.toString().trim();
    return TimetableCourse(
      id: json['id']?.toString() ?? '',
      academicYear: json['academicYear']?.toString() ?? '',
      courseName: json['courseName']?.toString() ?? '',
      dayOfWeek: json['dayOfWeek']?.toString() ?? '',
      slotCode: json['slotCode']?.toString() ?? '',
      weeks: weeks,
      weeksText: json['weeksText']?.toString() ?? weeks.join(','),
      place: (place == null || place.isEmpty) ? null : place,
    );
  }
}

class TimetableCourseDraft {
  const TimetableCourseDraft({
    required this.academicYear,
    required this.courseName,
    required this.dayOfWeek,
    required this.slotCode,
    required this.weeks,
    this.place,
  });

  final String academicYear;
  final String courseName;
  final String dayOfWeek;
  final String slotCode;
  final String weeks;
  final String? place;

  Map<String, dynamic> toJson() => {
    'academicYear': academicYear,
    'courseName': courseName,
    'dayOfWeek': dayOfWeek,
    'slotCode': slotCode,
    'weeks': weeks,
    'place': place,
  };
}

class TimetableImportResult {
  const TimetableImportResult({
    required this.academicYear,
    required this.importedCount,
  });

  final String academicYear;
  final int importedCount;

  factory TimetableImportResult.fromJson(Map<String, dynamic> json) =>
      TimetableImportResult(
        academicYear: json['academicYear']?.toString() ?? '',
        importedCount: (json['importedCount'] as num?)?.toInt() ?? 0,
      );
}

class AvailabilityCell {
  const AvailabilityCell({
    required this.dayOfWeek,
    required this.slotCode,
    required this.free,
    required this.busy,
    required this.unknown,
    required this.status,
  });

  final String dayOfWeek;
  final String slotCode;
  final int free;
  final int busy;
  final int unknown;
  final String status; // common / partial / busy / unknown

  String get statusLabel => switch (status) {
    'common' => '均无课',
    'partial' => '部分',
    'busy' => '均有课',
    _ => '待确认',
  };

  factory AvailabilityCell.fromJson(Map<String, dynamic> json) =>
      AvailabilityCell(
        dayOfWeek: json['dayOfWeek']?.toString() ?? '',
        slotCode: json['slotCode']?.toString() ?? '',
        free: (json['free'] as num?)?.toInt() ?? 0,
        busy: (json['busy'] as num?)?.toInt() ?? 0,
        unknown: (json['unknown'] as num?)?.toInt() ?? 0,
        status: json['status']?.toString() ?? 'unknown',
      );
}

class AvailabilityReport {
  const AvailabilityReport({
    required this.scope,
    required this.academicYear,
    required this.week,
    required this.total,
    required this.recorded,
    required this.unknown,
    required this.availableScopes,
    required this.cells,
  });

  final String scope;
  final String academicYear;
  final int week;
  final int total;
  final int recorded;
  final int unknown;
  final List<String> availableScopes;
  final List<AvailabilityCell> cells;

  AvailabilityCell? cellAt(String day, String slot) {
    for (final cell in cells) {
      if (cell.dayOfWeek == day && cell.slotCode == slot) return cell;
    }
    return null;
  }

  factory AvailabilityReport.fromJson(Map<String, dynamic> json) {
    final rawScopes = json['availableScopes'];
    final scopes = rawScopes is List
        ? rawScopes.map((e) => e.toString()).toList()
        : TimetableConstants.availabilityScopes;
    final rawCells = json['cells'];
    final cells = rawCells is List
        ? rawCells
              .whereType<Map>()
              .map(
                (e) => AvailabilityCell.fromJson(Map<String, dynamic>.from(e)),
              )
              .toList()
        : const <AvailabilityCell>[];
    return AvailabilityReport(
      scope: json['scope']?.toString() ?? 'all',
      academicYear:
          json['academicYear']?.toString() ?? TimetableConstants.defaultYear,
      week:
          (json['week'] as num?)?.toInt() ?? TimetableConstants.defaultWeek,
      total: (json['total'] as num?)?.toInt() ?? 0,
      recorded: (json['recorded'] as num?)?.toInt() ?? 0,
      unknown: (json['unknown'] as num?)?.toInt() ?? 0,
      availableScopes: scopes,
      cells: cells,
    );
  }
}

/// 解析周次表达式（如 `1-8,10,12`），供前端表单即时校验与 Mock 使用。
List<int> parseTimetableWeeks(String raw) {
  final text = raw
      .trim()
      .replaceAll(RegExp('[－—–]'), '-')
      .replaceAll(RegExp('[，、]'), ',');
  if (text.isEmpty || text.length > 120) {
    throw const FormatException('周次请填写 1–30 内的单周或范围，如 1-8,10,12');
  }
  final set = <int>{};
  final reg = RegExp(r'^(\d{1,2})(?:\s*-\s*(\d{1,2}))?$');
  for (final part in text.split(',')) {
    final match = reg.firstMatch(part.trim());
    if (match == null) {
      throw const FormatException('周次须在第 1–30 周内，且起始周不能大于结束周');
    }
    final from = int.parse(match.group(1)!);
    final to = match.group(2) == null ? from : int.parse(match.group(2)!);
    if (from < 1 || to > TimetableConstants.weekCount || from > to) {
      throw const FormatException('周次须在第 1–30 周内，且起始周不能大于结束周');
    }
    for (var w = from; w <= to; w++) {
      set.add(w);
    }
  }
  return set.toList()..sort();
}

String formatTimetableWeeks(List<int> weeks) {
  if (weeks.isEmpty) return '';
  final sorted = [...weeks]..sort();
  final parts = <String>[];
  var start = sorted.first;
  var prev = start;
  for (var i = 1; i < sorted.length; i++) {
    final cur = sorted[i];
    if (cur == prev + 1) {
      prev = cur;
    } else {
      parts.add(start == prev ? '$start' : '$start-$prev');
      start = cur;
      prev = cur;
    }
  }
  parts.add(start == prev ? '$start' : '$start-$prev');
  return parts.join(',');
}
