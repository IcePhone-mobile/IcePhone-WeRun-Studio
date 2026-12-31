package com.werun.icephone.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.common.member.MemberDepartment;
import com.werun.icephone.dto.todo.TodoViews;
import com.werun.icephone.entity.CollabProjectEntity;
import com.werun.icephone.entity.CollabProjectMemberEntity;
import com.werun.icephone.entity.CollabTaskClaimEntity;
import com.werun.icephone.entity.CollabTaskEntity;
import com.werun.icephone.entity.CollabTaskEventEntity;
import com.werun.icephone.entity.MeetingEntity;
import com.werun.icephone.entity.MeetingInviteeEntity;
import com.werun.icephone.entity.MeetingLogEntity;
import com.werun.icephone.entity.UserEntity;
import com.werun.icephone.mapper.CollabProjectMapper;
import com.werun.icephone.mapper.CollabProjectMemberMapper;
import com.werun.icephone.mapper.CollabTaskClaimMapper;
import com.werun.icephone.mapper.CollabTaskEventMapper;
import com.werun.icephone.mapper.CollabTaskMapper;
import com.werun.icephone.mapper.MeetingInviteeMapper;
import com.werun.icephone.mapper.MeetingLogMapper;
import com.werun.icephone.mapper.MeetingMapper;
import com.werun.icephone.mapper.UserMapper;
import com.werun.icephone.service.TodoService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * 统一待办聚合服务：在服务端一次性按权限汇总任务与会议的待处理项和已处理历史。
 */
@Service
@RequiredArgsConstructor
public class TodoServiceImpl implements TodoService {

    private static final ZoneId ORG_ZONE = ZoneId.of("Asia/Shanghai");
    private static final long DUE_SOON_HOURS = 48;
    private static final int MAX_DONE_HISTORY = 100;

    private static final String UNASSIGNED = "UNASSIGNED";
    private static final String TODO = "TODO";
    private static final String IN_PROGRESS = "IN_PROGRESS";
    private static final String REVIEW = "REVIEW";
    private static final String RETURNED = "RETURNED";
    private static final String DONE = "DONE";
    private static final String CANCELED = "CANCELED";
    private static final String MODE_CLAIM = "CLAIM";
    private static final String CLAIM_PENDING = "PENDING";

    private static final Map<String, String> HANDLED_TASK_EVENTS = Map.ofEntries(
            Map.entry("TASK_STARTED", "开始执行"),
            Map.entry("TASK_SUBMITTED", "提交成果"),
            Map.entry("TASK_APPROVED", "审核通过"),
            Map.entry("TASK_RETURNED", "退回成果"),
            Map.entry("TASK_DELAYED", "已延期"),
            Map.entry("TASK_TRANSFERRED", "已转派"),
            Map.entry("TASK_CANCELED", "已取消"),
            Map.entry("TASK_REOPENED", "已重开"),
            Map.entry("TASK_REQUIREMENT_CHANGED", "调整结项要求"),
            Map.entry("CLAIM_APPLIED", "申请认领"),
            Map.entry("CLAIM_APPROVED", "通过认领"),
            Map.entry("CLAIM_REJECTED", "拒绝认领")
    );

    private static final Set<String> HANDLED_MEETING_LABELS = Set.of(
            "接受会议邀请", "登记请假", "会议签到", "提交补签",
            "补签通过", "补签退回", "会议改期", "取消会议",
            "提交周报", "提交交流成果", "归档集会记录"
    );

    private final UserMapper userMapper;
    private final CollabProjectMapper projectMapper;
    private final CollabProjectMemberMapper projectMemberMapper;
    private final CollabTaskMapper taskMapper;
    private final CollabTaskClaimMapper claimMapper;
    private final CollabTaskEventMapper eventMapper;
    private final MeetingMapper meetingMapper;
    private final MeetingInviteeMapper meetingInviteeMapper;
    private final MeetingLogMapper meetingLogMapper;

