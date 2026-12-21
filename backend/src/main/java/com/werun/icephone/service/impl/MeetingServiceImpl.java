package com.werun.icephone.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.common.member.MemberDepartment;
import com.werun.icephone.dto.meeting.ApplyMakeupRequest;
import com.werun.icephone.dto.meeting.CancelMeetingRequest;
import com.werun.icephone.dto.meeting.CreateMeetingRequest;
import com.werun.icephone.dto.meeting.MakeupDecisionRequest;
import com.werun.icephone.dto.meeting.MeetingDTO;
import com.werun.icephone.dto.meeting.MeetingMemberDTO;
import com.werun.icephone.dto.meeting.MeetingStatsDTO;
import com.werun.icephone.dto.meeting.RescheduleMeetingRequest;
import com.werun.icephone.dto.meeting.RespondMeetingRequest;
import com.werun.icephone.dto.meeting.SubmitMeetingOutputRequest;
import com.werun.icephone.entity.MeetingEntity;
import com.werun.icephone.entity.MeetingInviteeEntity;
import com.werun.icephone.entity.MeetingLogEntity;
import com.werun.icephone.entity.UserEntity;
import com.werun.icephone.mapper.MeetingInviteeMapper;
import com.werun.icephone.mapper.MeetingLogMapper;
import com.werun.icephone.mapper.MeetingMapper;
import com.werun.icephone.mapper.UserMapper;
import com.werun.icephone.service.MeetingService;
import com.werun.icephone.service.NotificationService;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * 会议域：预约、受邀回应、签到、补签审批、改期取消与会后产出
 */
@Service
@RequiredArgsConstructor
public class MeetingServiceImpl implements MeetingService {

    private static final DateTimeFormatter RANGE_FORMAT =
            DateTimeFormatter.ofPattern("MM-dd HH:mm");

    private static final Set<String> TYPES = Set.of("group", "internal", "exchange");

    private static final String RESPONSE_INVITED = "invited";
    private static final String RESPONSE_ACCEPTED = "accepted";
    private static final String RESPONSE_LEAVE = "leave";

    private static final String MAKEUP_PENDING = "pending";
    private static final String MAKEUP_APPROVED = "approved";
    private static final String MAKEUP_REJECTED = "rejected";

    private final MeetingMapper meetingMapper;
    private final MeetingInviteeMapper inviteeMapper;
    private final MeetingLogMapper logMapper;
    private final UserMapper userMapper;
    private final NotificationService notificationService;

    @Override
    public List<MeetingDTO> listMeetings(String currentUserId) {
        UserEntity current = requireUser(currentUserId);
        List<MeetingEntity> meetings = meetingMapper.selectList(
                new LambdaQueryWrapper<MeetingEntity>().orderByDesc(MeetingEntity::getStartAt));
        if (meetings.isEmpty()) {
            return List.of();
        }
        List<String> meetingIds = meetings.stream().map(MeetingEntity::getId).toList();
        Map<String, List<MeetingInviteeEntity>> inviteeMap = inviteeMapper.selectList(
                        new LambdaQueryWrapper<MeetingInviteeEntity>()
                                .in(MeetingInviteeEntity::getMeetingId, meetingIds))
                .stream()
                .collect(Collectors.groupingBy(MeetingInviteeEntity::getMeetingId));
        Map<String, List<MeetingLogEntity>> logMap = logMapper.selectList(
                        new LambdaQueryWrapper<MeetingLogEntity>()
                                .in(MeetingLogEntity::getMeetingId, meetingIds))
                .stream()
                .collect(Collectors.groupingBy(MeetingLogEntity::getMeetingId));

        List<MeetingDTO> result = new ArrayList<>();
        for (MeetingEntity meeting : meetings) {
            List<MeetingInviteeEntity> invitees =
                    inviteeMap.getOrDefault(meeting.getId(), List.of());
            if (canView(meeting, invitees, current)) {
                result.add(toDTO(meeting, invitees, logMap.getOrDefault(meeting.getId(), List.of())));
            }
        }
        return result;
    }

