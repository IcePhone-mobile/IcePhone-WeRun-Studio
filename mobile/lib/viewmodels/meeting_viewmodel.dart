import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/data/models/meeting_model.dart';
import 'package:icephone_mobile/data/repositories/meeting_repository.dart';

/// 会议模块状态：列表、候选成员与全部写操作
class MeetingViewModel extends ChangeNotifier {
  MeetingViewModel({required this.repository, required this.actor});

  final IMeetingRepository repository;
  final MeetingActor actor;

  List<MeetingModel> _meetings = const [];
  List<MeetingMember> _members = const [];
  bool _isLoading = false;
  String? _errorMessage;
  String? _actionMessage;
  bool _disposed = false;

  List<MeetingModel> get meetings => _meetings;

  List<MeetingMember> get members => _members;

  bool get isLoading => _isLoading;

  String? get errorMessage => _errorMessage;

  String? get actionMessage => _actionMessage;

  bool get canManage => actor.canManage;

  MeetingModel? meetingById(String id) {
    for (final meeting in _meetings) {
      if (meeting.id == id) return meeting;
    }
    return null;
  }

  void clearActionMessage() {
    _actionMessage = null;
  }

  Future<void> load() async {
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      _meetings = await repository.fetchMeetings(actor);
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<void> loadMembers() async {
    if (_members.isNotEmpty || !actor.canManage) return;
    try {
      _members = await repository.fetchAssignableMembers(actor);
      _safeNotify();
    } catch (error) {
      _actionMessage = error.toString();
      _safeNotify();
    }
  }

  Future<bool> create({
    required String title,
    required MeetingType type,
    required DateTime startAt,
    required DateTime endAt,
    required String venue,
    required String agenda,
    required List<String> inviteeIds,
    String? department,
    String? requestId,
  }) {
    return _run(
      () => repository.createMeeting(
        actor,
        title: title,
        type: type,
        startAt: startAt,
        endAt: endAt,
        venue: venue,
        agenda: agenda,
        inviteeIds: inviteeIds,
        department: department,
        requestId: requestId,
      ),
    );
  }

  Future<bool> respond(
    String meetingId,
    MeetingResponse response, {
    String? reason,
  }) {
    return _run(
      () => repository.respond(actor, meetingId, response, reason: reason),
    );
  }

  Future<bool> reschedule(
    String meetingId, {
    required DateTime startAt,
    required DateTime endAt,
    required String reason,
  }) {
    return _run(
      () => repository.reschedule(
        actor,
        meetingId,
        startAt: startAt,
        endAt: endAt,
        reason: reason,
      ),
    );
  }

  Future<bool> cancel(String meetingId, {required String reason}) {
    return _run(() => repository.cancel(actor, meetingId, reason: reason));
  }

  Future<bool> checkIn(String meetingId) {
    return _run(() => repository.checkIn(actor, meetingId));
  }

  Future<bool> requestMakeup(String meetingId, {required String reason}) {
    return _run(
      () => repository.requestMakeup(actor, meetingId, reason: reason),
    );
  }

  Future<bool> decideMakeup(
    String meetingId,
    String inviteeId, {
    required bool approve,
    String? reason,
  }) {
    return _run(
      () => repository.decideMakeup(
        actor,
        meetingId,
        inviteeId,
        approve: approve,
        reason: reason,
      ),
    );
  }

  Future<bool> submitOutput(
    String meetingId, {
    required String content,
    required String minutes,
    required String actions,
  }) {
    return _run(
      () => repository.submitOutput(
        actor,
        meetingId,
        content: content,
        minutes: minutes,
        actions: actions,
      ),
    );
  }

  Future<bool> _run(Future<MeetingModel> Function() action) async {
    try {
      final updated = await action();
      _meetings = _meetings
          .map((m) => m.id == updated.id ? updated : m)
          .toList();
      _actionMessage = null;
      _safeNotify();
      return true;
    } catch (error) {
      _actionMessage = error.toString();
      _safeNotify();
      return false;
    }
  }

  void _safeNotify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
