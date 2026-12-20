import 'package:flutter/material.dart';

/// 会议类型：决定会后产出是否必交
enum MeetingType {
  group('组会'),
  internal('内部集会'),
  exchange('交流预约');

  const MeetingType(this.label);

  final String label;

  bool get requiresOutput => this != MeetingType.internal;

  String get outputTitle {
    switch (this) {
      case MeetingType.group:
        return '周报';
      case MeetingType.exchange:
        return '交流成果';
      case MeetingType.internal:
        return '会议产出';
    }
  }

  static MeetingType fromName(String? name) {
    return MeetingType.values.firstWhere(
      (t) => t.name == name,
      orElse: () => MeetingType.group,
    );
  }
}

/// 会议阶段：由时间与取消标记推导，不落库
enum MeetingStage {
  upcoming('未开始'),
  checkin('签到开放'),
  ended('已结束'),
  canceled('已取消');

  const MeetingStage(this.label);

  final String label;
}

/// 受邀响应状态
enum MeetingResponse {
  invited('待回应'),
  accepted('已接受'),
  leave('已请假');

  const MeetingResponse(this.label);

  final String label;
}

/// 出席状态：补签通过后仍保留原始未签到，故与 response 分开维护
enum AttendanceStatus {
  absent('未签到'),
  signed('已签到'),
  makeupPending('补签待审'),
  makeupApproved('已补签'),
  makeupRejected('补签退回'),
  leave('已请假');

  const AttendanceStatus(this.label);

  final String label;
}

enum MakeupState { pending, approved, rejected }

/// 补签申请
class MakeupRequest {
  final String reason;
  final DateTime requestedAt;
  final MakeupState state;
  final String? decidedBy;
  final String? decisionReason;
  final DateTime? decidedAt;

  const MakeupRequest({
    required this.reason,
    required this.requestedAt,
    this.state = MakeupState.pending,
    this.decidedBy,
    this.decisionReason,
    this.decidedAt,
  });

  MakeupRequest copyWith({
    MakeupState? state,
    String? decidedBy,
    String? decisionReason,
    DateTime? decidedAt,
  }) {
    return MakeupRequest(
      reason: reason,
      requestedAt: requestedAt,
      state: state ?? this.state,
      decidedBy: decidedBy ?? this.decidedBy,
      decisionReason: decisionReason ?? this.decisionReason,
      decidedAt: decidedAt ?? this.decidedAt,
    );
  }

  Map<String, dynamic> toJson() => {
    'reason': reason,
    'requestedAt': requestedAt.toIso8601String(),
    'state': state.name,
    'decidedBy': decidedBy,
    'decisionReason': decisionReason,
    'decidedAt': decidedAt?.toIso8601String(),
  };

  factory MakeupRequest.fromJson(Map<String, dynamic> json) {
    return MakeupRequest(
      reason: json['reason'] as String? ?? '',
      requestedAt:
          DateTime.tryParse(json['requestedAt'] as String? ?? '') ??
          DateTime.now(),
      state: MakeupState.values.firstWhere(
        (s) => s.name == json['state'],
        orElse: () => MakeupState.pending,
      ),
      decidedBy: json['decidedBy'] as String?,
      decisionReason: json['decisionReason'] as String?,
      decidedAt: DateTime.tryParse(json['decidedAt'] as String? ?? ''),
    );
  }
}

/// 受邀记录
class MeetingInvitee {
  final String userId;
  final String name;
  final String department;
  final MeetingResponse response;
  final String? leaveReason;
  final int inviteVersion;
  final DateTime? signedAt;
  final MakeupRequest? makeup;

  const MeetingInvitee({
    required this.userId,
    required this.name,
    required this.department,
    this.response = MeetingResponse.invited,
    this.leaveReason,
    this.inviteVersion = 1,
    this.signedAt,
    this.makeup,
  });

  AttendanceStatus get attendance {
    if (response == MeetingResponse.leave) {
      return AttendanceStatus.leave;
    }
    if (signedAt != null) {
      return AttendanceStatus.signed;
    }
    switch (makeup?.state) {
      case MakeupState.pending:
        return AttendanceStatus.makeupPending;
      case MakeupState.approved:
        return AttendanceStatus.makeupApproved;
      case MakeupState.rejected:
        return AttendanceStatus.makeupRejected;
      case null:
        return AttendanceStatus.absent;
    }
  }

  MeetingInvitee copyWith({
    MeetingResponse? response,
    String? leaveReason,
    int? inviteVersion,
    DateTime? signedAt,
    MakeupRequest? makeup,
  }) {
    return MeetingInvitee(
      userId: userId,
      name: name,
      department: department,
      response: response ?? this.response,
      leaveReason: leaveReason ?? this.leaveReason,
      inviteVersion: inviteVersion ?? this.inviteVersion,
      signedAt: signedAt ?? this.signedAt,
      makeup: makeup ?? this.makeup,
    );
  }

