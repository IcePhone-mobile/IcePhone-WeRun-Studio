import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/data/models/timetable_models.dart';
import 'package:icephone_mobile/data/repositories/timetable_repository.dart';

class TimetableViewModel extends ChangeNotifier {
  TimetableViewModel({required this._repository});

  final ITimetableRepository _repository;

  String _year = TimetableConstants.defaultYear;
  int _week = TimetableConstants.defaultWeek;
  List<TimetableCourse> _courses = const [];
  bool _loading = false;
  bool _busy = false;
  String? _error;
  int _requestSeq = 0;

  String get year => _year;
  int get week => _week;
  List<TimetableCourse> get courses => _courses;
  bool get loading => _loading;
  bool get busy => _busy;
  String? get error => _error;

  List<TimetableCourse> get coursesInCurrentWeek =>
      _courses.where((c) => c.weeks.contains(_week)).toList();

  TimetableCourse? courseAt(String day, String slot) {
    for (final c in _courses) {
      if (c.dayOfWeek == day && c.slotCode == slot && c.weeks.contains(_week)) {
        return c;
      }
    }
    return null;
  }

  Future<void> load({bool silent = false}) async {
    final seq = ++_requestSeq;
    final requestedYear = _year;
    if (!silent) {
      _loading = true;
      _error = null;
      notifyListeners();
    }
    try {
      final result = await _repository.listCourses(academicYear: requestedYear);
      if (seq != _requestSeq) return;
      _courses = result;
      _error = null;
    } catch (e) {
      if (seq != _requestSeq) return;
      _error = _friendlyError(e);
    } finally {
      if (seq == _requestSeq) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> changeYear(String nextYear) async {
    if (_year == nextYear) return;
    _year = nextYear;
    await load();
  }

  void changeWeek(int nextWeek) {
    final clamped = nextWeek.clamp(1, TimetableConstants.weekCount);
    if (_week == clamped) return;
    _week = clamped;
    notifyListeners();
  }

  void stepWeek(int delta) => changeWeek(_week + delta);

  Future<String?> saveCourse({
    String? editingCourseId,
    required TimetableCourseDraft draft,
  }) async {
    _busy = true;
    notifyListeners();
    try {
      final saved = editingCourseId == null
          ? await _repository.createCourse(draft)
          : await _repository.updateCourse(editingCourseId, draft);
      await load(silent: true);
      if (!saved.weeks.contains(_week) && saved.weeks.isNotEmpty) {
        return '已保存课程，当前周无此课程；最早在第 ${saved.weeks.first} 周。';
      }
      return editingCourseId == null ? '已添加课程。' : '已保存修改。';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> deleteCourse(String courseId) async {
    _busy = true;
    notifyListeners();
    try {
      await _repository.deleteCourse(courseId);
      await load(silent: true);
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<TimetableImportResult> importExcel({
    required String filename,
    String? filePath,
    Uint8List? bytes,
  }) async {
    _busy = true;
    notifyListeners();
    try {
      final result = await _repository.importCourses(
        academicYear: _year,
        filename: filename,
        filePath: filePath,
        bytes: bytes,
      );
      await load(silent: true);
      return result;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<Uint8List> downloadTemplate() => _repository.downloadTemplate();

  String _friendlyError(Object e) => e.toString().replaceFirst('Exception: ', '');
}
