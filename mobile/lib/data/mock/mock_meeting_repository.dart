import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/models/meeting_model.dart';
import 'package:icephone_mobile/data/models/meeting_stats_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/meeting_repository.dart';

/// 离线会议仓储
/// 会议服务端尚未落地，先用内存数据演示完整流程，接口形状与 IMeetingRepository 一致
class MockMeetingRepository implements IMeetingRepository {
  MockMeetingRepository() {
    _seed();
  }

  final List<MeetingModel> _meetings = [];
  final Set<String> _injectedActors = {};
  int _seq = 100;

  List<MeetingMember> get _members {
    return MockData.users
        .map(
          (u) => MeetingMember(
            id: u.id,
            name: u.name,
            department: u.department,
          ),
        )
        .toList();
  }

  String _displayDepartment(UserModel user) => user.role.isTeacher
      ? DepartmentConstants.teacherDept
      : (user.organization ?? DepartmentConstants.unknown);

  void _seed() {
    final now = DateTime.now();
    DateTime at(int dayOffset, int hour, [int minute = 0]) {
      final base = DateTime(now.year, now.month, now.day).add(
        Duration(days: dayOffset),
      );
      return DateTime(base.year, base.month, base.day, hour, minute);
    }

    MeetingInvitee invitee(
      String id, {
      MeetingResponse response = MeetingResponse.invited,
      bool signed = false,
      String? leaveReason,
      MakeupRequest? makeup,
      int version = 1,
    }) {
      final user = MockData.users.firstWhere((u) => u.id == id);
      return MeetingInvitee(
        userId: user.id,
        name: user.name,
        department: _displayDepartment(user),
        response: response,
        leaveReason: leaveReason,
        inviteVersion: version,
        signedAt: signed ? now.subtract(const Duration(minutes: 5)) : null,
        makeup: makeup,
      );
    }

    _meetings.addAll([
      MeetingModel(
        id: 'm_1',
        title: '研发部第 12 次组会',
        type: MeetingType.group,
        startAt: at(1, 16),
        endAt: at(1, 17),
        venue: '实验楼 B402',
        agenda: '各成员同步联调进度，确认本周阻塞和会后行动项。',
        department: DepartmentConstants.weRun,
        organizerId: 'u_teacher_1',
        organizerName: '周明辉',
        invitees: [
          invitee('u_student_2', response: MeetingResponse.accepted),
          invitee('u_student_3'),
        ],
        logs: [
          MeetingLog(
            label: '发出会议邀请',
            detail: '2 位受邀成员',
            actorName: '周明辉',
            time: now.subtract(const Duration(days: 1, hours: 2)),
          ),
        ],
      ),
      MeetingModel(
        id: 'm_2',
        title: '移动端接口对齐会',
        type: MeetingType.internal,
        startAt: now.subtract(const Duration(minutes: 20)),
        endAt: now.add(const Duration(minutes: 40)),
        venue: '实验楼 B402',
        agenda: '对齐 App 列表、详情与接口字段的命名和空值处理。',
        department: DepartmentConstants.weRun,
        organizerId: 'u_teacher_1',
        organizerName: '周明辉',
        invitees: [
          invitee('u_student_2', response: MeetingResponse.accepted, signed: true),
          invitee('u_student_3', response: MeetingResponse.accepted),
        ],
        logs: [
          MeetingLog(
            label: '发出会议邀请',
            detail: '2 位受邀成员',
            actorName: '周明辉',
            time: now.subtract(const Duration(days: 2, hours: 5)),
          ),
          MeetingLog(
            label: '会议签到',
            detail: '苏晓月',
            actorName: '苏晓月',
            time: now.subtract(const Duration(minutes: 5)),
          ),
        ],
      ),
      MeetingModel(
        id: 'm_3',
        title: '实验台校准交流',
        type: MeetingType.exchange,
        startAt: at(-1, 15),
        endAt: at(-1, 16),
        venue: '实验楼 A207',
        agenda: '对比新版校准流程，明确下一次验证方案。',
        department: DepartmentConstants.weRun,
        organizerId: 'u_teacher_1',
        organizerName: '周明辉',
        invitees: [
          invitee('u_student_2', response: MeetingResponse.accepted, signed: true),
          invitee(
            'u_student_3',
            response: MeetingResponse.leave,
            leaveReason: '课程冲突，已提前登记。',
          ),
        ],
        logs: [
          MeetingLog(
            label: '发出会议邀请',
            detail: '2 位受邀成员',
            actorName: '周明辉',
            time: now.subtract(const Duration(days: 3)),
          ),
          MeetingLog(
            label: '登记请假',
            detail: '课程冲突，已提前登记。',
            actorName: '陈皓宇',
            time: now.subtract(const Duration(days: 2, hours: 3)),
          ),
        ],
      ),
      MeetingModel(
        id: 'm_4',
        title: '研发部第 11 次组会',
        type: MeetingType.group,
        startAt: at(-2, 15),
        endAt: at(-2, 16),
        venue: '实验楼 B402',
        agenda: '实验环境搭建与联调准备。',
        department: DepartmentConstants.weRun,
        organizerId: 'u_teacher_1',
        organizerName: '周明辉',
        invitees: [
          invitee('u_student_2', response: MeetingResponse.accepted, signed: true),
          invitee('u_student_3', response: MeetingResponse.accepted, signed: true),
        ],
        output: MeetingOutput(
          content: '环境搭建完成，已核对依赖与账号访问。',
          minutes: '下周集中联调，先把设备台账补齐。',
          actions: '齐备设备台账。',
          submittedBy: '周明辉',
          submittedAt: at(-2, 17),
        ),
        logs: [
          MeetingLog(
            label: '发出会议邀请',
            detail: '2 位受邀成员',
            actorName: '周明辉',
            time: at(-4, 10),
          ),
          MeetingLog(
            label: '会议签到',
            detail: '苏晓月、陈皓宇',
            actorName: '周明辉',
            time: at(-2, 15, 10),
          ),
          MeetingLog(
            label: '提交并归档周报',
            detail: '环境搭建完成，已核对依赖与账号访问。',
            actorName: '周明辉',
            time: at(-2, 17),
          ),
        ],
      ),
      MeetingModel(
        id: 'm_5',
        title: '临时器材借用说明会',
        type: MeetingType.internal,
        startAt: at(3, 10),
        endAt: at(3, 11),
        venue: '实验楼 A106',
        agenda: '说明器材借用流程调整。',
        department: DepartmentConstants.weRun,
        organizerId: 'u_teacher_1',
        organizerName: '周明辉',
        canceled: true,
        cancelReason: '与课程安排冲突，改为线上通知。',
        invitees: [invitee('u_student_2')],
        logs: [
          MeetingLog(
            label: '发出会议邀请',
            detail: '1 位受邀成员',
            actorName: '周明辉',
            time: now.subtract(const Duration(hours: 6)),
          ),
          MeetingLog(
            label: '取消会议',
            detail: '与课程安排冲突，改为线上通知。',
            actorName: '周明辉',
            time: now.subtract(const Duration(hours: 3)),
          ),
        ],
      ),
    ]);
  }

