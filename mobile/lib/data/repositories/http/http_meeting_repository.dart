import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/data/models/meeting_model.dart';
import 'package:icephone_mobile/data/models/meeting_stats_model.dart';
import 'package:icephone_mobile/data/repositories/meeting_repository.dart';

/// 基于真实后端（/api/meetings）的会议仓储
/// 权限与状态全部由服务端判定，客户端只用 actor 裁剪展示
class HttpMeetingRepository implements IMeetingRepository {
  HttpMeetingRepository({ApiClient? apiClient})
    : _client = apiClient ?? ApiClient.instance;

  final ApiClient _client;

  @override
  Future<List<MeetingModel>> fetchMeetings(MeetingActor actor) async {
    final data = await _client.get('/api/meetings');
    return _asList(data).map(MeetingModel.fromJson).toList();
  }

  @override
  Future<List<MeetingMember>> fetchAssignableMembers(
    MeetingActor actor,
  ) async {
    final data = await _client.get('/api/meetings/members');
    return _asList(data).map(MeetingMember.fromJson).toList();
  }

  @override
  Future<MeetingModel> createMeeting(
    MeetingActor actor, {
    required String title,
    required MeetingType type,
    required DateTime startAt,
    required DateTime endAt,
    required String venue,
    required String agenda,
    required List<String> inviteeIds,
    String? department,
    String? requestId,
  }) async {
    final data = await _client.post(
      '/api/meetings',
      body: {
        'title': title,
        'type': type.name,
        'startAt': _iso(startAt),
        'endAt': _iso(endAt),
        'venue': venue,
        'agenda': agenda,
        'department': department ?? '',
        'requestId': requestId ?? '',
        'inviteeIds': inviteeIds,
      },
    );
    return MeetingModel.fromJson(_asMap(data));
  }

  @override
  Future<MeetingModel> respond(
    MeetingActor actor,
    String meetingId,
    MeetingResponse response, {
    String? reason,
  }) async {
    final action = switch (response) {
      MeetingResponse.accepted => 'accept',
      MeetingResponse.leave => 'leave',
      MeetingResponse.invited =>
        throw ArgumentError('回应方式只能接受或请假'),
    };
    final data = await _client.post(
      '/api/meetings/$meetingId/respond',
      body: {'action': action, 'reason': reason ?? ''},
    );
    return MeetingModel.fromJson(_asMap(data));
  }

  @override
  Future<MeetingModel> reschedule(
    MeetingActor actor,
    String meetingId, {
    required DateTime startAt,
    required DateTime endAt,
    required String reason,
  }) async {
    final data = await _client.post(
      '/api/meetings/$meetingId/reschedule',
      body: {'startAt': _iso(startAt), 'endAt': _iso(endAt), 'reason': reason},
    );
    return MeetingModel.fromJson(_asMap(data));
  }

  @override
  Future<MeetingModel> cancel(
    MeetingActor actor,
    String meetingId, {
    required String reason,
  }) async {
    final data = await _client.post(
      '/api/meetings/$meetingId/cancel',
      body: {'reason': reason},
    );
    return MeetingModel.fromJson(_asMap(data));
  }

  @override
  Future<MeetingModel> checkIn(MeetingActor actor, String meetingId) async {
    final data = await _client.post('/api/meetings/$meetingId/checkin');
    return MeetingModel.fromJson(_asMap(data));
  }

  @override
  Future<MeetingModel> requestMakeup(
    MeetingActor actor,
    String meetingId, {
    required String reason,
  }) async {
    final data = await _client.post(
      '/api/meetings/$meetingId/makeup',
      body: {'reason': reason},
    );
    return MeetingModel.fromJson(_asMap(data));
  }

  @override
  Future<MeetingModel> decideMakeup(
    MeetingActor actor,
    String meetingId,
    String inviteeId, {
    required bool approve,
    String? reason,
  }) async {
    final data = await _client.post(
      '/api/meetings/$meetingId/makeup/$inviteeId/decide',
      body: {'approved': approve, 'reason': reason ?? ''},
    );
    return MeetingModel.fromJson(_asMap(data));
  }

  @override
  Future<MeetingModel> submitOutput(
    MeetingActor actor,
    String meetingId, {
    required String content,
    required String minutes,
    required String actions,
  }) async {
    final data = await _client.post(
      '/api/meetings/$meetingId/output',
      body: {'content': content, 'minutes': minutes, 'actions': actions},
    );
    return MeetingModel.fromJson(_asMap(data));
  }

  @override
  Future<MeetingStats> fetchStats(
    MeetingActor actor, {
    String? department,
    DateTime? from,
    DateTime? to,
  }) async {
    final query = <String, dynamic>{};
    if (department != null && department.isNotEmpty) {
      query['department'] = department;
    }
    if (from != null) query['from'] = _date(from);
    if (to != null) query['to'] = _date(to);
    final data = await _client.get('/api/meetings/stats', queryParams: query);
    if (data is Map<String, dynamic>) return MeetingStats.fromJson(data);
    return const MeetingStats();
  }

  static String _date(DateTime value) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${value.year.toString().padLeft(4, '0')}-${two(value.month)}-'
        '${two(value.day)}';
  }

  /// 后端 LocalDateTime 为秒级，避免带毫秒影响解析
  static String _iso(DateTime value) {    String two(int v) => v.toString().padLeft(2, '0');
    return '${value.year.toString().padLeft(4, '0')}-${two(value.month)}-'
        '${two(value.day)}T${two(value.hour)}:${two(value.minute)}:'
        '${two(value.second)}';
  }

  static Iterable<Map<String, dynamic>> _asList(dynamic data) {
    if (data is List) return data.whereType<Map<String, dynamic>>();
    return const [];
  }

  static Map<String, dynamic> _asMap(dynamic data) {
    if (data is Map<String, dynamic>) return data;
    return const {};
  }
}