    @Override
    public MeetingDTO getMeeting(String meetingId, String currentUserId) {
        UserEntity current = requireUser(currentUserId);
        MeetingEntity meeting = requireMeeting(meetingId);
        List<MeetingInviteeEntity> invitees = loadInvitees(meetingId);
        if (!canView(meeting, invitees, current)) {
            throw new BusinessException(403, "无权查看该会议");
        }
        return toDTO(meeting, invitees, loadLogs(meetingId));
    }

    @Override
    @Transactional
    public MeetingDTO createMeeting(String currentUserId, CreateMeetingRequest request) {
        UserEntity organizer = requireUser(currentUserId);
        requireManager(organizer);

        String requestId = StringUtils.hasText(request.getRequestId())
                ? request.getRequestId().trim() : null;
        // 幂等：同一次填表的重复提交返回已创建的那场会议
        if (requestId != null) {
            MeetingEntity existing = findByRequestId(organizer.getId(), requestId);
            if (existing != null) {
                return toDTO(existing, loadInvitees(existing.getId()), loadLogs(existing.getId()));
            }
        }

        String type = request.getType().trim();
        if (!TYPES.contains(type)) {
            throw new BusinessException(400, "会议类型仅支持组会、内部集会或交流预约");
        }
        if (!request.getEndAt().isAfter(request.getStartAt())) {
            throw new BusinessException(400, "结束时间必须晚于开始时间");
        }
        if (!request.getStartAt().isAfter(LocalDateTime.now())) {
            throw new BusinessException(400, "会议开始时间必须晚于当前时间");
        }

        String department = resolveDepartment(organizer, request.getDepartment());
        List<MeetingInviteeEntity> invitees = buildInvitees(organizer, department,
                request.getInviteeIds());

        MeetingEntity meeting = MeetingEntity.builder()
                .title(request.getTitle().trim())
                .type(type)
                .startAt(request.getStartAt())
                .endAt(request.getEndAt())
                .venue(request.getVenue().trim())
                .agenda(request.getAgenda().trim())
                .department(department)
                .organizerId(organizer.getId())
                .organizerName(organizer.getName())
                .requestId(requestId)
                .revision(1)
                .canceled(false)
                .build();
        try {
            meetingMapper.insert(meeting);
        } catch (DuplicateKeyException e) {
            // 并发重复提交：唯一索引兜底，返回先落库的那一场
            MeetingEntity existing = requestId == null ? null : findByRequestId(organizer.getId(), requestId);
            if (existing != null) {
                return toDTO(existing, loadInvitees(existing.getId()), loadLogs(existing.getId()));
            }
            throw e;
        }

        for (MeetingInviteeEntity invitee : invitees) {
            invitee.setMeetingId(meeting.getId());
            inviteeMapper.insert(invitee);
        }
        // 通知矩阵：保存成功后才派发，每名受邀成员一条会议邀请
        notificationService.publishMeetingInvited(meeting.getId(), 1,
                invitees.stream().map(MeetingInviteeEntity::getUserId).toList());
        appendLog(meeting.getId(), "发出会议邀请", invitees.size() + " 位受邀成员",
                organizer.getId(), organizer.getName());

        return toDTO(meeting, invitees, loadLogs(meeting.getId()));
    }

    @Override
    public List<MeetingMemberDTO> listAssignableMembers(String currentUserId) {
        UserEntity current = requireUser(currentUserId);
        requireManager(current);
        boolean teacher = isTeacher(current);
        String ownDepartment = displayDepartment(current);

        return userMapper.selectList(new LambdaQueryWrapper<UserEntity>()
                        .eq(UserEntity::getRole, "STUDENT")
                        .isNotNull(UserEntity::getOrganization))
                .stream()
                .filter(u -> !u.getId().equals(current.getId()))
                .filter(u -> teacher || ownDepartment.equals(u.getOrganization()))
                .sorted(Comparator.comparing(UserEntity::getId))
                .map(u -> MeetingMemberDTO.builder()
                        .id(u.getId())
                        .name(u.getName())
                        .department(u.getOrganization())
                        .build())
                .toList();
    }