  /// 保证当前登录者在种子数据里有一席之地，否则任何账号都看不到会议
  void _ensureActor(MeetingActor actor) {
    if (_injectedActors.contains(actor.id)) return;
    _injectedActors.add(actor.id);
    // 管理员／教师以管理者身份看全部会议，不注入成本人受邀的演示数据
    if (actor.isTeacher) return;
    const upcomingId = 'm_1';
    const ongoingId = 'm_2';
    const endedId = 'm_3';
    for (final meeting in List<MeetingModel>.from(_meetings)) {
      if (meeting.hasInvitee(actor.id) || meeting.canceled) continue;
      MeetingResponse response;
      switch (meeting.id) {
        case upcomingId:
          response = MeetingResponse.invited;
        case ongoingId:
        case endedId:
          response = MeetingResponse.accepted;
        default:
          continue;
      }
      _replace(
        meeting.copyWith(
          invitees: [
            ...meeting.invitees,
            MeetingInvitee(
              userId: actor.id,
              name: actor.name,
              department: meeting.department,
              response: response,
            ),
          ],
        ),
      );
    }
  }

  void _replace(MeetingModel updated) {
    final index = _meetings.indexWhere((m) => m.id == updated.id);
    if (index >= 0) _meetings[index] = updated;
  }

  /// 记录变更并写回列表，返回最新版本
  MeetingModel _remember(
    MeetingModel meeting,
    String label, {
    required String actorName,
    String actorId = '',
    String detail = '',
  }) {
    final logged = _withLog(
      meeting,
      label,
      actorName: actorName,
      actorId: actorId,
      detail: detail,
    );
    _replace(logged);
    return logged;
  }

