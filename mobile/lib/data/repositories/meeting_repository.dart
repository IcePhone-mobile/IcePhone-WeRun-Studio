import 'package:icephone_mobile/data/models/meeting_model.dart';
import 'package:icephone_mobile/data/models/meeting_stats_model.dart';

/// 会议操作者：服务端应以此为准做权限校验，前端只做展示裁剪
class MeetingActor {
  final String id;
  final String name;
  final String department;
  final bool canManage;
  final bool isTeacher;

  const MeetingActor({
    required this.id,
    required this.name,
    required this.department,
    required this.canManage,
    this.isTeacher = false,
  });
}

/// 会议仓储
/// - 列表与详情按身份裁剪可见范围
/// - 所有写操作由服务端再次校验状态与权限
abstract class IMeetingRepository {
  Future<List<MeetingModel>> fetchMeetings(MeetingActor actor);

  Future<List<MeetingMember>> fetchAssignableMembers(MeetingActor actor);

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
  });

  Future<MeetingModel> respond(
    MeetingActor actor,
    String meetingId,
    MeetingResponse response, {
    String? reason,
  });

  Future<MeetingModel> reschedule(
    MeetingActor actor,
    String meetingId, {
    required DateTime startAt,
    required DateTime endAt,
    required String reason,
  });

  Future<MeetingModel> cancel(
    MeetingActor actor,
    String meetingId, {
    required String reason,
  });

  Future<MeetingModel> checkIn(MeetingActor actor, String meetingId);

  Future<MeetingModel> requestMakeup(
    MeetingActor actor,
    String meetingId, {
    required String reason,
  });

  Future<MeetingModel> decideMakeup(
    MeetingActor actor,
    String meetingId,
    String inviteeId, {
    required bool approve,
    String? reason,
  });

  Future<MeetingModel> submitOutput(
    MeetingActor actor,
    String meetingId, {
    required String content,
    required String minutes,
    required String actions,
  });

  /// 部门会议统计：教师可传 ALL 合并两部门，负责人只能看本部门
  Future<MeetingStats> fetchStats(
    MeetingActor actor, {
    String? department,
    DateTime? from,
    DateTime? to,
  });
}
