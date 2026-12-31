import 'dart:typed_data';

import 'package:icephone_mobile/core/network/api_exception.dart';
import 'package:icephone_mobile/data/models/timetable_models.dart';
import 'package:icephone_mobile/data/repositories/timetable_repository.dart';

class MockTimetableRepository implements ITimetableRepository {
  MockTimetableRepository({this.defaultDepartment = 'WeRun'}) {
    _seed();
  }

  final String defaultDepartment;
  int _seq = 100;
  final Map<String, List<TimetableCourse>> _coursesByYear = {};

  void _seed() {
    _coursesByYear[TimetableConstants.defaultYear] = [
      TimetableCourse(
        id: 'mock_1',
        academicYear: TimetableConstants.defaultYear,
        courseName: '程序设计',
        dayOfWeek: '周一',
        slotCode: '1-2',
        weeks: List.generate(16, (i) => i + 1),
        weeksText: '1-16',
        place: '教学楼 A302',
      ),
      TimetableCourse(
        id: 'mock_2',
        academicYear: TimetableConstants.defaultYear,
        courseName: '数据结构',
        dayOfWeek: '周三',
        slotCode: '5-6',
        weeks: List.generate(11, (i) => i + 10),
        weeksText: '10-20',
        place: '实验楼 B402',
      ),
      TimetableCourse(
        id: 'mock_3',
        academicYear: TimetableConstants.defaultYear,
        courseName: '创新实践',
        dayOfWeek: '周五',
        slotCode: '9-10',
        weeks: List.generate(8, (i) => i + 11),
        weeksText: '11-18',
        place: '创新中心 201',
      ),
    ];
  }

  @override
  Future<List<TimetableCourse>> listCourses({
    required String academicYear,
  }) async {
    return List.unmodifiable(_coursesByYear[academicYear] ?? const []);
  }

  @override
  Future<TimetableCourse> createCourse(TimetableCourseDraft draft) async {
    final weeks = _validateAndCheckConflict(draft, excludeId: null);
    final course = TimetableCourse(
      id: 'mock_${++_seq}',
      academicYear: draft.academicYear,
      courseName: draft.courseName.trim(),
      dayOfWeek: draft.dayOfWeek,
      slotCode: draft.slotCode,
      weeks: weeks,
      weeksText: formatTimetableWeeks(weeks),
      place: draft.place?.trim().isEmpty == true ? null : draft.place?.trim(),
    );
    _coursesByYear.putIfAbsent(draft.academicYear, () => []).add(course);
    return course;
  }

  @override
  Future<TimetableCourse> updateCourse(
    String courseId,
    TimetableCourseDraft draft,
  ) async {
    final weeks = _validateAndCheckConflict(draft, excludeId: courseId);
    final updated = TimetableCourse(
      id: courseId,
      academicYear: draft.academicYear,
      courseName: draft.courseName.trim(),
      dayOfWeek: draft.dayOfWeek,
      slotCode: draft.slotCode,
      weeks: weeks,
      weeksText: formatTimetableWeeks(weeks),
      place: draft.place?.trim().isEmpty == true ? null : draft.place?.trim(),
    );
    for (final list in _coursesByYear.values) {
      list.removeWhere((c) => c.id == courseId);
    }
    _coursesByYear.putIfAbsent(draft.academicYear, () => []).add(updated);
    return updated;
  }

  @override
  Future<void> deleteCourse(String courseId) async {
    for (final list in _coursesByYear.values) {
      list.removeWhere((c) => c.id == courseId);
    }
  }

  @override
  Future<TimetableImportResult> importCourses({
    required String academicYear,
    required String filename,
    String? filePath,
    Uint8List? bytes,
  }) async {
    final lower = filename.toLowerCase();
    if (!lower.endsWith('.xlsx') && !lower.endsWith('.csv')) {
      throw const ApiException(400, '仅支持上传 .xlsx 或 .csv 格式文件');
    }
    return TimetableImportResult(academicYear: academicYear, importedCount: 0);
  }

  @override
  Future<Uint8List> downloadTemplate() async => Uint8List(0);

  @override
  Future<AvailabilityReport> getAvailability({
    String? scope,
    required String academicYear,
    required int week,
  }) async {
    final resolvedScope = (scope == null || scope.isEmpty)
        ? defaultDepartment
        : scope;
    final total = switch (resolvedScope) {
      'WeRun' => 3,
      'IcePhone' => 2,
      _ => 5,
    };
    final unknown =
        academicYear != TimetableConstants.defaultYear
            ? total
            : (resolvedScope == 'WeRun' ? 0 : 1);
    final recorded = total - unknown;
    final mine = (_coursesByYear[academicYear] ?? const [])
        .where((c) => c.weeks.contains(week))
        .map((c) => '${c.dayOfWeek}/${c.slotCode}')
        .toSet();

    final cells = <AvailabilityCell>[];
    for (final slot in TimetableConstants.slots) {
      for (final day in TimetableConstants.days) {
        final key = '$day/$slot';
        var busy = 0;
        if (recorded > 0) {
          if (day == '周一' && slot == '1-2') {
            busy = recorded;
          } else if (mine.contains(key) && resolvedScope != 'IcePhone') {
            busy = 1;
          }
        }
        final free = recorded - busy;
        final status = (unknown > 0 || total == 0)
            ? 'unknown'
            : (busy == 0 ? 'common' : (free > 0 ? 'partial' : 'busy'));
        cells.add(
          AvailabilityCell(
            dayOfWeek: day,
            slotCode: slot,
            free: free,
            busy: busy,
            unknown: unknown,
            status: status,
          ),
        );
      }
    }

    return AvailabilityReport(
      scope: resolvedScope,
      academicYear: academicYear,
      week: week,
      total: total,
      recorded: recorded,
      unknown: unknown,
      availableScopes: TimetableConstants.availabilityScopes,
      cells: cells,
    );
  }

  List<int> _validateAndCheckConflict(
    TimetableCourseDraft draft, {
    required String? excludeId,
  }) {
    final name = draft.courseName.trim();
    if (name.isEmpty || name.length > 40) {
      throw const ApiException(400, '课程名称必填，最多 40 个字符');
    }
    final List<int> weeks;
    try {
      weeks = parseTimetableWeeks(draft.weeks);
    } on FormatException catch (e) {
      throw ApiException(400, e.message);
    }
    final existing = _coursesByYear[draft.academicYear] ?? const [];
    for (final c in existing) {
      if (excludeId != null && c.id == excludeId) continue;
      if (c.dayOfWeek == draft.dayOfWeek && c.slotCode == draft.slotCode) {
        for (final w in weeks) {
          if (c.weeks.contains(w)) {
            throw ApiException(
              400,
              '第 $w 周${c.dayOfWeek} ${c.slotCode} 节已安排「${c.courseName}」',
            );
          }
        }
      }
    }
    return weeks;
  }
}