  /// 追加一条变更记录，返回带记录的新版本
  MeetingModel _withLog(
    MeetingModel meeting,
    String label, {
    required String actorName,
    String actorId = '',
    String detail = '',
  }) {
    return meeting.copyWith(
      logs: [
        ...meeting.logs,
        MeetingLog(
          label: label,
          detail: detail,
          actorId: actorId,
          actorName: actorName,
          time: DateTime.now(),
        ),
      ],
    );
  }

  MeetingModel _find(String id) {
    final index = _meetings.indexWhere((m) => m.id == id);
    if (index < 0) throw Exception('会议不存在或已不可访问');
    return _meetings[index];
  }

  void _checkManager(MeetingActor actor, [MeetingModel? meeting]) {
    if (!actor.canManage) {
      throw Exception('只有部门负责人或管理员/教师可以管理会议');
    }
    if (meeting != null &&
        !actor.isTeacher &&
        actor.department.isNotEmpty &&
        meeting.department != actor.department) {
      throw Exception('只能管理本部门的会议');
    }
  }

  @override
  Future<List<MeetingModel>> fetchMeetings(MeetingActor actor) async {
    _ensureActor(actor);
    final now = DateTime.now();
    final visible = _meetings
        .where(
          (m) =>
              actor.canManage ||
              m.organizerId == actor.id ||
              m.hasInvitee(actor.id),
        )
        .toList();
    visible.sort((a, b) {
      final stageA = a.stageAt(now);
      final stageB = b.stageAt(now);
      int rank(MeetingStage stage) {
        switch (stage) {
          case MeetingStage.checkin:
            return 0;
          case MeetingStage.upcoming:
            return 1;
          case MeetingStage.ended:
            return 2;
          case MeetingStage.canceled:
            return 3;
        }
      }

      final byRank = rank(stageA).compareTo(rank(stageB));
      if (byRank != 0) return byRank;
      if (stageA == MeetingStage.ended) {
        return b.endAt.compareTo(a.endAt);
      }
      return a.startAt.compareTo(b.startAt);
    });
    return List.unmodifiable(visible);
  }

  @override
  Future<List<MeetingMember>> fetchAssignableMembers(MeetingActor actor) async {
    if (!actor.canManage) return const [];
    // 可选成员：本部门学生（教师可跨部门），不含自己，也不含管理员／教师
    return _members
        .where(
          (m) =>
              m.id != actor.id &&
              m.department != DepartmentConstants.teacherDept &&
              (actor.isTeacher || m.department == actor.department),
        )
        .toList();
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
    _checkManager(actor);
    final now = DateTime.now();
    final dept = (department ?? '').trim();
    // 同一次填表的重复提交返回已创建的那场会议
    if (requestId != null && requestId.isNotEmpty) {
      for (final existing in _meetings) {
        if (existing.organizerId == actor.id && existing.requestId == requestId) {
          return existing;
        }
      }
    }
    if (actor.isTeacher && dept.isEmpty) throw Exception('请选择会议归属部门');
    if (title.trim().isEmpty) throw Exception('请填写会议名称');
    if (venue.trim().isEmpty) throw Exception('请填写地点或线上链接');
    if (agenda.trim().isEmpty) throw Exception('请填写议题');
    if (!endAt.isAfter(startAt)) throw Exception('结束时间必须晚于开始时间');
    if (!startAt.isAfter(now)) throw Exception('会议开始时间必须晚于当前时间');
    if (inviteeIds.isEmpty) throw Exception('请至少选择一位受邀成员');

    final unique = inviteeIds.toSet();
    final invitees = <MeetingInvitee>[];
    for (final id in unique) {
      if (id == actor.id) throw Exception('不需要邀请自己');
      final member = _members.firstWhere(
        (m) => m.id == id,
        orElse: () => throw Exception('受邀成员已失效'),
      );
      if (member.department == DepartmentConstants.teacherDept) {
        throw Exception('不需要邀请管理员／教师');
      }
      if (!actor.isTeacher && member.department != actor.department) {
        throw Exception('只能邀请本部门成员');
      }
      invitees.add(
        MeetingInvitee(
          userId: member.id,
          name: member.name,
          department: member.department,
        ),
      );
    }

    final meeting = MeetingModel(
      id: 'm_${++_seq}',
      title: title.trim(),
      type: type,
      startAt: startAt,
      endAt: endAt,
      venue: venue.trim(),
      agenda: agenda.trim(),
      department: dept.isEmpty ? actor.department : dept,
      organizerId: actor.id,
      organizerName: actor.name,
      requestId: requestId,
      invitees: invitees,
    );
    final created = _withLog(
      meeting,
      '发出会议邀请',
      actorName: actor.name, actorId: actor.id,
      detail: '${invitees.length} 位受邀成员',
    );
    _meetings.add(created);
    return created;
  }