    @Override
    @Transactional
    public MeetingDTO respond(String meetingId, String currentUserId, RespondMeetingRequest request) {
        UserEntity current = requireUser(currentUserId);
        MeetingEntity meeting = requireMeeting(meetingId);
        if (Boolean.TRUE.equals(meeting.getCanceled())) {
            throw new BusinessException(400, "会议已取消");
        }
        if (LocalDateTime.now().isAfter(meeting.getEndAt())) {
            throw new BusinessException(400, "会议已结束，无法再回应邀请");
        }
        MeetingInviteeEntity invitee = requireInvitee(meetingId, currentUserId);

        String action = request.getAction().trim().toLowerCase();
        if ("accept".equals(action)) {
            if (RESPONSE_ACCEPTED.equals(invitee.getResponse())) {
                // 重复接受不产生新记录
                return toDTO(meeting, loadInvitees(meetingId), loadLogs(meetingId));
            }
            invitee.setResponse(RESPONSE_ACCEPTED);
            inviteeMapper.updateById(invitee);
            appendLog(meetingId, "接受会议邀请", null, current.getId(), current.getName());
        } else if ("leave".equals(action)) {
            String reason = StringUtils.hasText(request.getReason()) ? request.getReason().trim() : "";
            if (reason.isEmpty()) {
                throw new BusinessException(400, "请填写请假原因");
            }
            invitee.setResponse(RESPONSE_LEAVE);
            invitee.setLeaveReason(reason);
            inviteeMapper.updateById(invitee);
            appendLog(meetingId, "登记请假", reason, current.getId(), current.getName());
        } else {
            throw new BusinessException(400, "回应方式仅支持接受或请假");
        }
        return toDTO(meeting, loadInvitees(meetingId), loadLogs(meetingId));
    }

    @Override
    @Transactional
    public MeetingDTO checkIn(String meetingId, String currentUserId) {
        UserEntity current = requireUser(currentUserId);
        MeetingEntity meeting = requireMeeting(meetingId);
        if (Boolean.TRUE.equals(meeting.getCanceled())) {
            throw new BusinessException(400, "会议已取消");
        }
        LocalDateTime now = LocalDateTime.now();
        if (now.isBefore(meeting.getStartAt())) {
            throw new BusinessException(400, "会议尚未开始，暂时无法签到");
        }
        if (now.isAfter(meeting.getEndAt())) {
            throw new BusinessException(400, "会议已结束，请申请补签");
        }
        MeetingInviteeEntity invitee = requireInvitee(meetingId, currentUserId);
        if (RESPONSE_LEAVE.equals(invitee.getResponse())) {
            throw new BusinessException(400, "已登记请假，无需签到");
        }
        if (!RESPONSE_ACCEPTED.equals(invitee.getResponse())) {
            throw new BusinessException(400, "请先接受邀请再签到");
        }
        if (invitee.getSignedAt() == null) {
            invitee.setSignedAt(now);
            inviteeMapper.updateById(invitee);
            appendLog(meetingId, "会议签到", null, current.getId(), current.getName());
        }
        return toDTO(meeting, loadInvitees(meetingId), loadLogs(meetingId));
    }

    @Override
    @Transactional
    public MeetingDTO applyMakeup(String meetingId, String currentUserId, ApplyMakeupRequest request) {
        UserEntity current = requireUser(currentUserId);
        MeetingEntity meeting = requireMeeting(meetingId);
        if (Boolean.TRUE.equals(meeting.getCanceled())) {
            throw new BusinessException(400, "会议已取消");
        }
        if (!LocalDateTime.now().isAfter(meeting.getEndAt())) {
            throw new BusinessException(400, "会议尚未结束，暂不需要补签");
        }
        MeetingInviteeEntity invitee = requireInvitee(meetingId, currentUserId);
        if (invitee.getSignedAt() != null) {
            throw new BusinessException(400, "已签到，无需补签");
        }
        if (RESPONSE_LEAVE.equals(invitee.getResponse())) {
            throw new BusinessException(400, "已登记请假，无需补签");
        }
        if (MAKEUP_PENDING.equals(invitee.getMakeupState())) {
            throw new BusinessException(400, "补签申请正在审批中");
        }
        if (MAKEUP_APPROVED.equals(invitee.getMakeupState())) {
            throw new BusinessException(400, "补签已通过，无需重复申请");
        }
        invitee.setMakeupReason(request.getReason().trim());
        invitee.setMakeupState(MAKEUP_PENDING);
        invitee.setMakeupRequestedAt(LocalDateTime.now());
        invitee.setMakeupDecidedBy(null);
        invitee.setMakeupDecisionReason(null);
        invitee.setMakeupDecidedAt(null);
        inviteeMapper.updateById(invitee);
        appendLog(meetingId, "提交补签", request.getReason().trim(),
                current.getId(), current.getName());
        return toDTO(meeting, loadInvitees(meetingId), loadLogs(meetingId));
    }

