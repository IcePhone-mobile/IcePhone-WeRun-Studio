import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/data/models/timetable_models.dart';
import 'package:icephone_mobile/data/repositories/timetable_repository.dart';

class AvailabilityViewModel extends ChangeNotifier {
  AvailabilityViewModel({
    required this._repository,
    String? initialScope,
  }) : _scope = (initialScope != null && initialScope.isNotEmpty)
           ? initialScope
           : null;

  final ITimetableRepository _repository;

  String? _scope;
  String _year = TimetableConstants.defaultYear;
  int _week = TimetableConstants.defaultWeek;
  AvailabilityReport? _report;
  bool _loading = false;
  String? _error;
  int _requestSeq = 0;

  String get scope =>
      _scope ?? _report?.scope ?? TimetableConstants.availabilityScopes.first;
  String get year => _year;
  int get week => _week;
  AvailabilityReport? get report => _report;
  bool get loading => _loading;
  String? get error => _error;
  List<String> get availableScopes =>
      _report?.availableScopes ?? TimetableConstants.availabilityScopes;

  Future<void> load({bool silent = false}) async {
    final seq = ++_requestSeq;
    final requestedScope = _scope;
    final requestedYear = _year;
    final requestedWeek = _week;
    if (!silent) {
      _loading = true;
      _error = null;
      notifyListeners();
    }
    try {
      final result = await _repository.getAvailability(
        scope: requestedScope,
        academicYear: requestedYear,
        week: requestedWeek,
      );
      if (seq != _requestSeq) return;
      _report = result;
      _scope = result.scope;
      _error = null;
    } catch (e) {
      if (seq != _requestSeq) return;
      _error = e.toString().replaceFirst('Exception: ', '');
    } finally {
      if (seq == _requestSeq) {
        _loading = false;
        notifyListeners();
      }
    }
  }

  Future<void> changeScope(String nextScope) async {
    if (scope == nextScope) return;
    _scope = nextScope;
    await load();
  }

  Future<void> changeYear(String nextYear) async {
    if (_year == nextYear) return;
    _year = nextYear;
    await load();
  }

  Future<void> changeWeek(int nextWeek) async {
    final clamped = nextWeek.clamp(1, TimetableConstants.weekCount);
    if (_week == clamped) return;
    _week = clamped;
    await load();
  }
}