  @override
  Future<MeetingModel> respond(
    MeetingActor actor,
    String meetingId,
    MeetingResponse response, {
    String? reason,
  }) async {
    final meeting = _find(meetingId);
    final me = meeting.inviteeOf(actor.id);
    if (me == null) throw Exception('你不是该会议的受邀成员');
    if (meeting.stageAt(DateTime.now()) != MeetingStage.upcoming) {
      throw Exception('会议已开始，不能再回应邀请');
    }
    if (response == MeetingResponse.leave && (reason ?? '').trim().isEmpty) {
      throw Exception('请填写请假原因');
    }
    if (me.response == MeetingResponse.leave) {
      throw Exception('已请假，无需重复操作');
    }
    final updated = meeting.copyWith(
      invitees: meeting.invitees
          .map(
            (i) => i.userId == actor.id
                ? i.copyWith(
                    response: response,
                    leaveReason: response == MeetingResponse.leave
                        ? reason?.trim()
                        : null,
                    inviteVersion: meeting.revision,
                  )
                : i,
          )
          .toList(),
    );
    return _remember(
      updated,
      response == MeetingResponse.leave ? '登记请假' : '接受会议邀请',
      actorName: actor.name, actorId: actor.id,
      detail: response == MeetingResponse.leave ? (reason?.trim() ?? '') : '',
    );
  }

  @override
  Future<MeetingModel> reschedule(
    MeetingActor actor,
    String meetingId, {
    required DateTime startAt,
    required DateTime endAt,
    required String reason,
  }) async {
    final meeting = _find(meetingId);
    _checkManager(actor, meeting);
    final now = DateTime.now();
    if (meeting.canceled) throw Exception('会议已取消，不能改期');
    if (meeting.stageAt(now) != MeetingStage.upcoming) {
      throw Exception('会议已开始，不能改期');
    }
    if (reason.trim().isEmpty) throw Exception('请填写改期原因');
    if (!endAt.isAfter(startAt)) throw Exception('结束时间必须晚于开始时间');
    if (!startAt.isAfter(now)) throw Exception('新的开始时间必须晚于当前时间');
    if (startAt == meeting.startAt && endAt == meeting.endAt) {
      throw Exception('新时间与当前安排相同');
    }
    final revision = meeting.revision + 1;
    final updated = meeting.copyWith(
      startAt: startAt,
      endAt: endAt,
      revision: revision,
      invitees: meeting.invitees.map((i) {
        if (i.response == MeetingResponse.leave) {
          return i.copyWith(inviteVersion: revision);
        }
        return i.copyWith(
          response: MeetingResponse.invited,
          inviteVersion: revision,
        );
      }).toList(),
    );
    return _remember(
      updated,
      '会议改期',
      actorName: actor.name, actorId: actor.id,
      detail:
          '新时间 ${_stamp(startAt)} — ${_stamp(endAt)}；原因：${reason.trim()}',
    );
  }