  Map<String, dynamic> toJson() => {
    'userId': userId,
    'name': name,
    'department': department,
    'response': response.name,
    'leaveReason': leaveReason,
    'inviteVersion': inviteVersion,
    'signedAt': signedAt?.toIso8601String(),
    'makeup': makeup?.toJson(),
  };

  factory MeetingInvitee.fromJson(Map<String, dynamic> json) {
    final makeup = json['makeup'];
    return MeetingInvitee(
      userId: json['userId'] as String? ?? '',
      name: json['name'] as String? ?? '',
      department: json['department'] as String? ?? '',
      response: MeetingResponse.values.firstWhere(
        (r) => r.name == json['response'],
        orElse: () => MeetingResponse.invited,
      ),
      leaveReason: json['leaveReason'] as String?,
      inviteVersion: (json['inviteVersion'] as num?)?.toInt() ?? 1,
      signedAt: DateTime.tryParse(json['signedAt'] as String? ?? ''),
      makeup: makeup is Map<String, dynamic>
          ? MakeupRequest.fromJson(makeup)
          : null,
    );
  }
}

/// 变更记录：邀请、签到、请假、改期、补签与归档都会留痕
class MeetingLog {
  final String label;
  final String detail;
  final String actorId;
  final String actorName;
  final DateTime time;

  const MeetingLog({
    required this.label,
    this.detail = '',
    this.actorId = '',
    required this.actorName,
    required this.time,
  });

  Map<String, dynamic> toJson() => {
    'label': label,
    'detail': detail,
    'actorId': actorId,
    'actorName': actorName,
    'time': time.toIso8601String(),
  };

  factory MeetingLog.fromJson(Map<String, dynamic> json) {
    return MeetingLog(
      label: json['label'] as String? ?? '',
      detail: json['detail'] as String? ?? '',
      actorId: json['actorId'] as String? ?? '',
      actorName: json['actorName'] as String? ?? '',
      time: DateTime.tryParse(json['time'] as String? ?? '') ?? DateTime.now(),
    );
  }
}

/// 会后产出，一场会议最多一条，归档后不可覆盖
class MeetingOutput {
  final String content;
  final String minutes;
  final String actions;
  final String submittedBy;
  final DateTime submittedAt;

  const MeetingOutput({
    required this.content,
    required this.minutes,
    required this.actions,
    required this.submittedBy,
    required this.submittedAt,
  });

  Map<String, dynamic> toJson() => {
    'content': content,
    'minutes': minutes,
    'actions': actions,
    'submittedBy': submittedBy,
    'submittedAt': submittedAt.toIso8601String(),
  };

  factory MeetingOutput.fromJson(Map<String, dynamic> json) {
    return MeetingOutput(
      content: json['content'] as String? ?? '',
      minutes: json['minutes'] as String? ?? '',
      actions: json['actions'] as String? ?? '',
      submittedBy: json['submittedBy'] as String? ?? '',
      submittedAt:
          DateTime.tryParse(json['submittedAt'] as String? ?? '') ??
          DateTime.now(),
    );
  }
}

class MeetingModel {
  final String id;
  final String title;
  final MeetingType type;
  final DateTime startAt;
  final DateTime endAt;
  final String venue;
  final String agenda;
  final String department;
  final String organizerId;
  final String organizerName;
  final String? requestId;
  final int revision;
  final bool canceled;
  final String? cancelReason;
  final List<MeetingInvitee> invitees;
  final MeetingOutput? output;
  final List<MeetingLog> logs;

  const MeetingModel({
    required this.id,
    required this.title,
    required this.type,
    required this.startAt,
    required this.endAt,
    required this.venue,
    required this.agenda,
    required this.department,
    required this.organizerId,
    required this.organizerName,
    this.requestId,
    this.revision = 1,
    this.canceled = false,
    this.cancelReason,
    this.invitees = const [],
    this.output,
    this.logs = const [],
  });

  MeetingStage stageAt(DateTime now) {
    if (canceled) return MeetingStage.canceled;
    if (now.isBefore(startAt)) return MeetingStage.upcoming;
    if (now.isBefore(endAt)) return MeetingStage.checkin;
    return MeetingStage.ended;
  }

  MeetingInvitee? inviteeOf(String? userId) {
    if (userId == null) return null;
    for (final invitee in invitees) {
      if (invitee.userId == userId) return invitee;
    }
    return null;
  }

  bool hasInvitee(String userId) => inviteeOf(userId) != null;

  /// 应到人次：请假不计入，未回应仍计入
  int get expectedCount =>
      invitees.where((i) => i.response != MeetingResponse.leave).length;

  int get signedCount =>
      invitees.where((i) => i.signedAt != null).length;

  int get makeupApprovedCount => invitees
      .where((i) => i.signedAt == null && i.makeup?.state == MakeupState.approved)
      .length;