    @Override
    @Transactional(readOnly = true)
    public TodoViews.TodoSummaryView getTodos(String actorId, String status, String order) {
        UserEntity actor = requireActor(actorId);
        LocalDateTime now = LocalDateTime.now(ORG_ZONE);
        String normalizedStatus = normalizeStatus(status);
        String normalizedOrder = normalizeOrder(order, normalizedStatus);

        List<CollabProjectEntity> projects = projectMapper.selectList(null);
        Map<String, CollabProjectEntity> projectMap = projects.stream()
                .collect(Collectors.toMap(CollabProjectEntity::getId, Function.identity()));

        Map<String, Set<String>> projectMembersMap = new HashMap<>();
        for (CollabProjectMemberEntity pm : projectMemberMapper.selectList(null)) {
            projectMembersMap.computeIfAbsent(pm.getProjectId(), k -> new HashSet<>())
                    .add(pm.getUserId());
        }
        Set<String> myProjectIds = projectMembersMap.entrySet().stream()
                .filter(e -> e.getValue().contains(actor.getId()))
                .map(Map.Entry::getKey)
                .collect(Collectors.toSet());

        List<CollabTaskEntity> activeTasks = taskMapper.selectList(
                new LambdaQueryWrapper<CollabTaskEntity>()
                        .notIn(CollabTaskEntity::getStatus, List.of(DONE, CANCELED)));
        Map<String, CollabTaskEntity> taskMap = new HashMap<>();
        for (CollabTaskEntity t : activeTasks) {
            taskMap.put(t.getId(), t);
        }

        List<CollabTaskClaimEntity> pendingClaims = claimMapper.selectList(
                new LambdaQueryWrapper<CollabTaskClaimEntity>()
                        .eq(CollabTaskClaimEntity::getStatus, CLAIM_PENDING)
                        .orderByAsc(CollabTaskClaimEntity::getAppliedAt));
        Map<String, List<CollabTaskClaimEntity>> pendingClaimsByTask = pendingClaims.stream()
                .collect(Collectors.groupingBy(CollabTaskClaimEntity::getTaskId));

        List<MeetingEntity> allMeetings = meetingMapper.selectList(null);
        Map<String, MeetingEntity> meetingMap = allMeetings.stream()
                .collect(Collectors.toMap(MeetingEntity::getId, Function.identity()));
        Map<String, List<MeetingInviteeEntity>> inviteesByMeeting = meetingInviteeMapper.selectList(null)
                .stream()
                .collect(Collectors.groupingBy(MeetingInviteeEntity::getMeetingId));

        // 批量加载任务涉及的用户（执行人、认领申请人）避免 N+1
        Set<String> userIds = new HashSet<>();
        for (CollabTaskEntity t : activeTasks) {
            if (StringUtils.hasText(t.getAssigneeId())) {
                userIds.add(t.getAssigneeId());
            }
        }
        for (CollabTaskClaimEntity c : pendingClaims) {
            if (StringUtils.hasText(c.getApplicantId())) {
                userIds.add(c.getApplicantId());
            }
        }
        Map<String, UserEntity> users = loadUsersMap(userIds);

        List<TodoViews.TodoItemView> pendingItems = buildPendingItems(
                actor, now, projectMap, projectMembersMap,
                activeTasks, pendingClaimsByTask, allMeetings, inviteesByMeeting, users);

        List<TodoViews.TodoItemView> doneItems = buildDoneItems(
                actor, projectMap, myProjectIds,
                taskMap, meetingMap, inviteesByMeeting);

        LocalDate today = now.toLocalDate();
        int todayCount = (int) pendingItems.stream()
                .filter(i -> i.getTime() != null && today.equals(i.getTime().toLocalDate()))
                .count();

        List<TodoViews.TodoItemView> selected = "done".equals(normalizedStatus)
                ? new ArrayList<>(doneItems)
                : new ArrayList<>(pendingItems);
        sortItems(selected, normalizedOrder);

        String userDept = isTeacher(actor)
                ? "全部部门"
                : MemberDepartment.display(actor.getRole(), actor.getOrganization());

        return TodoViews.TodoSummaryView.builder()
                .serverNow(now)
                .userName(actor.getName())
                .userDepartment(userDept)
                .canUseTimetable(!isTeacher(actor))
                .canViewAvailability(true)
                .pendingCount(pendingItems.size())
                .todayCount(todayCount)
                .doneCount(doneItems.size())
                .items(selected)
                .build();
    }