  @override
  Future<MeetingModel> cancel(
    MeetingActor actor,
    String meetingId, {
    required String reason,
  }) async {
    final meeting = _find(meetingId);
    _checkManager(actor, meeting);
    if (meeting.canceled) throw Exception('会议已取消');
    if (meeting.stageAt(DateTime.now()) != MeetingStage.upcoming) {
      throw Exception('会议已开始，不能取消');
    }
    if (reason.trim().isEmpty) throw Exception('请填写取消原因');
    final updated = meeting.copyWith(
      canceled: true,
      cancelReason: reason.trim(),
    );
    return _remember(
      updated,
      '取消会议',
      actorName: actor.name, actorId: actor.id,
      detail: reason.trim(),
    );
  }

  @override
  Future<MeetingModel> checkIn(MeetingActor actor, String meetingId) async {
    final meeting = _find(meetingId);
    final me = meeting.inviteeOf(actor.id);
    if (me == null) throw Exception('你不是该会议的受邀成员');
    if (meeting.stageAt(DateTime.now()) != MeetingStage.checkin) {
      throw Exception('当前不在签到时间内');
    }
    if (me.response != MeetingResponse.accepted) {
      throw Exception('请先接受邀请再签到');
    }
    if (me.signedAt != null) throw Exception('已完成签到');
    final updated = meeting.copyWith(
      invitees: meeting.invitees
          .map(
            (i) => i.userId == actor.id
                ? MeetingInvitee(
                    userId: i.userId,
                    name: i.name,
                    department: i.department,
                    response: i.response,
                    leaveReason: i.leaveReason,
                    inviteVersion: i.inviteVersion,
                    signedAt: DateTime.now(),
                    makeup: i.makeup,
                  )
                : i,
          )
          .toList(),
    );
    return _remember(updated, '会议签到', actorName: actor.name, actorId: actor.id);
  }

  @override
  Future<MeetingModel> requestMakeup(
    MeetingActor actor,
    String meetingId, {
    required String reason,
  }) async {
    final meeting = _find(meetingId);
    final me = meeting.inviteeOf(actor.id);
    if (me == null) throw Exception('你不是该会议的受邀成员');
    final now = DateTime.now();
    if (meeting.canceled) throw Exception('会议已取消');
    if (meeting.stageAt(now) != MeetingStage.ended) {
      throw Exception('会议结束后才能申请补签');
    }
    if (me.response == MeetingResponse.leave) throw Exception('已请假，不能申请补签');
    if (me.signedAt != null) throw Exception('已签到，无需补签');
    if (me.makeup?.state == MakeupState.pending) throw Exception('补签申请正在审核');
    if (reason.trim().isEmpty) throw Exception('请填写补签原因');
    final updated = meeting.copyWith(
      invitees: meeting.invitees
          .map(
            (i) => i.userId == actor.id
                ? i.copyWith(
                    makeup: MakeupRequest(
                      reason: reason.trim(),
                      requestedAt: now,
                    ),
                  )
                : i,
          )
          .toList(),
    );
    return _remember(
      updated,
      '提交补签',
      actorName: actor.name, actorId: actor.id,
      detail: reason.trim(),
    );
  }

  @override
  Future<MeetingModel> decideMakeup(
    MeetingActor actor,
    String meetingId,
    String inviteeId, {
    required bool approve,
    String? reason,
  }) async {
    final meeting = _find(meetingId);
    _checkManager(actor, meeting);
    final target = meeting.inviteeOf(inviteeId);
    if (target == null) throw Exception('该成员不在受邀名单中');
    final makeup = target.makeup;
    if (makeup == null || makeup.state != MakeupState.pending) {
      throw Exception('没有待审批的补签申请');
    }
    if (!approve && (reason ?? '').trim().isEmpty) {
      throw Exception('请填写退回原因');
    }
    final updated = meeting.copyWith(
      invitees: meeting.invitees
          .map(
            (i) => i.userId == inviteeId
                ? i.copyWith(
                    makeup: makeup.copyWith(
                      state: approve ? MakeupState.approved : MakeupState.rejected,
                      decidedBy: actor.name,
                      decisionReason: reason?.trim(),
                      decidedAt: DateTime.now(),
                    ),
                  )
                : i,
          )
          .toList(),
    );
    return _remember(
      updated,
      approve ? '补签通过' : '补签退回',
      actorName: actor.name, actorId: actor.id,
      detail: [
        target.name,
        if ((reason ?? '').trim().isNotEmpty) reason!.trim(),
      ].join('：'),
    );
  }