  int get attendanceCount => signedCount + makeupApprovedCount;

  String get attendanceRateLabel {
    if (expectedCount == 0) return '—';
    return '${(attendanceCount / expectedCount * 100).round()}%';
  }

  List<MeetingInvitee> get pendingMakeups => invitees
      .where((i) => i.makeup?.state == MakeupState.pending)
      .toList();

  bool get needsReconfirm => revision > 1;

  MeetingModel copyWith({
    String? title,
    MeetingType? type,
    DateTime? startAt,
    DateTime? endAt,
    String? venue,
    String? agenda,
    int? revision,
    bool? canceled,
    String? cancelReason,
    List<MeetingInvitee>? invitees,
    MeetingOutput? output,
    List<MeetingLog>? logs,
  }) {
    return MeetingModel(
      id: id,
      title: title ?? this.title,
      type: type ?? this.type,
      startAt: startAt ?? this.startAt,
      endAt: endAt ?? this.endAt,
      venue: venue ?? this.venue,
      agenda: agenda ?? this.agenda,
      department: department,
      organizerId: organizerId,
      organizerName: organizerName,
      requestId: requestId,
      revision: revision ?? this.revision,
      canceled: canceled ?? this.canceled,
      cancelReason: cancelReason ?? this.cancelReason,
      invitees: invitees ?? this.invitees,
      output: output ?? this.output,
      logs: logs ?? this.logs,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'type': type.name,
    'startAt': startAt.toIso8601String(),
    'endAt': endAt.toIso8601String(),
    'venue': venue,
    'agenda': agenda,
    'department': department,
    'organizerId': organizerId,
    'organizerName': organizerName,
    'requestId': requestId,
    'revision': revision,
    'canceled': canceled,
    'cancelReason': cancelReason,
    'invitees': invitees.map((i) => i.toJson()).toList(),
    'output': output?.toJson(),
    'logs': logs.map((l) => l.toJson()).toList(),
  };

  factory MeetingModel.fromJson(Map<String, dynamic> json) {
    final rawInvitees = json['invitees'];
    final rawOutput = json['output'];
    final rawLogs = json['logs'];
    return MeetingModel(
      id: json['id'] as String? ?? '',
      title: json['title'] as String? ?? '',
      type: MeetingType.fromName(json['type'] as String?),
      startAt:
          DateTime.tryParse(json['startAt'] as String? ?? '') ?? DateTime.now(),
      endAt: DateTime.tryParse(json['endAt'] as String? ?? '') ?? DateTime.now(),
      venue: json['venue'] as String? ?? '',
      agenda: json['agenda'] as String? ?? '',
      department: json['department'] as String? ?? '',
      organizerId: json['organizerId'] as String? ?? '',
      organizerName: json['organizerName'] as String? ?? '',
      requestId: json['requestId'] as String?,
      revision: (json['revision'] as num?)?.toInt() ?? 1,
      canceled: json['canceled'] == true,
      cancelReason: json['cancelReason'] as String?,
      invitees: rawInvitees is List
          ? rawInvitees
                .whereType<Map<String, dynamic>>()
                .map(MeetingInvitee.fromJson)
                .toList()
          : const [],
      output: rawOutput is Map<String, dynamic>
          ? MeetingOutput.fromJson(rawOutput)
          : null,
      logs: rawLogs is List
          ? rawLogs
                .whereType<Map<String, dynamic>>()
                .map(MeetingLog.fromJson)
                .toList()
          : const [],
    );
  }
}

/// 可被邀请的成员
class MeetingMember {
  final String id;
  final String name;
  final String department;

  const MeetingMember({
    required this.id,
    required this.name,
    required this.department,
  });

  String get label => department.isEmpty ? name : '$name · $department';

  factory MeetingMember.fromJson(Map<String, dynamic> json) {
    return MeetingMember(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      department: json['department'] as String? ?? '',
    );
  }
}

/// 阶段与出席状态的配色，跟随主题明暗
extension MeetingStageColor on MeetingStage {
  Color color(ColorScheme colors) {
    switch (this) {
      case MeetingStage.upcoming:
        return colors.primary;
      case MeetingStage.checkin:
        return const Color(0xFF0E9F6E);
      case MeetingStage.ended:
        return colors.outline;
      case MeetingStage.canceled:
        return colors.error;
    }
  }
}

extension AttendanceStatusColor on AttendanceStatus {
  Color color(ColorScheme colors) {
    switch (this) {
      case AttendanceStatus.signed:
      case AttendanceStatus.makeupApproved:
        return const Color(0xFF0E9F6E);
      case AttendanceStatus.makeupPending:
      case AttendanceStatus.makeupRejected:
        return const Color(0xFFD97706);
      case AttendanceStatus.absent:
      case AttendanceStatus.leave:
        return colors.outline;
    }
  }
}