    private List<TodoViews.TodoItemView> buildPendingItems(
            UserEntity actor,
            LocalDateTime now,
            Map<String, CollabProjectEntity> projectMap,
            Map<String, Set<String>> projectMembersMap,
            List<CollabTaskEntity> activeTasks,
            Map<String, List<CollabTaskClaimEntity>> pendingClaimsByTask,
            List<MeetingEntity> allMeetings,
            Map<String, List<MeetingInviteeEntity>> inviteesByMeeting,
            Map<String, UserEntity> users) {
        List<TodoViews.TodoItemView> result = new ArrayList<>();
        LocalDateTime dueSoonCutoff = now.plusHours(DUE_SOON_HOURS);

        for (CollabTaskEntity task : activeTasks) {
            if (DONE.equals(task.getStatus()) || CANCELED.equals(task.getStatus())) {
                continue;
            }
            CollabProjectEntity project = task.getProjectId() == null
                    ? null : projectMap.get(task.getProjectId());
            if (project != null && Boolean.TRUE.equals(project.getClosed())) {
                continue;
            }
            String source = taskSource(task, project);

            // 1. 认领待审批（按任务聚合为一条）
            if (MODE_CLAIM.equals(task.getAssignmentMode())
                    && UNASSIGNED.equals(task.getStatus())
                    && !StringUtils.hasText(task.getAssigneeId())
                    && project != null
                    && canManageScope(actor, task.getScope())) {
                Set<String> members = projectMembersMap.getOrDefault(project.getId(), Set.of());
                List<CollabTaskClaimEntity> decidable = pendingClaimsByTask
                        .getOrDefault(task.getId(), List.of())
                        .stream()
                        .filter(c -> canDecideClaim(actor, task, members, c, users))
                        .toList();
                if (!decidable.isEmpty()) {
                    LocalDateTime earliest = decidable.get(0).getAppliedAt();
                    result.add(TodoViews.TodoItemView.builder()
                            .key("pending:task:" + task.getId() + ":claim")
                            .targetType("task")
                            .targetId(task.getId())
                            .title(task.getTitle())
                            .tag("认领待审批")
                            .tone("blue")
                            .icon("clipboard")
                            .source(source)
                            .actorName(actor.getName())
                            .detail(decidable.size() + " 条待处理申请")
                            .time(earliest)
                            .timeLabel("申请于")
                            .status("pending")
                            .canOpenDetail(true)
                            .build());
                }
            }

            // 2. 成果待审核（管理者） vs 本人负责的活动任务
            if (REVIEW.equals(task.getStatus()) && canManageScope(actor, task.getScope())) {
                UserEntity assignee = users.get(task.getAssigneeId());
                String submitterName = assignee != null ? assignee.getName() : "—";
                result.add(TodoViews.TodoItemView.builder()
                        .key("pending:task:" + task.getId() + ":review")
                        .targetType("task")
                        .targetId(task.getId())
                        .title(task.getTitle())
                        .tag("待审核")
                        .tone("blue")
                        .icon("clipboard")
                        .source(source)
                        .actorName(actor.getName())
                        .detail("提交人：" + submitterName)
                        .time(task.getDueAt())
                        .timeLabel("截止")
                        .status("pending")
                        .canOpenDetail(true)
                        .build());
            } else if (Objects.equals(actor.getId(), task.getAssigneeId())
                    && !REVIEW.equals(task.getStatus())
                    && !UNASSIGNED.equals(task.getStatus())) {
                String tag;
                String tone;
                if (RETURNED.equals(task.getStatus())) {
                    tag = "待重新提交";
                    tone = "amber";
                } else if (task.getDueAt() != null && task.getDueAt().isBefore(now)) {
                    tag = "已逾期";
                    tone = "amber";
                } else if (TODO.equals(task.getStatus())) {
                    tag = "待执行";
                    tone = "blue";
                } else if (task.getDueAt() != null && !task.getDueAt().isAfter(dueSoonCutoff)) {
                    tag = "即将到期";
                    tone = "amber";
                } else if (IN_PROGRESS.equals(task.getStatus())) {
                    // 按确认口径：本人负责的所有进行中任务均纳入待办
                    tag = "进行中";
                    tone = "blue";
                } else {
                    tag = "待处理";
                    tone = "blue";
                }
                result.add(TodoViews.TodoItemView.builder()
                        .key("pending:task:" + task.getId() + ":exec")
                        .targetType("task")
                        .targetId(task.getId())
                        .title(task.getTitle())
                        .tag(tag)
                        .tone(tone)
                        .icon("clipboard")
                        .source(source)
                        .actorName(actor.getName())
                        .detail("")
                        .time(task.getDueAt())
                        .timeLabel("截止")
                        .status("pending")
                        .canOpenDetail(true)
                        .build());
            }
        }

        // 3. 会议待办
        for (MeetingEntity meeting : allMeetings) {
            if (Boolean.TRUE.equals(meeting.getCanceled())) {
                continue;
            }
            List<MeetingInviteeEntity> invitees = inviteesByMeeting.getOrDefault(meeting.getId(), List.of());
            String source = "会议 · " + meetingTypeLabel(meeting.getType());

            MeetingInviteeEntity mine = invitees.stream()
                    .filter(i -> Objects.equals(i.getUserId(), actor.getId()))
                    .findFirst()
                    .orElse(null);
            if (mine != null && meeting.getEndAt() != null && meeting.getEndAt().isAfter(now)) {
                if ("invited".equals(mine.getResponse())) {
                    boolean rescheduled = meeting.getRevision() != null && meeting.getRevision() > 1;
                    result.add(TodoViews.TodoItemView.builder()
                            .key("pending:meeting:" + meeting.getId() + ":respond")
                            .targetType("meeting")
                            .targetId(meeting.getId())
                            .title(meeting.getTitle())
                            .tag(rescheduled ? "改期待确认" : "待回应")
                            .tone("blue")
                            .icon("calendar")
                            .source(source)
                            .actorName(actor.getName())
                            .detail("")
                            .time(meeting.getStartAt())
                            .timeLabel("会议开始")
                            .status("pending")
                            .canOpenDetail(true)
                            .build());
                } else if ("accepted".equals(mine.getResponse())
                        && mine.getSignedAt() == null
                        && meeting.getStartAt() != null
                        && !now.isBefore(meeting.getStartAt())) {
                    result.add(TodoViews.TodoItemView.builder()
                            .key("pending:meeting:" + meeting.getId() + ":checkin")
                            .targetType("meeting")
                            .targetId(meeting.getId())
                            .title(meeting.getTitle())
                            .tag("可签到")
                            .tone("teal")
                            .icon("checkCircle")
                            .source(source)
                            .actorName(actor.getName())
                            .detail("签到窗口关闭时间")
                            .time(meeting.getEndAt())
                            .timeLabel("截止")
                            .status("pending")
                            .canOpenDetail(true)
                            .build());
                }
            }

            if (canManageMeeting(actor, meeting.getDepartment())) {
                List<MeetingInviteeEntity> pendingMakeups = invitees.stream()
                        .filter(i -> "pending".equals(i.getMakeupState()))
                        .sorted(Comparator.comparing(MeetingInviteeEntity::getMakeupRequestedAt,
                                Comparator.nullsLast(Comparator.naturalOrder())))
                        .toList();
                if (!pendingMakeups.isEmpty()) {
                    result.add(TodoViews.TodoItemView.builder()
                            .key("pending:meeting:" + meeting.getId() + ":makeup")
                            .targetType("meeting")
                            .targetId(meeting.getId())
                            .title(meeting.getTitle())
                            .tag("补签待审")
                            .tone("amber")
                            .icon("checkCircle")
                            .source(source)
                            .actorName(actor.getName())
                            .detail(pendingMakeups.size() + " 人待审批")
                            .time(pendingMakeups.get(0).getMakeupRequestedAt())
                            .timeLabel("申请于")
                            .status("pending")
                            .canOpenDetail(true)
                            .build());
                }

                String outputLabel = requiredOutputLabel(meeting.getType());
                if (outputLabel != null
                        && meeting.getEndAt() != null
                        && !meeting.getEndAt().isAfter(now)
                        && !StringUtils.hasText(meeting.getOutputContent())) {
                    result.add(TodoViews.TodoItemView.builder()
                            .key("pending:meeting:" + meeting.getId() + ":output")
                            .targetType("meeting")
                            .targetId(meeting.getId())
                            .title(meeting.getTitle())
                            .tag("待提交" + outputLabel)
                            .tone("blue")
                            .icon("file")
                            .source(source)
                            .actorName(actor.getName())
                            .detail("")
                            .time(meeting.getEndAt())
                            .timeLabel("截止")
                            .status("pending")
                            .canOpenDetail(true)
                            .build());
                }
            }
        }

        return result;
    }