    @Override
    @Transactional
    public MeetingDTO decideMakeup(String meetingId, String targetUserId, String currentUserId,
                                   MakeupDecisionRequest request) {
        UserEntity operator = requireUser(currentUserId);
        MeetingEntity meeting = requireMeeting(meetingId);
        requireManagePermission(operator, meeting);
        MeetingInviteeEntity target = requireInvitee(meetingId, targetUserId);
        if (!MAKEUP_PENDING.equals(target.getMakeupState())) {
            throw new BusinessException(400, "该成员没有待审批的补签申请");
        }
        String decision = Boolean.TRUE.equals(request.getApproved()) ? MAKEUP_APPROVED : MAKEUP_REJECTED;
        target.setMakeupState(decision);
        target.setMakeupDecidedBy(operator.getId());
        target.setMakeupDecidedAt(LocalDateTime.now());
        target.setMakeupDecisionReason(
                StringUtils.hasText(request.getReason()) ? request.getReason().trim() : null);
        inviteeMapper.updateById(target);

        String label = MAKEUP_APPROVED.equals(decision) ? "补签通过" : "补签退回";
        StringBuilder detail = new StringBuilder(target.getName()).append("：")
                .append(target.getMakeupReason() == null ? "" : target.getMakeupReason());
        if (StringUtils.hasText(request.getReason())) {
            detail.append(" · ").append(request.getReason().trim());
        }
        appendLog(meetingId, label, detail.toString(), operator.getId(), operator.getName());
        return toDTO(meeting, loadInvitees(meetingId), loadLogs(meetingId));
    }

    @Override
    @Transactional
    public MeetingDTO reschedule(String meetingId, String currentUserId,
                                 RescheduleMeetingRequest request) {
        UserEntity operator = requireUser(currentUserId);
        MeetingEntity meeting = requireMeeting(meetingId);
        requireManagePermission(operator, meeting);
        if (Boolean.TRUE.equals(meeting.getCanceled())) {
            throw new BusinessException(400, "会议已取消");
        }
        if (LocalDateTime.now().isAfter(meeting.getStartAt())) {
            throw new BusinessException(400, "会议已开始，无法改期");
        }
        if (!request.getEndAt().isAfter(request.getStartAt())) {
            throw new BusinessException(400, "结束时间必须晚于开始时间");
        }
        if (sameSchedule(request.getStartAt(), request.getEndAt(),
                meeting.getStartAt(), meeting.getEndAt())) {
            throw new BusinessException(400, "新时间与当前安排相同，无需改期");
        }
        if (!request.getStartAt().isAfter(LocalDateTime.now())) {
            throw new BusinessException(400, "新的开始时间必须晚于当前时间");
        }

        meeting.setStartAt(request.getStartAt());
        meeting.setEndAt(request.getEndAt());
        meeting.setRevision(meeting.getRevision() == null ? 2 : meeting.getRevision() + 1);
        meetingMapper.updateById(meeting);

        List<MeetingInviteeEntity> invitees = loadInvitees(meetingId);
        List<String> needReconfirm = new ArrayList<>();
        int inviteVersion = 1;
        for (MeetingInviteeEntity invitee : invitees) {
            if (RESPONSE_LEAVE.equals(invitee.getResponse())) {
                continue;
            }
            invitee.setResponse(RESPONSE_INVITED);
            invitee.setSignedAt(null);
            invitee.setInviteVersion(
                    invitee.getInviteVersion() == null ? 2 : invitee.getInviteVersion() + 1);
            inviteeMapper.updateById(invitee);
            needReconfirm.add(invitee.getUserId());
            inviteVersion = invitee.getInviteVersion();
        }
        // 通知矩阵：只给需要重新确认的人发新版通知；失效范围覆盖全体受邀者（含已请假者）
        notificationService.publishMeetingRescheduled(meetingId, inviteVersion, needReconfirm,
                invitees.stream().map(MeetingInviteeEntity::getUserId).toList());

        String range = RANGE_FORMAT.format(request.getStartAt()) + "–"
                + RANGE_FORMAT.format(request.getEndAt());
        appendLog(meetingId, "会议改期", range + " · " + request.getReason().trim(),
                operator.getId(), operator.getName());
        return toDTO(meeting, loadInvitees(meetingId), loadLogs(meetingId));
    }

