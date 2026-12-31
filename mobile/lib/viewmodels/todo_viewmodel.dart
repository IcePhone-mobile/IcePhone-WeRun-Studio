import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/data/models/todo_models.dart';
import 'package:icephone_mobile/data/repositories/todo_repository.dart';

class TodoViewModel extends ChangeNotifier {
  TodoViewModel({required this._repository});

  final ITodoRepository _repository;

  TodoSummary? _summary;
  String _status = 'pending'; // pending / done
  String _order = 'soon'; // soon / recent
  bool _loading = false;
  String? _error;
  int _requestSeq = 0;

  TodoSummary? get summary => _summary;
  String get status => _status;
  String get order => _order;
  bool get loading => _loading;
  String? get error => _error;
  List<TodoItem> get items => _summary?.items ?? const [];

  Future<void> load({bool silent = false}) async {
    final seq = ++_requestSeq;
    final requestedStatus = _status;
    final requestedOrder = _order;
    if (!silent) {
      _loading = true;
      _error = null;
      notifyListeners();
    }
    try {
      final result = await _repository.getTodos(
        status: requestedStatus,
        order: requestedOrder,
      );
      if (seq != _requestSeq) return;
      _summary = result;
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

  Future<void> selectStatus(String nextStatus) async {
    if (_status == nextStatus) return;
    _status = nextStatus;
    _order = nextStatus == 'done' ? 'recent' : 'soon';
    await load(silent: _summary != null);
  }

  Future<void> selectOrder(String nextOrder) async {
    if (_order == nextOrder) return;
    _order = nextOrder;
    await load(silent: _summary != null);
  }
}