    private List<TodoViews.TodoItemView> buildDoneItems(
            UserEntity actor,
            Map<String, CollabProjectEntity> projectMap,
            Set<String> myProjectIds,
            Map<String, CollabTaskEntity> taskMap,
            Map<String, MeetingEntity> meetingMap,
            Map<String, List<MeetingInviteeEntity>> inviteesByMeeting) {
        List<TodoViews.TodoItemView> done = new ArrayList<>();

        // 先在 SQL 中按已处理事件类型过滤再 LIMIT，避免非待办日志挤掉真实记录
        List<CollabTaskEventEntity> taskEvents = eventMapper.selectList(
                new LambdaQueryWrapper<CollabTaskEventEntity>()
                        .eq(CollabTaskEventEntity::getActorId, actor.getId())
                        .isNotNull(CollabTaskEventEntity::getTaskId)
                        .in(CollabTaskEventEntity::getEventType, HANDLED_TASK_EVENTS.keySet())
                        .orderByDesc(CollabTaskEventEntity::getCreatedAt)
                        .last("LIMIT " + MAX_DONE_HISTORY));

        Set<String> missingTaskIds = taskEvents.stream()
                .map(CollabTaskEventEntity::getTaskId)
                .filter(id -> !taskMap.containsKey(id))
                .collect(Collectors.toSet());
        if (!missingTaskIds.isEmpty()) {
            for (CollabTaskEntity t : taskMapper.selectBatchIds(missingTaskIds)) {
                taskMap.put(t.getId(), t);
            }
        }

        for (CollabTaskEventEntity e : taskEvents) {
            String tag = HANDLED_TASK_EVENTS.get(e.getEventType());
            if (tag == null) {
                continue;
            }
            if ("TASK_SUBMITTED".equals(e.getEventType()) && RETURNED.equals(e.getFromStatus())) {
                tag = "重新提交成果";
            }
            CollabTaskEntity task = taskMap.get(e.getTaskId());
            if (task == null) {
                continue;
            }
            CollabProjectEntity project = task.getProjectId() == null
                    ? null : projectMap.get(task.getProjectId());
            boolean canOpen = canViewTask(actor, task, project, myProjectIds);
            done.add(TodoViews.TodoItemView.builder()
                    .key("done:task:" + e.getId())
                    .targetType("task")
                    .targetId(task.getId())
                    .title(task.getTitle())
                    .tag(tag)
                    .tone("gray")
                    .icon("clipboard")
                    .source(taskSource(task, project))
                    .actorName(actor.getName())
                    .detail(canOpen ? "" : "当前无详情访问权限")
                    .time(e.getCreatedAt())
                    .timeLabel("处理于")
                    .status("done")
                    .canOpenDetail(canOpen)
                    .build());
        }

        List<MeetingLogEntity> meetingLogs = meetingLogMapper.selectList(
                new LambdaQueryWrapper<MeetingLogEntity>()
                        .eq(MeetingLogEntity::getActorId, actor.getId())
                        .in(MeetingLogEntity::getLabel, HANDLED_MEETING_LABELS)
                        .orderByDesc(MeetingLogEntity::getCreateTime)
                        .last("LIMIT " + MAX_DONE_HISTORY));
        for (MeetingLogEntity log : meetingLogs) {
            if (!HANDLED_MEETING_LABELS.contains(log.getLabel())) {
                continue;
            }
            MeetingEntity meeting = meetingMap.get(log.getMeetingId());
            if (meeting == null) {
                continue;
            }
            List<MeetingInviteeEntity> invitees = inviteesByMeeting.getOrDefault(meeting.getId(), List.of());
            boolean canOpen = canViewMeeting(actor, meeting, invitees);
            done.add(TodoViews.TodoItemView.builder()
                    .key("done:meeting:" + log.getId())
                    .targetType("meeting")
                    .targetId(meeting.getId())
                    .title(meeting.getTitle())
                    .tag(log.getLabel())
                    .tone("gray")
                    .icon("calendar")
                    .source("会议 · " + meetingTypeLabel(meeting.getType()))
                    .actorName(actor.getName())
                    .detail(canOpen ? "" : "当前无详情访问权限")
                    .time(log.getCreateTime())
                    .timeLabel("处理于")
                    .status("done")
                    .canOpenDetail(canOpen)
                    .build());
        }

        done.sort(Comparator.comparing(TodoViews.TodoItemView::getTime,
                Comparator.nullsLast(Comparator.reverseOrder())));
        if (done.size() > MAX_DONE_HISTORY) {
            return done.subList(0, MAX_DONE_HISTORY);
        }
        return done;
    }