    @Override
    @Transactional
    public MeetingDTO cancel(String meetingId, String currentUserId, CancelMeetingRequest request) {
        UserEntity operator = requireUser(currentUserId);
        MeetingEntity meeting = requireMeeting(meetingId);
        requireManagePermission(operator, meeting);
        if (Boolean.TRUE.equals(meeting.getCanceled())) {
            throw new BusinessException(400, "会议已取消，无需重复操作");
        }
        if (LocalDateTime.now().isAfter(meeting.getStartAt())) {
            throw new BusinessException(400, "会议已开始，无法取消");
        }
        meeting.setCanceled(true);
        meeting.setCancelReason(request.getReason().trim());
        meetingMapper.updateById(meeting);
        // 通知矩阵：取消不新增系统通知，只让尚未读的提醒失效
        notificationService.revokeMeetingEvents(meetingId,
                loadInvitees(meetingId).stream().map(MeetingInviteeEntity::getUserId).toList());
        appendLog(meetingId, "取消会议", request.getReason().trim(),
                operator.getId(), operator.getName());
        return toDTO(meeting, loadInvitees(meetingId), loadLogs(meetingId));
    }

    @Override
    @Transactional
    public MeetingDTO submitOutput(String meetingId, String currentUserId,
                                   SubmitMeetingOutputRequest request) {
        UserEntity operator = requireUser(currentUserId);
        MeetingEntity meeting = requireMeeting(meetingId);
        requireManagePermission(operator, meeting);
        if (Boolean.TRUE.equals(meeting.getCanceled())) {
            throw new BusinessException(400, "会议已取消，无需归档");
        }
        if (!LocalDateTime.now().isAfter(meeting.getEndAt())) {
            throw new BusinessException(400, "会议尚未结束，暂时无法归档产出");
        }
        if (StringUtils.hasText(meeting.getOutputContent())) {
            throw new BusinessException(400, "产出已归档，不可覆盖");
        }
        meeting.setOutputContent(request.getContent().trim());
        meeting.setOutputMinutes(request.getMinutes());
        meeting.setOutputActions(request.getActions());
        meeting.setOutputSubmittedBy(operator.getId());
        meeting.setOutputSubmittedAt(LocalDateTime.now());
        meetingMapper.updateById(meeting);

        String outputLabel = "exchange".equals(meeting.getType()) ? "提交交流成果" : "提交周报";
        appendLog(meetingId, outputLabel, null, operator.getId(), operator.getName());
        return toDTO(meeting, loadInvitees(meetingId), loadLogs(meetingId));
    }

    // ============ 内部工具 ============

    private UserEntity requireUser(String userId) {
        UserEntity user = StringUtils.hasText(userId) ? userMapper.selectById(userId) : null;
        if (user == null) {
            throw new BusinessException(401, "登录状态已失效，请重新登录");
        }
        return user;
    }

    private boolean sameSchedule(LocalDateTime startA, LocalDateTime endA,
                                 LocalDateTime startB, LocalDateTime endB) {
        // 库中时间精度低于纳秒，按秒比较避免误判为不同
        return startA.truncatedTo(ChronoUnit.SECONDS).equals(startB.truncatedTo(ChronoUnit.SECONDS))
                && endA.truncatedTo(ChronoUnit.SECONDS).equals(endB.truncatedTo(ChronoUnit.SECONDS));
    }

    private MeetingEntity findByRequestId(String organizerId, String requestId) {
        return meetingMapper.selectOne(new LambdaQueryWrapper<MeetingEntity>()
                .eq(MeetingEntity::getOrganizerId, organizerId)
                .eq(MeetingEntity::getRequestId, requestId)
                .last("limit 1"));
    }

    private MeetingEntity requireMeeting(String meetingId) {
        MeetingEntity meeting = meetingMapper.selectById(meetingId);
        if (meeting == null) {
            throw new BusinessException(404, "会议不存在或已被删除");
        }
        return meeting;
    }