  @override
  Future<MeetingModel> submitOutput(
    MeetingActor actor,
    String meetingId, {
    required String content,
    required String minutes,
    required String actions,
  }) async {
    final meeting = _find(meetingId);
    _checkManager(actor, meeting);
    if (meeting.canceled) throw Exception('会议已取消，无需提交产出');
    if (meeting.stageAt(DateTime.now()) != MeetingStage.ended) {
      throw Exception('会议结束后才能提交产出');
    }
    if (meeting.output != null) throw Exception('产出已归档，不能重复提交');
    if (meeting.type.requiresOutput && content.trim().isEmpty) {
      throw Exception('请填写${meeting.type.outputTitle}正文');
    }
    if (!meeting.type.requiresOutput &&
        content.trim().isEmpty &&
        minutes.trim().isEmpty &&
        actions.trim().isEmpty) {
      throw Exception('至少填写正文、纪要或会后行动中的一项');
    }
    final updated = meeting.copyWith(
      output: MeetingOutput(
        content: content.trim(),
        minutes: minutes.trim(),
        actions: actions.trim(),
        submittedBy: actor.name,
        submittedAt: DateTime.now(),
      ),
    );
    return _remember(
      updated,
      '提交并归档${meeting.type.outputTitle}',
      actorName: actor.name, actorId: actor.id,
      detail: content.trim(),
    );
  }

  String _stamp(DateTime time) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}:${two(time.minute)}';
  }

  @override
  Future<MeetingStats> fetchStats(
    MeetingActor actor, {
    String? department,
    DateTime? from,
    DateTime? to,
  }) async {
    if (!actor.canManage) throw Exception('只有部门负责人或管理员/教师可以查看部门统计');
    var scope = (department ?? '').trim();
    if (scope.isEmpty) scope = actor.department;
    if (!actor.isTeacher) scope = actor.department;
    final scoped = _meetings
        .where((m) => scope.isEmpty || scope == 'ALL' || m.department == scope)
        .toList();
    bool inRange(DateTime value) {
      final day = DateTime(value.year, value.month, value.day);
      final okFrom =
          from == null || !day.isBefore(DateTime(from.year, from.month, from.day));
      final okTo = to == null || !day.isAfter(DateTime(to.year, to.month, to.day));
      return okFrom && okTo;
    }

    final now = DateTime.now();
    final sessions = scoped.where((m) => !m.canceled && inRange(m.startAt));
    final finished = sessions
        .where((m) => m.stageAt(now) == MeetingStage.ended)
        .toList();
    var expected = 0;
    var normal = 0;
    var makeup = 0;
    var outputRequired = 0;
    var outputArchived = 0;
    for (final meeting in finished) {
      expected += meeting.expectedCount;
      normal += meeting.signedCount;
      makeup += meeting.makeupApprovedCount;
      if (meeting.type.requiresOutput) {
        outputRequired += 1;
        if (meeting.output != null) outputArchived += 1;
      }
    }
    return MeetingStats(
      department: scope,
      from: from,
      to: to,
      sessions: sessions.length,
      finishedSessions: finished.length,
      expectedAttendances: expected,
      normalCheckins: normal,
      makeupCheckins: makeup,
      attendanceRate: expected == 0 ? null : (normal + makeup) / expected,
      outputRequired: outputRequired,
      outputArchived: outputArchived,
      items: [
        for (final meeting in sessions.toList()
          ..sort((a, b) => b.startAt.compareTo(a.startAt)))
          MeetingStatsItem(
            id: meeting.id,
            title: meeting.title,
            type: meeting.type.name,
            department: meeting.department,
            startAt: meeting.startAt,
            canceled: meeting.canceled,
            finished: meeting.stageAt(now) == MeetingStage.ended,
            expected: meeting.expectedCount,
            checkedIn: meeting.signedCount,
            makeup: meeting.makeupApprovedCount,
            outputArchived: meeting.output != null,
          ),
      ],
    );
  }
}