    private void sortItems(List<TodoViews.TodoItemView> items, String order) {
        Comparator<LocalDateTime> timeCmp = "recent".equals(order)
                ? Comparator.nullsLast(Comparator.reverseOrder())
                : Comparator.nullsLast(Comparator.naturalOrder());
        items.sort(Comparator.comparing(TodoViews.TodoItemView::getTime, timeCmp)
                .thenComparing(TodoViews.TodoItemView::getTitle, Comparator.nullsLast(String::compareTo)));
    }

    private boolean canDecideClaim(UserEntity actor, CollabTaskEntity task, Set<String> projectMembers,
                                   CollabTaskClaimEntity claim, Map<String, UserEntity> users) {
        if (!projectMembers.contains(claim.getApplicantId())) {
            return false;
        }
        UserEntity applicant = users.get(claim.getApplicantId());
        if (applicant == null || isTeacher(applicant)) {
            return false;
        }
        if (isTeacher(actor)) {
            return true;
        }
        return isLead(actor)
                && Objects.equals(actor.getOrganization(), task.getScope())
                && Objects.equals(actor.getOrganization(), applicant.getOrganization());
    }

    private boolean canViewTask(UserEntity actor, CollabTaskEntity task,
                                CollabProjectEntity project, Set<String> myProjectIds) {
        if (canManageScope(actor, task.getScope())) {
            return true;
        }
        if (Objects.equals(actor.getId(), task.getAssigneeId())) {
            return true;
        }
        return project != null
                && !Boolean.TRUE.equals(project.getClosed())
                && MODE_CLAIM.equals(task.getAssignmentMode())
                && UNASSIGNED.equals(task.getStatus())
                && !StringUtils.hasText(task.getAssigneeId())
                && myProjectIds.contains(project.getId());
    }