    private MeetingInviteeEntity requireInvitee(String meetingId, String userId) {
        MeetingInviteeEntity invitee = inviteeMapper.selectOne(
                new LambdaQueryWrapper<MeetingInviteeEntity>()
                        .eq(MeetingInviteeEntity::getMeetingId, meetingId)
                        .eq(MeetingInviteeEntity::getUserId, userId));
        if (invitee == null) {
            throw new BusinessException(403, "你不在本次会议的受邀名单中");
        }
        return invitee;
    }

    private List<MeetingInviteeEntity> loadInvitees(String meetingId) {
        return inviteeMapper.selectList(new LambdaQueryWrapper<MeetingInviteeEntity>()
                .eq(MeetingInviteeEntity::getMeetingId, meetingId)
                .orderByAsc(MeetingInviteeEntity::getCreateTime));
    }

    private List<MeetingLogEntity> loadLogs(String meetingId) {
        return logMapper.selectList(new LambdaQueryWrapper<MeetingLogEntity>()
                .eq(MeetingLogEntity::getMeetingId, meetingId)
                .orderByAsc(MeetingLogEntity::getCreateTime));
    }

    private void appendLog(String meetingId, String label, String detail,
                           String actorId, String actorName) {
        logMapper.insert(MeetingLogEntity.builder()
                .meetingId(meetingId)
                .label(label)
                .detail(detail)
                .actorId(actorId)
                .actorName(actorName)
                .build());
    }

    private boolean isTeacher(UserEntity user) {
        return "TEACHER".equalsIgnoreCase(user.getRole());
    }

    private boolean isDepartmentLead(UserEntity user) {
        return Boolean.TRUE.equals(user.getDepartmentLead());
    }

    private boolean isManager(UserEntity user) {
        return isTeacher(user) || isDepartmentLead(user);
    }

    private String displayDepartment(UserEntity user) {
        return MemberDepartment.display(user.getRole(), user.getOrganization());
    }

    private void requireManager(UserEntity user) {
        if (!isManager(user)) {
            throw new BusinessException(403, "只有部门负责人或管理员/教师可以管理会议");
        }
    }

    private void requireManagePermission(UserEntity operator, MeetingEntity meeting) {
        if (!isManager(operator)) {
            throw new BusinessException(403, "只有部门负责人或管理员/教师可以管理会议");
        }
        if (isTeacher(operator)) {
            return;
        }
        if (!meeting.getDepartment().equals(displayDepartment(operator))) {
            throw new BusinessException(403, "只能管理本部门的会议");
        }
    }

    private boolean canView(MeetingEntity meeting, List<MeetingInviteeEntity> invitees,
                            UserEntity current) {
        boolean invited = invitees.stream()
                .anyMatch(i -> i.getUserId().equals(current.getId()));
        if (invited || meeting.getOrganizerId().equals(current.getId())) {
            return true;
        }
        if (!isManager(current)) {
            return false;
        }
        return isTeacher(current) || meeting.getDepartment().equals(displayDepartment(current));
    }

    private String resolveDepartment(UserEntity organizer, String requestedDepartment) {
        if (isTeacher(organizer)) {
            if (!StringUtils.hasText(requestedDepartment)) {
                throw new BusinessException(400, "请选择会议归属部门");
            }
            return MemberDepartment.requireStudentDepartment(requestedDepartment);
        }
        String own = displayDepartment(organizer);
        return MemberDepartment.requireStudentDepartment(own);
    }

    private List<MeetingInviteeEntity> buildInvitees(UserEntity organizer, String department,
                                                     List<String> inviteeIds) {
        Set<String> unique = new LinkedHashSet<>(inviteeIds);
        if (unique.isEmpty()) {
            throw new BusinessException(400, "请至少选择一位受邀成员");
        }
        List<UserEntity> users = userMapper.selectBatchIds(unique);
        Map<String, UserEntity> userMap = users.stream()
                .collect(Collectors.toMap(UserEntity::getId, Function.identity(), (a, b) -> a));

        List<MeetingInviteeEntity> invitees = new ArrayList<>();
        boolean teacher = isTeacher(organizer);
        for (String userId : unique) {
            if (organizer.getId().equals(userId)) {
                throw new BusinessException(400, "不需要邀请自己");
            }
            UserEntity invitee = userMap.get(userId);
            if (invitee == null) {
                throw new BusinessException(400, "受邀成员不存在");
            }
            if (!"STUDENT".equalsIgnoreCase(invitee.getRole())) {
                throw new BusinessException(400, "不需要邀请管理员/教师");
            }
            if (!teacher && !department.equals(invitee.getOrganization())) {
                throw new BusinessException(400, "只能邀请本部门成员");
            }
            invitees.add(MeetingInviteeEntity.builder()
                    .userId(invitee.getId())
                    .name(invitee.getName())
                    .department(invitee.getOrganization())
                    .response(RESPONSE_INVITED)
                    .inviteVersion(1)
                    .build());
        }
        return invitees;
    }