    private boolean canViewMeeting(UserEntity actor, MeetingEntity meeting,
                                   List<MeetingInviteeEntity> invitees) {
        if (canManageMeeting(actor, meeting.getDepartment())) {
            return true;
        }
        return invitees.stream().anyMatch(i -> Objects.equals(i.getUserId(), actor.getId()));
    }

    private boolean canManageScope(UserEntity actor, String scope) {
        return isTeacher(actor) || (isLead(actor) && Objects.equals(actor.getOrganization(), scope));
    }

    private boolean canManageMeeting(UserEntity actor, String department) {
        return isTeacher(actor) || (isLead(actor) && Objects.equals(actor.getOrganization(), department));
    }

    private String taskSource(CollabTaskEntity task, CollabProjectEntity project) {
        return project != null ? "任务 · " + project.getTitle() : "任务 · 独立任务";
    }

    private String meetingTypeLabel(String type) {
        return switch (type == null ? "" : type) {
            case "group" -> "组会";
            case "internal" -> "内部集会";
            case "exchange" -> "交流预约";
            default -> "会议";
        };
    }

    private String requiredOutputLabel(String type) {
        return switch (type == null ? "" : type) {
            case "group" -> "周报";
            case "exchange" -> "交流成果";
            default -> null;
        };
    }

    private String normalizeStatus(String status) {
        if (!StringUtils.hasText(status)) {
            return "pending";
        }
        String value = status.trim().toLowerCase(Locale.ROOT);
        if ("pending".equals(value) || "done".equals(value)) {
            return value;
        }
        throw new BusinessException(400, "status 仅支持 pending 或 done");
    }

    private String normalizeOrder(String order, String status) {
        if (!StringUtils.hasText(order)) {
            return "done".equals(status) ? "recent" : "soon";
        }
        String value = order.trim().toLowerCase(Locale.ROOT);
        if ("soon".equals(value) || "recent".equals(value)) {
            return value;
        }
        throw new BusinessException(400, "order 仅支持 soon 或 recent");
    }

    private Map<String, UserEntity> loadUsersMap(Set<String> ids) {
        if (ids.isEmpty()) {
            return Collections.emptyMap();
        }
        return userMapper.selectBatchIds(ids).stream()
                .collect(Collectors.toMap(UserEntity::getId, Function.identity()));
    }

    private UserEntity requireActor(String actorId) {
        UserEntity user = StringUtils.hasText(actorId) ? userMapper.selectById(actorId) : null;
        if (user == null) {
            throw new BusinessException(401, "未登录或账号不存在");
        }
        return user;
    }

    private boolean isTeacher(UserEntity user) {
        return "TEACHER".equalsIgnoreCase(user.getRole());
    }

    private boolean isLead(UserEntity user) {
        return "STUDENT".equalsIgnoreCase(user.getRole()) && Boolean.TRUE.equals(user.getDepartmentLead());
    }
}