    private MeetingDTO toDTO(MeetingEntity meeting, List<MeetingInviteeEntity> invitees,
                             List<MeetingLogEntity> logs) {
        MeetingDTO.OutputDTO output = null;
        if (StringUtils.hasText(meeting.getOutputContent())) {
            output = MeetingDTO.OutputDTO.builder()
                    .content(meeting.getOutputContent())
                    .minutes(meeting.getOutputMinutes())
                    .actions(meeting.getOutputActions())
                    .submittedBy(meeting.getOutputSubmittedBy())
                    .submittedAt(meeting.getOutputSubmittedAt())
                    .build();
        }

        return MeetingDTO.builder()
                .id(meeting.getId())
                .title(meeting.getTitle())
                .type(meeting.getType())
                .startAt(meeting.getStartAt())
                .endAt(meeting.getEndAt())
                .venue(meeting.getVenue())
                .agenda(meeting.getAgenda())
                .department(meeting.getDepartment())
                .organizerId(meeting.getOrganizerId())
                .organizerName(meeting.getOrganizerName())
                .revision(meeting.getRevision())
                .canceled(Boolean.TRUE.equals(meeting.getCanceled()))
                .cancelReason(meeting.getCancelReason())
                .invitees(invitees.stream().map(this::toInviteeDTO).toList())
                .output(output)
                .logs(logs.stream()
                        .map(log -> MeetingDTO.LogDTO.builder()
                                .label(log.getLabel())
                                .detail(log.getDetail())
                                .actorId(log.getActorId())
                                .actorName(log.getActorName())
                                .time(log.getCreateTime())
                                .build())
                        .toList())
                .build();
    }

    private MeetingDTO.InviteeDTO toInviteeDTO(MeetingInviteeEntity invitee) {
        MeetingDTO.MakeupDTO makeup = null;
        if (StringUtils.hasText(invitee.getMakeupState())) {
            makeup = MeetingDTO.MakeupDTO.builder()
                    .reason(invitee.getMakeupReason())
                    .requestedAt(invitee.getMakeupRequestedAt())
                    .state(invitee.getMakeupState())
                    .decidedBy(invitee.getMakeupDecidedBy())
                    .decisionReason(invitee.getMakeupDecisionReason())
                    .decidedAt(invitee.getMakeupDecidedAt())
                    .build();
        }
        return MeetingDTO.InviteeDTO.builder()
                .userId(invitee.getUserId())
                .name(invitee.getName())
                .department(invitee.getDepartment())
                .response(invitee.getResponse())
                .leaveReason(invitee.getLeaveReason())
                .inviteVersion(invitee.getInviteVersion())
                .signedAt(invitee.getSignedAt())
                .makeup(makeup)
                .build();
    }

    @Override
    public MeetingStatsDTO getDepartmentStats(String currentUserId, String department,
                                              LocalDate from, LocalDate to) {
        UserEntity user = requireUser(currentUserId);
        if (!isManager(user)) {
            throw new BusinessException(403, "只有部门负责人或管理员/教师可以查看会议统计");
        }

        // 负责人只能看本部门；教师可指定部门，缺省为两部门合并
        String scope;
        if (isTeacher(user)) {
            if (!StringUtils.hasText(department) || "ALL".equalsIgnoreCase(department.trim())) {
                scope = "ALL";
            } else {
                scope = MemberDepartment.requireStudentDepartment(department);
            }
        } else {
            String own = displayDepartment(user);
            if (StringUtils.hasText(department) && !own.equals(department.trim())) {
                throw new BusinessException(403, "只能查看本部门的会议统计");
            }
            scope = own;
        }

        LocalDate start = from != null ? from : LocalDate.now().withDayOfMonth(1);
        LocalDate end = to != null ? to : LocalDate.now();
        if (end.isBefore(start)) {
            throw new BusinessException(400, "结束日期不能早于开始日期");
        }

        LambdaQueryWrapper<MeetingEntity> wrapper = new LambdaQueryWrapper<MeetingEntity>()
                .ge(MeetingEntity::getStartAt, start.atStartOfDay())
                .lt(MeetingEntity::getStartAt, end.plusDays(1).atStartOfDay())
                .orderByDesc(MeetingEntity::getStartAt);
        if (!"ALL".equals(scope)) {
            wrapper.eq(MeetingEntity::getDepartment, scope);
        }
        List<MeetingEntity> meetings = meetingMapper.selectList(wrapper);

        Map<String, List<MeetingInviteeEntity>> inviteeMap = meetings.isEmpty()
                ? Map.of()
                : inviteeMapper.selectList(new LambdaQueryWrapper<MeetingInviteeEntity>()
                        .in(MeetingInviteeEntity::getMeetingId,
                                meetings.stream().map(MeetingEntity::getId).toList()))
                .stream().collect(Collectors.groupingBy(MeetingInviteeEntity::getMeetingId));

        LocalDateTime now = LocalDateTime.now();
        int sessions = 0;
        int finishedSessions = 0;
        int expected = 0;
        int normal = 0;
        int makeup = 0;
        int outputRequired = 0;
        int outputArchived = 0;
        List<MeetingStatsDTO.Item> items = new ArrayList<>();

        for (MeetingEntity meeting : meetings) {
            boolean canceled = Boolean.TRUE.equals(meeting.getCanceled());
            boolean finished = !canceled && meeting.getEndAt() != null
                    && meeting.getEndAt().isBefore(now);
            List<MeetingInviteeEntity> invitees = inviteeMap.getOrDefault(meeting.getId(), List.of());

            int itemExpected = 0;
            int itemChecked = 0;
            int itemMakeup = 0;
            for (MeetingInviteeEntity invitee : invitees) {
                // 会前请假不计入应到；未回应仍计入
                if (RESPONSE_LEAVE.equals(invitee.getResponse())) {
                    continue;
                }
                itemExpected++;
                if (invitee.getSignedAt() != null) {
                    itemChecked++;
                } else if (MAKEUP_APPROVED.equals(invitee.getMakeupState())) {
                    // 同一人同一场不重复计入正常签到与补签
                    itemMakeup++;
                }
            }

            boolean archived = StringUtils.hasText(meeting.getOutputContent());
            if (!canceled) {
                sessions++;
            }
            if (finished) {
                finishedSessions++;
                expected += itemExpected;
                normal += itemChecked;
                makeup += itemMakeup;
                if (isOutputRequired(meeting.getType())) {
                    outputRequired++;
                }
                if (archived) {
                    outputArchived++;
                }
            }

            items.add(MeetingStatsDTO.Item.builder()
                    .id(meeting.getId())
                    .title(meeting.getTitle())
                    .type(meeting.getType())
                    .department(meeting.getDepartment())
                    .startAt(meeting.getStartAt())
                    .endAt(meeting.getEndAt())
                    .canceled(canceled)
                    .finished(finished)
                    .expected(itemExpected)
                    .checkedIn(itemChecked)
                    .makeup(itemMakeup)
                    .outputArchived(archived)
                    .build());
        }

        Double attendanceRate = expected == 0 ? null
                : Math.round((normal + makeup) * 10000.0 / expected) / 10000.0;

        return MeetingStatsDTO.builder()
                .department(scope)
                .from(start)
                .to(end)
                .updatedAt(now)
                .sessions(sessions)
                .finishedSessions(finishedSessions)
                .expectedAttendances(expected)
                .normalCheckins(normal)
                .makeupCheckins(makeup)
                .attendanceRate(attendanceRate)
                .outputRequired(outputRequired)
                .outputArchived(outputArchived)
                .items(items)
                .build();
    }

    private boolean isOutputRequired(String type) {
        return "group".equals(type) || "exchange".equals(type);
    }
}
