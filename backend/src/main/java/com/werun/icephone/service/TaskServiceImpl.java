package com.werun.icephone.service;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.task.TaskRequests;
import com.werun.icephone.dto.task.TaskViews;
import com.werun.icephone.entity.CollabProjectEntity;
import com.werun.icephone.entity.CollabProjectMemberEntity;
import com.werun.icephone.entity.CollabTaskClaimEntity;
import com.werun.icephone.entity.CollabTaskEntity;
import com.werun.icephone.entity.CollabTaskEventEntity;
import com.werun.icephone.entity.CollabTaskSubmissionEntity;
import com.werun.icephone.entity.UserEntity;
import com.werun.icephone.mapper.CollabProjectMapper;
import com.werun.icephone.mapper.CollabProjectMemberMapper;
import com.werun.icephone.mapper.CollabTaskClaimMapper;
import com.werun.icephone.mapper.CollabTaskEventMapper;
import com.werun.icephone.mapper.CollabTaskMapper;
import com.werun.icephone.mapper.CollabTaskSubmissionMapper;
import com.werun.icephone.mapper.UserMapper;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.util.ArrayList;
import java.util.Collection;
import java.util.Collections;
import java.util.Comparator;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;

/**
 * 任务域全部业务规则。权限只取自数据库中的当前账号，不接受请求伪造角色。
 */
@Service
@RequiredArgsConstructor
public class TaskServiceImpl implements TaskService {

    private static final ZoneId ORG_ZONE = ZoneId.of("Asia/Shanghai");
    private static final Set<String> DEPARTMENTS = Set.of("IcePhone", "WeRun");
    private static final Set<String> PROJECT_SCOPES = Set.of("IcePhone", "WeRun", "合作项目");

    private static final String UNASSIGNED = "UNASSIGNED";
    private static final String TODO = "TODO";
    private static final String IN_PROGRESS = "IN_PROGRESS";
    private static final String REVIEW = "REVIEW";
    private static final String RETURNED = "RETURNED";
    private static final String DONE = "DONE";
    private static final String CANCELED = "CANCELED";

    private static final String MODE_ASSIGN = "ASSIGN";
    private static final String MODE_CLAIM = "CLAIM";
    private static final String CLAIM_PENDING = "PENDING";
    private static final String CLAIM_APPROVED = "APPROVED";
    private static final String CLAIM_REJECTED = "REJECTED";
    private static final String CLAIM_CLOSED = "CLOSED";
    private static final String SUBMISSION_PENDING = "PENDING";
    private static final String SUBMISSION_APPROVED = "APPROVED";
    private static final String SUBMISSION_RETURNED = "RETURNED";
    private static final String SUBMISSION_CLOSED = "CLOSED";
    private static final String FILTER_ALL = "ALL";
    private static final String FILTER_STANDALONE = "STANDALONE";
    private static final String FILTER_PROJECT = "PROJECT";

    private final CollabProjectMapper projectMapper;
    private final CollabProjectMemberMapper projectMemberMapper;
    private final CollabTaskMapper taskMapper;
    private final CollabTaskSubmissionMapper submissionMapper;
    private final CollabTaskClaimMapper claimMapper;
    private final CollabTaskEventMapper eventMapper;
    private final UserMapper userMapper;
    private final NotificationService notificationService;

    // ------------------------------------------------------------------ 查询入口

    @Override
    @Transactional(readOnly = true)
    public TaskViews.WorkspaceView getWorkspace(String actorId) {
        UserEntity actor = requireActor(actorId);
        LocalDateTime now = now();
        List<CollabProjectEntity> allProjects = projectMapper.selectList(
                new LambdaQueryWrapper<CollabProjectEntity>()
                        .orderByAsc(CollabProjectEntity::getDueAt)
                        .orderByDesc(CollabProjectEntity::getCreatedAt));
        Set<String> memberProjectIds = memberProjectIds(actor.getId());
        List<TaskViews.ProjectSummaryView> projects = allProjects.stream()
                .filter(p -> isManagedBy(actor, p)
                        || Objects.equals(actor.getOrganization(), p.getScope())
                        || memberProjectIds.contains(p.getId()))
                .sorted(Comparator
                        .comparing((CollabProjectEntity p) -> Boolean.TRUE.equals(p.getClosed()))
                        .thenComparing(CollabProjectEntity::getDueAt)
                        .thenComparing(CollabProjectEntity::getCreatedAt, Comparator.reverseOrder()))
                .map(p -> toProjectSummary(actor, p, memberProjectIds.contains(p.getId())))
                .collect(Collectors.toList());

        List<CollabTaskEntity> standalone = taskMapper.selectList(
                new LambdaQueryWrapper<CollabTaskEntity>()
                        .isNull(CollabTaskEntity::getProjectId)
                        .orderByAsc(CollabTaskEntity::getDueAt)
                        .orderByDesc(CollabTaskEntity::getCreatedAt))
                .stream()
                .filter(t -> canManageScope(actor, t.getScope()) || Objects.equals(actor.getId(), t.getAssigneeId()))
                .collect(Collectors.toList());
        Map<String, UserEntity> users = loadUsersMap(standalone.stream()
                .map(CollabTaskEntity::getAssigneeId).collect(Collectors.toSet()));
        List<TaskViews.TaskSummaryView> standaloneViews = standalone.stream()
                .map(t -> toTaskSummary(t, null, Collections.emptyMap(), users, now))
                .collect(Collectors.toList());
        return TaskViews.WorkspaceView.builder()
                .serverNow(now)
                .canViewStats(isTeacher(actor) || isLead(actor))
                .canCreateWork(isTeacher(actor) || isLead(actor))
                .projects(projects)
                .standaloneTasks(standaloneViews)
                .build();
    }

    @Override
    @Transactional(readOnly = true)
    public List<TaskViews.CandidateView> getCandidates(String actorId, String projectId) {
        UserEntity actor = requireActor(actorId);
        if (!(isTeacher(actor) || isLead(actor))) {
            throw new BusinessException(403, "仅管理员/教师或部门负责人可查看可指派成员");
        }
        List<UserEntity> users = userMapper.selectList(new LambdaQueryWrapper<UserEntity>().orderByAsc(UserEntity::getName));
        List<TaskViews.CandidateView> result = new ArrayList<>();
        if (!StringUtils.hasText(projectId)) {
            for (UserEntity user : users) {
                // 教师/管理员不能成为项目参与成员或任务执行人
                if (!isStudent(user)) {
                    continue;
                }
                if (!isTeacher(actor) && !Objects.equals(actor.getOrganization(), user.getOrganization())) {
                    continue;
                }
                result.add(TaskViews.CandidateView.builder()
                        .member(toMember(user))
                        .inProject(false)
                        .willJoinProject(false)
                        .build());
            }
            return result;
        }
        CollabProjectEntity project = requireProject(projectId.trim());
        requireProjectManager(actor, project);
        Set<String> memberIds = projectMemberIds(project.getId());
        for (UserEntity user : users) {
            // 仅允许选择当前项目内的学生成员，不允许跨项目/跨部门自动入项
            if (!isStudent(user) || !memberIds.contains(user.getId())) {
                continue;
            }
            if (DEPARTMENTS.contains(project.getScope())
                    && !Objects.equals(project.getScope(), user.getOrganization())) {
                continue;
            }
            result.add(TaskViews.CandidateView.builder()
                    .member(toMember(user))
                    .inProject(true)
                    .willJoinProject(false)
                    .build());
        }
        return result;
    }

    @Override
    @Transactional(readOnly = true)
    public TaskViews.ProjectDetailView getProject(String actorId, String projectId) {
        UserEntity actor = requireActor(actorId);
        CollabProjectEntity project = requireProject(projectId);
        return buildProjectDetail(actor, project, now());
    }

    @Override
    @Transactional(readOnly = true)
    public TaskViews.TaskDetailView getTask(String actorId, String taskId) {
        UserEntity actor = requireActor(actorId);
        return buildTaskDetail(actor, requireTask(taskId), now());
    }

    // ------------------------------------------------------------------ 创建：项目、子任务、独立任务

    @Override
    @Transactional
    public TaskViews.ProjectDetailView createProject(String actorId, TaskRequests.CreateProjectRequest request) {
        UserEntity actor = requireActor(actorId);
        if (!(isTeacher(actor) || isLead(actor))) {
            throw new BusinessException(403, "仅管理员/教师或部门负责人可创建项目");
        }
        String requestId = normalizeRequestId(request.getRequestId());
        if (requestId != null) {
            TaskViews.ProjectDetailView existing = replayExistingProject(actor, requestId);
            if (existing != null) {
                return existing;
            }
        }
        LocalDateTime now = now();
        String title = normalizeTitle(request.getTitle(), "项目名称");
        String goal = normalizeText(request.getGoal(), "项目目标", 1500, true);
        String deliverable = normalizeText(request.getDeliverable(), "交付要求", 1500, true);
        LocalDateTime dueAt = parseDateTime(request.getDueAt(), "项目截止时间");
        requireFuture(dueAt, now, "项目截止时间必须晚于当前时间");

        String requestedScope = trimToNull(request.getScope());
        String scope;
        if (isTeacher(actor)) {
            if (!StringUtils.hasText(requestedScope)) {
                throw new BusinessException(400, "请选择项目归属");
            }
            if (!PROJECT_SCOPES.contains(requestedScope)) {
                throw new BusinessException(400, "项目归属仅支持 IcePhone、WeRun 或 合作项目");
            }
            scope = requestedScope;
        } else {
            if (requestedScope != null && !Objects.equals(requestedScope, actor.getOrganization())) {
                throw new BusinessException(403, "部门负责人只能创建本部门项目");
            }
            scope = actor.getOrganization();
        }
        List<UserEntity> participants = validateParticipants(actor, scope, request.getParticipantIds());

        CollabProjectEntity project = CollabProjectEntity.builder()
                .title(title)
                .goal(goal)
                .deliverable(deliverable)
                .dueAt(dueAt)
                .scope(scope)
                .createdBy(actor.getId())
                .closed(false)
                .clientRequestId(requestId)
                .version(1)
                .createdAt(now)
                .updatedAt(now)
                .build();
        try {
            projectMapper.insert(project);
        } catch (DuplicateKeyException e) {
            // 并发重复提交：唯一索引兜底，回放先落库的项目
            TaskViews.ProjectDetailView existing = requestId == null ? null : replayExistingProject(actor, requestId);
            if (existing != null) {
                return existing;
            }
            throw e;
        }
        for (UserEntity participant : participants) {
            insertProjectMember(project.getId(), participant.getId(), actor.getId(), now);
        }
        notificationService.publishProjectAssigned(project.getId(), project.getVersion(),
                participants.stream().map(UserEntity::getId).toList());
        logEvent(null, project.getId(), "PROJECT_CREATED", actor.getId(), null, "OPEN",
                null, null, "创建项目", now);
        return buildProjectDetail(actor, project, now);
    }

    @Override
    @Transactional
    public TaskViews.TaskDetailView createProjectTask(String actorId, String projectId,
                                                       TaskRequests.CreateProjectTaskRequest request) {
        UserEntity actor = requireActor(actorId);
        CollabProjectEntity project = projectMapper.lockById(StringUtils.hasText(projectId) ? projectId.trim() : projectId);
        if (project == null) {
            throw new BusinessException(404, "项目不存在");
        }
        requireProjectManager(actor, project);
        String requestId = normalizeRequestId(request.getRequestId());
        if (requestId != null) {
            TaskViews.TaskDetailView existing = replayExistingTask(actor, requestId, project.getId());
            if (existing != null) {
                return existing;
            }
        }
        requireProjectOpen(project);
        LocalDateTime now = now();
        String title = normalizeTitle(request.getTitle(), "子任务名称");
        String goal = normalizeText(request.getGoal(), "子任务目标", 1500, true);
        String deliverable = normalizeText(request.getDeliverable(), "交付要求", 1500, true);
        LocalDateTime dueAt = parseDateTime(request.getDueAt(), "子任务截止时间");
        requireFuture(dueAt, now, "子任务截止时间必须晚于当前时间");

        String mode = normalizeAssignmentMode(request.getAssignmentMode());
        String assigneeId = null;
        String status;
        if (MODE_CLAIM.equals(mode)) {
            if (StringUtils.hasText(request.getAssigneeId())) {
                throw new BusinessException(400, "开放认领的子任务不能同时指定执行人");
            }
            status = UNASSIGNED;
        } else {
            assigneeId = requireId(request.getAssigneeId(), "请选择执行人");
            validateAssignee(actor, project, project.getScope(), assigneeId);
            status = TODO;
        }
        CollabTaskEntity task = CollabTaskEntity.builder()
                .projectId(project.getId())
                .scope(project.getScope())
                .title(title)
                .goal(goal)
                .deliverable(deliverable)
                .dueAt(dueAt)
                .assignmentMode(mode)
                .assigneeId(assigneeId)
                .requiredForClose(request.getRequiredForClose() == null || request.getRequiredForClose())
                .status(status)
                .createdBy(actor.getId())
                .clientRequestId(requestId)
                .version(1)
                .createdAt(now)
                .updatedAt(now)
                .build();
        try {
            taskMapper.insert(task);
        } catch (DuplicateKeyException e) {
            // 并发重复提交：唯一索引兜底，回放先落库的任务并校验所属项目一致
            TaskViews.TaskDetailView existing = requestId == null ? null : replayExistingTask(actor, requestId, project.getId());
            if (existing != null) {
                return existing;
            }
            throw e;
        }
        if (MODE_ASSIGN.equals(mode) && assigneeId != null) {
            notificationService.publishTaskEvent("TASK_ASSIGNED", task.getId(), task.getVersion(),
                    List.of(assigneeId));
        }
        logEvent(task.getId(), project.getId(), "TASK_CREATED", actor.getId(), null, status,
                null, assigneeId, MODE_CLAIM.equals(mode) ? "开放认领" : "直接指派", now);
        return buildTaskDetail(actor, task, now);
    }

    @Override
    @Transactional
    public TaskViews.TaskDetailView createStandaloneTask(String actorId, TaskRequests.CreateStandaloneTaskRequest request) {
        UserEntity actor = requireActor(actorId);
        if (!(isTeacher(actor) || isLead(actor))) {
            throw new BusinessException(403, "仅管理员/教师或部门负责人可创建任务");
        }
        String requestId = normalizeRequestId(request.getRequestId());
        if (requestId != null) {
            TaskViews.TaskDetailView existing = replayExistingTask(actor, requestId, null);
            if (existing != null) {
                return existing;
            }
        }
        LocalDateTime now = now();
        String title = normalizeTitle(request.getTitle(), "任务名称");
        String goal = normalizeText(request.getGoal(), "任务目标", 1500, true);
        String deliverable = normalizeText(request.getDeliverable(), "交付要求", 1500, true);
        LocalDateTime dueAt = parseDateTime(request.getDueAt(), "任务截止时间");
        requireFuture(dueAt, now, "任务截止时间必须晚于当前时间");

        String requestedScope = trimToNull(request.getScope());
        String scope;
        if (isTeacher(actor)) {
            if (!StringUtils.hasText(requestedScope)) {
                throw new BusinessException(400, "请选择任务归属部门");
            }
            if (!DEPARTMENTS.contains(requestedScope)) {
                throw new BusinessException(400, "独立任务归属仅支持 IcePhone 或 WeRun");
            }
            scope = requestedScope;
        } else {
            if (requestedScope != null && !Objects.equals(requestedScope, actor.getOrganization())) {
                throw new BusinessException(403, "部门负责人只能创建本部门任务");
            }
            scope = actor.getOrganization();
        }
        String assigneeId = requireId(request.getAssigneeId(), "请选择执行人");
        UserEntity assignee = validateAssignee(actor, null, scope, assigneeId);
        CollabTaskEntity task = CollabTaskEntity.builder()
                .projectId(null)
                .scope(scope)
                .title(title)
                .goal(goal)
                .deliverable(deliverable)
                .dueAt(dueAt)
                .assignmentMode(MODE_ASSIGN)
                .assigneeId(assignee.getId())
                .requiredForClose(false)
                .status(TODO)
                .createdBy(actor.getId())
                .clientRequestId(requestId)
                .version(1)
                .createdAt(now)
                .updatedAt(now)
                .build();
        try {
            taskMapper.insert(task);
        } catch (DuplicateKeyException e) {
            // 并发重复提交：唯一索引兜底，回放先落库的独立任务并校验未绑定项目
            TaskViews.TaskDetailView existing = requestId == null ? null : replayExistingTask(actor, requestId, null);
            if (existing != null) {
                return existing;
            }
            throw e;
        }
        notificationService.publishTaskEvent("TASK_ASSIGNED", task.getId(), task.getVersion(),
                List.of(assignee.getId()));
        logEvent(task.getId(), null, "TASK_CREATED", actor.getId(), null, TODO,
                null, assignee.getId(), "独立任务", now);
        return buildTaskDetail(actor, task, now);
    }

    // ------------------------------------------------------------------ 项目结项

    @Override
    @Transactional
    public TaskViews.ProjectDetailView closeProject(String actorId, String projectId, TaskRequests.CloseProjectRequest request) {
        UserEntity actor = requireActor(actorId);
        CollabProjectEntity project = projectMapper.lockById(projectId);
        if (project == null) {
            throw new BusinessException(404, "项目不存在");
        }
        requireProjectManager(actor, project);
        checkProjectVersion(project, request.getExpectedVersion());
        requireProjectOpen(project);
        LocalDateTime now = now();
        List<CollabTaskEntity> tasks = projectTasks(project.getId());
        List<String> blockers = closeBlockers(tasks);
        if (!blockers.isEmpty()) {
            throw new BusinessException(409, "暂不能结项：" + String.join("；", blockers));
        }
        project.setClosed(true);
        project.setClosedAt(now);
        project.setClosedBy(actor.getId());
        project.setVersion(project.getVersion() + 1);
        project.setUpdatedAt(now);
        projectMapper.updateById(project);

        for (CollabTaskEntity task : tasks) {
            if (CANCELED.equals(task.getStatus()) || DONE.equals(task.getStatus())) {
                continue;
            }
            if (Boolean.TRUE.equals(task.getRequiredForClose())) {
                // canClose 已保证不会到这里；保留防御式检查。
                throw new BusinessException(409, "必需子任务尚未完成，不能结项");
            }
            String previousStatus = task.getStatus();
            String cancelReason = "项目结项，未完成的选做子任务自动取消";
            task.setStatus(CANCELED);
            task.setCanceledAt(now);
            task.setCanceledBy(actor.getId());
            task.setCancelReason(cancelReason);
            task.setVersion(task.getVersion() + 1);
            task.setUpdatedAt(now);
            taskMapper.updateById(task);
            logEvent(task.getId(), project.getId(), "TASK_AUTO_CANCELED", actor.getId(), previousStatus, CANCELED,
                    null, null, cancelReason, now);
            closePendingSubmissions(task.getId(), actor.getId(), now, cancelReason);
            closePendingClaims(task, actor.getId(), now, "项目已结项，认领申请自动关闭", project.getId());
        }
        logEvent(null, project.getId(), "PROJECT_CLOSED", actor.getId(), "OPEN", "CLOSED",
                null, null, "确认结项", now);
        return buildProjectDetail(actor, project, now);
    }

    // ------------------------------------------------------------------ 执行与审核

    @Override
    @Transactional
    public TaskViews.TaskDetailView startTask(String actorId, String taskId, TaskRequests.VersionRequest request) {
        UserEntity actor = requireActor(actorId);
        LockedTask locked = lockTask(taskId);
        CollabTaskEntity task = locked.task();
        requireOpenProjectForTask(locked.project());
        checkTaskVersion(task, request.getExpectedVersion());
        if (!Objects.equals(actor.getId(), task.getAssigneeId())) {
            throw new BusinessException(403, "只有当前执行人可以开始任务");
        }
        if (!TODO.equals(task.getStatus())) {
            throw new BusinessException(409, "仅待执行的任务可以开始执行");
        }
        LocalDateTime now = now();
        task.setStatus(IN_PROGRESS);
        bumpTask(task, now);
        taskMapper.updateById(task);
        logEvent(task.getId(), task.getProjectId(), "TASK_STARTED", actor.getId(), TODO, IN_PROGRESS,
                null, null, null, now);
        return buildTaskDetail(actor, task, now);
    }

    @Override
    @Transactional
    public TaskViews.TaskDetailView submitTask(String actorId, String taskId, TaskRequests.SubmitRequest request) {
        UserEntity actor = requireActor(actorId);
        LockedTask locked = lockTask(taskId);
        CollabTaskEntity task = locked.task();
        requireOpenProjectForTask(locked.project());
        checkTaskVersion(task, request.getExpectedVersion());
        if (!Objects.equals(actor.getId(), task.getAssigneeId())) {
            throw new BusinessException(403, "只有当前执行人可以提交成果");
        }
        if (!(IN_PROGRESS.equals(task.getStatus()) || RETURNED.equals(task.getStatus()))) {
            throw new BusinessException(409, "仅进行中或已退回的任务可以提交成果");
        }
        String summary = normalizeText(request.getSummary(), "成果说明", 1500, false);
        String link = normalizeText(request.getLink(), "资料链接", 1500, false);
        if (summary == null && link == null) {
            throw new BusinessException(400, "请填写成果说明或资料链接");
        }
        LocalDateTime now = now();
        Integer maxRound = submissionMapper.selectList(new LambdaQueryWrapper<CollabTaskSubmissionEntity>()
                        .eq(CollabTaskSubmissionEntity::getTaskId, task.getId()))
                .stream().map(CollabTaskSubmissionEntity::getRoundNo).filter(Objects::nonNull)
                .max(Integer::compareTo).orElse(0);
        CollabTaskSubmissionEntity submission = CollabTaskSubmissionEntity.builder()
                .taskId(task.getId())
                .roundNo(maxRound + 1)
                .submitterId(actor.getId())
                .summary(summary)
                .link(link)
                .status(SUBMISSION_PENDING)
                .submittedAt(now)
                .build();
        submissionMapper.insert(submission);
        String previous = task.getStatus();
        task.setStatus(REVIEW);
        bumpTask(task, now);
        taskMapper.updateById(task);
        logEvent(task.getId(), task.getProjectId(), "TASK_SUBMITTED", actor.getId(), previous, REVIEW,
                String.valueOf(submission.getRoundNo()), null,
                summary != null ? summary : link, now);
        return buildTaskDetail(actor, task, now);
    }

    @Override
    @Transactional
    public TaskViews.TaskDetailView reviewTask(String actorId, String taskId, TaskRequests.ReviewRequest request) {
        UserEntity actor = requireActor(actorId);
        LockedTask locked = lockTask(taskId);
        CollabTaskEntity task = locked.task();
        requireOpenProjectForTask(locked.project());
        checkTaskVersion(task, request.getExpectedVersion());
        requireTaskManager(actor, task);
        if (!REVIEW.equals(task.getStatus())) {
            throw new BusinessException(409, "仅待审核的任务可以审核");
        }
        String decision = trimToNull(request.getDecision());
        if (decision == null) {
            throw new BusinessException(400, "请选择审核结果");
        }
        decision = decision.toUpperCase(Locale.ROOT);
        if (!"APPROVE".equals(decision) && !"RETURN".equals(decision)) {
            throw new BusinessException(400, "审核结果仅支持 APPROVE 或 RETURN");
        }
        String comment = normalizeText(request.getComment(), "审核意见", 1500, "RETURN".equals(decision));
        CollabTaskSubmissionEntity submission = latestSubmissionEntity(taskId);
        if (submission == null || !SUBMISSION_PENDING.equals(submission.getStatus())) {
            throw new BusinessException(409, "当前没有可审核的成果提交，请刷新后重试");
        }
        LocalDateTime now = now();
        if ("APPROVE".equals(decision)) {
            submission.setStatus(SUBMISSION_APPROVED);
            submission.setReviewerId(actor.getId());
            submission.setReviewComment(comment);
            submission.setReviewedAt(now);
            submission.setCompletedAt(now);
            submissionMapper.updateById(submission);
            task.setStatus(DONE);
            task.setCompletedAt(now);
            bumpTask(task, now);
            taskMapper.updateById(task);
            logEvent(task.getId(), task.getProjectId(), "TASK_APPROVED", actor.getId(), REVIEW, DONE,
                    null, null, comment, now);
        } else {
            submission.setStatus(SUBMISSION_RETURNED);
            submission.setReviewerId(actor.getId());
            submission.setReviewComment(comment);
            submission.setReviewedAt(now);
            submission.setCompletedAt(null);
            submissionMapper.updateById(submission);
            task.setStatus(RETURNED);
            bumpTask(task, now);
            taskMapper.updateById(task);
            if (task.getAssigneeId() != null) {
                notificationService.publishTaskEvent("TASK_RETURNED", task.getId(), task.getVersion(),
                        List.of(task.getAssigneeId()));
            }
            logEvent(task.getId(), task.getProjectId(), "TASK_RETURNED", actor.getId(), REVIEW, RETURNED,
                    null, null, comment, now);
        }
        return buildTaskDetail(actor, task, now);
    }

    // ------------------------------------------------------------------ 管理者调整

    @Override
    @Transactional
    public TaskViews.TaskDetailView delayTask(String actorId, String taskId, TaskRequests.DelayRequest request) {
        UserEntity actor = requireActor(actorId);
        LockedTask locked = lockTask(taskId);
        CollabTaskEntity task = locked.task();
        requireOpenProjectForTask(locked.project());
        checkTaskVersion(task, request.getExpectedVersion());
        requireTaskManager(actor, task);
        requireActive(task);
        String reason = normalizeText(request.getReason(), "延期原因", 1500, true);
        LocalDateTime now = now();
        LocalDateTime newDue = parseDateTime(request.getDueAt(), "新的截止时间");
        requireFuture(newDue, now, "新的截止时间必须晚于当前时间");
        if (!newDue.isAfter(task.getDueAt())) {
            throw new BusinessException(400, "新的截止时间必须晚于原截止时间");
        }
        String oldDue = task.getDueAt().toString();
        task.setDueAt(newDue);
        bumpTask(task, now);
        taskMapper.updateById(task);
        if (task.getAssigneeId() != null) {
            notificationService.publishTaskEvent("TASK_DELAYED", task.getId(), task.getVersion(),
                    List.of(task.getAssigneeId()));
        }
        logEvent(task.getId(), task.getProjectId(), "TASK_DELAYED", actor.getId(), null, null,
                oldDue, newDue.toString(), reason, now);
        return buildTaskDetail(actor, task, now);
    }

    @Override
    @Transactional
    public TaskViews.TaskDetailView transferTask(String actorId, String taskId, TaskRequests.TransferRequest request) {
        UserEntity actor = requireActor(actorId);
        LockedTask locked = lockTask(taskId);
        CollabTaskEntity task = locked.task();
        requireOpenProjectForTask(locked.project());
        checkTaskVersion(task, request.getExpectedVersion());
        requireTaskManager(actor, task);
        requireActive(task);
        if (!StringUtils.hasText(task.getAssigneeId())) {
            throw new BusinessException(409, "待分派的任务不能转派，请通过指派或认领审批确定执行人");
        }
        String reason = normalizeText(request.getReason(), "转派原因", 1500, true);
        String newAssigneeId = requireId(request.getAssigneeId(), "请选择新执行人");
        if (Objects.equals(newAssigneeId, task.getAssigneeId())) {
            throw new BusinessException(400, "新执行人不能与当前执行人相同");
        }
        UserEntity newAssignee = validateAssignee(actor, locked.project(), task.getScope(), newAssigneeId);
        LocalDateTime now = now();
        String previousStatus = task.getStatus();
        String oldAssignee = task.getAssigneeId();
        task.setAssigneeId(newAssignee.getId());
        task.setStatus(TODO);
        task.setCompletedAt(null);
        bumpTask(task, now);
        taskMapper.updateById(task);
        notificationService.publishTaskEvent("TASK_REASSIGNED", task.getId(), task.getVersion(),
                List.of(newAssignee.getId()));
        closePendingSubmissions(task.getId(), actor.getId(), now, "任务已转派，原待审提交自动关闭");
        logEvent(task.getId(), task.getProjectId(), "TASK_TRANSFERRED", actor.getId(), previousStatus, TODO,
                oldAssignee, newAssignee.getId(), reason, now);
        return buildTaskDetail(actor, task, now);
    }

    @Override
    @Transactional
    public TaskViews.TaskDetailView cancelTask(String actorId, String taskId, TaskRequests.ReasonRequest request) {
        UserEntity actor = requireActor(actorId);
        LockedTask locked = lockTask(taskId);
        CollabTaskEntity task = locked.task();
        requireOpenProjectForTask(locked.project());
        checkTaskVersion(task, request.getExpectedVersion());
        requireTaskManager(actor, task);
        requireActive(task);
        String reason = normalizeText(request.getReason(), "取消原因", 1500, true);
        LocalDateTime now = now();
        String previous = task.getStatus();
        task.setStatus(CANCELED);
        task.setCanceledAt(now);
        task.setCanceledBy(actor.getId());
        task.setCancelReason(reason);
        bumpTask(task, now);
        taskMapper.updateById(task);
        if (task.getAssigneeId() != null) {
            notificationService.publishTaskEvent("TASK_CANCELED", task.getId(), task.getVersion(),
                    List.of(task.getAssigneeId()));
        }
        closePendingSubmissions(task.getId(), actor.getId(), now, "任务已取消，待审提交自动关闭");
        closePendingClaims(task, actor.getId(), now, "任务已取消，认领申请自动关闭", task.getProjectId());
        logEvent(task.getId(), task.getProjectId(), "TASK_CANCELED", actor.getId(), previous, CANCELED,
                null, null, reason, now);
        return buildTaskDetail(actor, task, now);
    }

    @Override
    @Transactional
    public TaskViews.TaskDetailView reopenTask(String actorId, String taskId, TaskRequests.ReasonRequest request) {
        UserEntity actor = requireActor(actorId);
        LockedTask locked = lockTask(taskId);
        CollabTaskEntity task = locked.task();
        requireOpenProjectForTask(locked.project());
        checkTaskVersion(task, request.getExpectedVersion());
        requireTaskManager(actor, task);
        if (locked.project() == null || task.getProjectId() == null) {
            throw new BusinessException(409, "只有项目子任务可以重开");
        }
        if (!DONE.equals(task.getStatus())) {
            throw new BusinessException(409, "仅已完成的项目子任务可以重开");
        }
        if (!StringUtils.hasText(task.getAssigneeId())) {
            throw new BusinessException(409, "原子任务没有可用的执行人，无法重开");
        }
        UserEntity assignee = userMapper.selectById(task.getAssigneeId());
        if (assignee == null || !isProjectMember(task.getProjectId(), assignee.getId())) {
            throw new BusinessException(409, "原执行人已不在项目中，请先调整执行成员后再重开");
        }
        String reason = normalizeText(request.getReason(), "重开原因", 1500, true);
        LocalDateTime now = now();
        task.setStatus(TODO);
        task.setCompletedAt(null);
        bumpTask(task, now);
        taskMapper.updateById(task);
        taskMapper.update(null, new LambdaUpdateWrapper<CollabTaskEntity>()
                .eq(CollabTaskEntity::getId, task.getId())
                .set(CollabTaskEntity::getCompletedAt, null));
        logEvent(task.getId(), task.getProjectId(), "TASK_REOPENED", actor.getId(), DONE, TODO,
                null, null, reason, now);
        return buildTaskDetail(actor, task, now);
    }

    @Override
    @Transactional
    public TaskViews.TaskDetailView changeRequirement(String actorId, String taskId, TaskRequests.ReasonRequest request) {
        UserEntity actor = requireActor(actorId);
        LockedTask locked = lockTask(taskId);
        CollabTaskEntity task = locked.task();
        requireOpenProjectForTask(locked.project());
        checkTaskVersion(task, request.getExpectedVersion());
        requireTaskManager(actor, task);
        if (task.getProjectId() == null) {
            throw new BusinessException(409, "独立任务不参与结项要求调整");
        }
        if (!CANCELED.equals(task.getStatus())) {
            throw new BusinessException(409, "仅已取消的子任务可以调整结项要求");
        }
        if (!Boolean.TRUE.equals(task.getRequiredForClose())) {
            throw new BusinessException(409, "该子任务已经是选做项");
        }
        String reason = normalizeText(request.getReason(), "调整结项要求原因", 1500, true);
        LocalDateTime now = now();
        task.setRequiredForClose(false);
        bumpTask(task, now);
        taskMapper.updateById(task);
        logEvent(task.getId(), task.getProjectId(), "TASK_REQUIREMENT_CHANGED", actor.getId(), CANCELED, CANCELED,
                "REQUIRED", "OPTIONAL", reason, now);
        return buildTaskDetail(actor, task, now);
    }

    // ------------------------------------------------------------------ 认领

    @Override
    @Transactional
    public TaskViews.TaskDetailView applyClaim(String actorId, String taskId, TaskRequests.ClaimApplyRequest request) {
        UserEntity actor = requireActor(actorId);
        LockedTask locked = lockTask(taskId);
        CollabTaskEntity task = locked.task();
        CollabProjectEntity project = locked.project();
        if (project == null) {
            throw new BusinessException(409, "独立任务不支持认领");
        }
        requireProjectOpen(project);
        if (!canApplyClaim(actor, task, project, null)) {
            if (isManagedBy(actor, project)) {
                throw new BusinessException(403, "管理者请通过直接指派或审批认领处理");
            }
            if (!isProjectMember(project.getId(), actor.getId())) {
                throw new BusinessException(403, "只有项目参与成员可以申请认领");
            }
            throw new BusinessException(409, "该子任务已分派或已不开放认领");
        }
        String statement = normalizeText(request.getStatement(), "认领说明", 1500, false);
        LocalDateTime now = now();
        CollabTaskClaimEntity claim = CollabTaskClaimEntity.builder()
                .taskId(task.getId())
                .applicantId(actor.getId())
                .status(CLAIM_PENDING)
                .statement(statement)
                .appliedAt(now)
                .build();
        claimMapper.insert(claim);
        bumpTask(task, now);
        taskMapper.updateById(task);
        logEvent(task.getId(), task.getProjectId(), "CLAIM_APPLIED", actor.getId(), null, CLAIM_PENDING,
                null, actor.getId(), statement, now);
        return buildTaskDetail(actor, task, now);
    }

    @Override
    @Transactional
    public TaskViews.TaskDetailView approveClaim(String actorId, String taskId, String claimId,
                                                TaskRequests.ClaimDecisionRequest request) {
        UserEntity actor = requireActor(actorId);
        LockedTask locked = lockTask(taskId);
        CollabTaskEntity task = locked.task();
        CollabProjectEntity project = locked.project();
        requireOpenProjectForTask(project);
        checkTaskVersion(task, request.getExpectedVersion());
        if (project == null) {
            throw new BusinessException(409, "独立任务不支持认领审批");
        }
        CollabTaskClaimEntity claim = requireClaim(task, claimId);
        if (!canManageClaimDecision(actor, task, project, claim)) {
            if (isManagedBy(actor, project)) {
                throw new BusinessException(403, "部门负责人只能审批本部门项目成员提交的认领申请");
            }
            throw new BusinessException(403, "无权审批该认领申请");
        }
        if (!CLAIM_PENDING.equals(claim.getStatus()) || !UNASSIGNED.equals(task.getStatus())
                || !MODE_CLAIM.equals(task.getAssignmentMode()) || !Objects.equals(claim.getTaskId(), task.getId())) {
            throw new BusinessException(409, "该子任务已分派或该申请不可审批，请刷新后重试");
        }
        String reason = normalizeText(request.getReason(), "审批说明", 1500, false);
        LocalDateTime now = now();
        claim.setStatus(CLAIM_APPROVED);
        claim.setDecidedBy(actor.getId());
        claim.setDecidedAt(now);
        claim.setDecisionReason(reason);
        claimMapper.updateById(claim);
        task.setAssigneeId(claim.getApplicantId());
        task.setStatus(TODO);
        bumpTask(task, now);
        taskMapper.updateById(task);
        notificationService.publishTaskEvent("TASK_ASSIGNED", task.getId(), task.getVersion(),
                List.of(claim.getApplicantId()));
        logEvent(task.getId(), task.getProjectId(), "CLAIM_APPROVED", actor.getId(), CLAIM_PENDING, CLAIM_APPROVED,
                claim.getApplicantId(), claim.getApplicantId(), reason, now);
        logEvent(task.getId(), task.getProjectId(), "TASK_ASSIGNED", actor.getId(), UNASSIGNED, TODO,
                null, claim.getApplicantId(), "认领申请通过", now);
        List<CollabTaskClaimEntity> others = claimMapper.selectList(new LambdaQueryWrapper<CollabTaskClaimEntity>()
                .eq(CollabTaskClaimEntity::getTaskId, task.getId())
                .ne(CollabTaskClaimEntity::getId, claim.getId())
                .eq(CollabTaskClaimEntity::getStatus, CLAIM_PENDING));
        for (CollabTaskClaimEntity other : others) {
            other.setStatus(CLAIM_CLOSED);
            other.setDecidedBy(actor.getId());
            other.setDecidedAt(now);
            other.setDecisionReason("该子任务已分派给其他申请人");
            claimMapper.updateById(other);
            logEvent(task.getId(), task.getProjectId(), "CLAIM_CLOSED", actor.getId(), CLAIM_PENDING, CLAIM_CLOSED,
                    other.getApplicantId(), other.getApplicantId(), other.getDecisionReason(), now);
        }
        return buildTaskDetail(actor, task, now);
    }

    @Override
    @Transactional
    public TaskViews.TaskDetailView rejectClaim(String actorId, String taskId, String claimId,
                                               TaskRequests.ClaimDecisionRequest request) {
        UserEntity actor = requireActor(actorId);
        LockedTask locked = lockTask(taskId);
        CollabTaskEntity task = locked.task();
        CollabProjectEntity project = locked.project();
        requireOpenProjectForTask(project);
        checkTaskVersion(task, request.getExpectedVersion());
        if (project == null) {
            throw new BusinessException(409, "独立任务不支持认领审批");
        }
        CollabTaskClaimEntity claim = requireClaim(task, claimId);
        if (!canManageClaimDecision(actor, task, project, claim)) {
            if (isManagedBy(actor, project)) {
                throw new BusinessException(403, "部门负责人只能审批本部门项目成员提交的认领申请");
            }
            throw new BusinessException(403, "无权审批该认领申请");
        }
        if (!CLAIM_PENDING.equals(claim.getStatus()) || !UNASSIGNED.equals(task.getStatus())
                || !MODE_CLAIM.equals(task.getAssignmentMode())) {
            throw new BusinessException(409, "该子任务已分派或该申请不可审批，请刷新后重试");
        }
        String reason = normalizeText(request.getReason(), "拒绝原因", 1500, true);
        LocalDateTime now = now();
        claim.setStatus(CLAIM_REJECTED);
        claim.setDecidedBy(actor.getId());
        claim.setDecidedAt(now);
        claim.setDecisionReason(reason);
        claimMapper.updateById(claim);
        bumpTask(task, now);
        taskMapper.updateById(task);
        logEvent(task.getId(), task.getProjectId(), "CLAIM_REJECTED", actor.getId(), CLAIM_PENDING, CLAIM_REJECTED,
                claim.getApplicantId(), claim.getApplicantId(), reason, now);
        return buildTaskDetail(actor, task, now);
    }

    // ------------------------------------------------------------------ 统计

    @Override
    @Transactional(readOnly = true)
    public TaskViews.StatisticsView getStatistics(String actorId, String department, String taskFilter,
                                                  String projectId, String from, String to) {
        UserEntity actor = requireActor(actorId);
        if (!(isTeacher(actor) || isLead(actor))) {
            throw new BusinessException(403, "仅管理员/教师或部门负责人可查看任务统计");
        }
        String dept = trimToNull(department);
        if (isTeacher(actor)) {
            if (dept == null) {
                throw new BusinessException(400, "请选择要统计的部门");
            }
        } else {
            if (dept != null && !Objects.equals(dept, actor.getOrganization())) {
                throw new BusinessException(403, "部门负责人只能查看本部门任务统计");
            }
            dept = actor.getOrganization();
        }
        if (!PROJECT_SCOPES.contains(dept)) {
            throw new BusinessException(400, "统计部门仅支持 IcePhone、WeRun 或 合作项目");
        }
        String filter = trimToNull(taskFilter);
        filter = filter == null ? FILTER_ALL : filter.toUpperCase(Locale.ROOT);
        if (!Set.of(FILTER_ALL, FILTER_STANDALONE, FILTER_PROJECT).contains(filter)) {
            throw new BusinessException(400, "任务范围仅支持 ALL、STANDALONE 或 PROJECT");
        }
        CollabProjectEntity selectedProject = null;
        if (FILTER_PROJECT.equals(filter)) {
            if (!StringUtils.hasText(projectId)) {
                throw new BusinessException(400, "按项目统计时必须选择项目");
            }
            selectedProject = requireProject(projectId.trim());
            if (!Objects.equals(dept, selectedProject.getScope())) {
                throw new BusinessException(400, "所选项目不属于当前统计部门");
            }
        }
        LocalDateTime now = now();
        LocalDate monthStart = now.toLocalDate().withDayOfMonth(1);
        LocalDateTime rangeStart = StringUtils.hasText(from)
                ? parseStatBoundary(from, "统计开始时间") : monthStart.atStartOfDay();
        LocalDateTime rangeEnd = StringUtils.hasText(to)
                ? parseStatBoundary(to, "统计结束时间") : monthStart.plusMonths(1).atStartOfDay();
        if (!rangeStart.isBefore(rangeEnd)) {
            throw new BusinessException(400, "统计开始时间必须早于结束时间");
        }

        LambdaQueryWrapper<CollabTaskEntity> query = new LambdaQueryWrapper<CollabTaskEntity>()
                .eq(CollabTaskEntity::getScope, dept)
                .ge(CollabTaskEntity::getDueAt, rangeStart)
                .lt(CollabTaskEntity::getDueAt, rangeEnd)
                .orderByAsc(CollabTaskEntity::getDueAt)
                .orderByAsc(CollabTaskEntity::getCreatedAt);
        if (FILTER_STANDALONE.equals(filter)) {
            query.isNull(CollabTaskEntity::getProjectId);
        } else if (FILTER_PROJECT.equals(filter)) {
            query.eq(CollabTaskEntity::getProjectId, selectedProject.getId());
        }
        List<CollabTaskEntity> raw = taskMapper.selectList(query);
        int canceledCount = (int) raw.stream().filter(t -> CANCELED.equals(t.getStatus())).count();
        List<CollabTaskEntity> valid = raw.stream().filter(t -> !CANCELED.equals(t.getStatus()))
                .collect(Collectors.toList());
        valid.sort(Comparator
                .comparing((CollabTaskEntity t) -> !isCurrentOverdue(t, now))
                .thenComparing(CollabTaskEntity::getDueAt)
                .thenComparing(CollabTaskEntity::getCreatedAt));

        Map<String, String> projectTitles = new LinkedHashMap<>();
        Set<String> projectIds = valid.stream().map(CollabTaskEntity::getProjectId).filter(Objects::nonNull)
                .collect(Collectors.toSet());
        if (!projectIds.isEmpty()) {
            for (CollabProjectEntity p : projectMapper.selectBatchIds(projectIds)) {
                projectTitles.put(p.getId(), p.getTitle());
            }
        }
        Map<String, UserEntity> users = loadUsersMap(valid.stream()
                .map(CollabTaskEntity::getAssigneeId).collect(Collectors.toSet()));
        List<TaskViews.TaskSummaryView> items = valid.stream()
                .map(t -> toTaskSummary(t, t.getProjectId() == null ? null : projectTitles.get(t.getProjectId()),
                        Collections.emptyMap(), users, now))
                .collect(Collectors.toList());

        int unassigned = 0;
        int todo = 0;
        int inProgress = 0;
        int review = 0;
        int done = 0;
        int currentOverdue = 0;
        int overdueDone = 0;
        for (CollabTaskEntity t : valid) {
            switch (t.getStatus()) {
                case UNASSIGNED -> unassigned++;
                case TODO -> todo++;
                case IN_PROGRESS, RETURNED -> inProgress++;
                case REVIEW -> review++;
                case DONE -> {
                    done++;
                    if (isOverdueDone(t)) {
                        overdueDone++;
                    }
                }
                default -> { }
            }
            if (isCurrentOverdue(t, now)) {
                currentOverdue++;
            }
        }
        int validCount = valid.size();
        Double completionRate = validCount == 0 ? null : round4(done / (double) validCount);
        return TaskViews.StatisticsView.builder()
                .department(dept)
                .taskFilter(filter)
                .projectId(selectedProject == null ? null : selectedProject.getId())
                .projectTitle(selectedProject == null ? null : selectedProject.getTitle())
                .from(rangeStart)
                .to(rangeEnd)
                .generatedAt(now)
                .validCount(validCount)
                .canceledCount(canceledCount)
                .unassignedCount(unassigned)
                .todoCount(todo)
                .inProgressCount(inProgress)
                .reviewCount(review)
                .doneCount(done)
                .currentOverdueCount(currentOverdue)
                .overdueDoneCount(overdueDone)
                .completionRate(completionRate)
                .items(items)
                .build();
    }

    // ------------------------------------------------------------------ 视图组装

    private TaskViews.ProjectDetailView buildProjectDetail(UserEntity actor, CollabProjectEntity project, LocalDateTime now) {
        if (!canViewProject(actor, project)) {
            throw new BusinessException(403, "无权查看该项目");
        }
        boolean manager = isManagedBy(actor, project);
        boolean participant = isProjectMember(project.getId(), actor.getId());
        boolean summaryOnly = !manager && !participant;
        TaskViews.ProjectDetailView.ProjectDetailViewBuilder builder = TaskViews.ProjectDetailView.builder()
                .id(project.getId())
                .title(project.getTitle())
                .scope(project.getScope())
                .status(Boolean.TRUE.equals(project.getClosed()) ? "CLOSED" : "OPEN")
                .closed(Boolean.TRUE.equals(project.getClosed()))
                .closedAt(project.getClosedAt())
                .dueAt(project.getDueAt())
                .goal(project.getGoal())
                .deliverable(project.getDeliverable())
                .createdBy(member(project.getCreatedBy()))
                .createdAt(project.getCreatedAt())
                .updatedAt(project.getUpdatedAt())
                .version(project.getVersion())
                .canManage(manager)
                .isParticipant(participant)
                .summaryOnly(summaryOnly);
        if (summaryOnly) {
            return builder.participants(Collections.emptyList()).tasks(Collections.emptyList()).progress(null)
                    .canClose(false).closeBlockers(Collections.emptyList()).allowedActions(Collections.emptyList())
                    .events(Collections.emptyList()).build();
        }
        List<CollabProjectMemberEntity> memberRows = projectMemberMapper.selectList(
                new LambdaQueryWrapper<CollabProjectMemberEntity>()
                        .eq(CollabProjectMemberEntity::getProjectId, project.getId())
                        .orderByAsc(CollabProjectMemberEntity::getCreatedAt)
                        .orderByAsc(CollabProjectMemberEntity::getUserId));
        List<CollabTaskEntity> allTasks = projectTasks(project.getId());
        List<CollabTaskEntity> visibleTasks;
        if (manager) {
            visibleTasks = allTasks;
        } else {
            visibleTasks = allTasks.stream()
                    .filter(t -> Objects.equals(actor.getId(), t.getAssigneeId())
                            || (!Boolean.TRUE.equals(project.getClosed()) && UNASSIGNED.equals(t.getStatus())
                            && MODE_CLAIM.equals(t.getAssignmentMode())))
                    .collect(Collectors.toList());
        }
        List<CollabTaskEventEntity> eventRows = manager
                ? eventMapper.selectList(new LambdaQueryWrapper<CollabTaskEventEntity>()
                .eq(CollabTaskEventEntity::getProjectId, project.getId())
                .orderByAsc(CollabTaskEventEntity::getCreatedAt)
                .orderByAsc(CollabTaskEventEntity::getId))
                : Collections.emptyList();
        Set<String> userIds = new HashSet<>();
        memberRows.forEach(m -> userIds.add(m.getUserId()));
        visibleTasks.forEach(t -> userIds.add(t.getAssigneeId()));
        eventRows.forEach(e -> userIds.add(e.getActorId()));
        Map<String, UserEntity> users = loadUsersMap(userIds);
        List<TaskViews.MemberView> participants = memberRows.stream()
                .map(m -> member(m.getUserId(), users))
                .collect(Collectors.toList());
        Map<String, String> myClaimStatuses = new LinkedHashMap<>();
        if (!visibleTasks.isEmpty()) {
            for (CollabTaskClaimEntity claim : claimMapper.selectList(new LambdaQueryWrapper<CollabTaskClaimEntity>()
                    .eq(CollabTaskClaimEntity::getApplicantId, actor.getId())
                    .in(CollabTaskClaimEntity::getTaskId,
                            visibleTasks.stream().map(CollabTaskEntity::getId).collect(Collectors.toList())))) {
                myClaimStatuses.put(claim.getTaskId(), claim.getStatus());
            }
        }
        List<TaskViews.TaskSummaryView> taskViews = visibleTasks.stream()
                .map(t -> toTaskSummary(t, project.getTitle(), myClaimStatuses, users, now))
                .collect(Collectors.toList());
        List<CollabTaskEntity> progressTasks = manager ? allTasks : allTasks.stream()
                .filter(t -> Objects.equals(actor.getId(), t.getAssigneeId())).collect(Collectors.toList());
        int valid = (int) progressTasks.stream().filter(t -> !CANCELED.equals(t.getStatus())).count();
        int done = (int) progressTasks.stream().filter(t -> DONE.equals(t.getStatus())).count();
        TaskViews.ProgressView progress = TaskViews.ProgressView.builder()
                .validCount(valid).doneCount(done).rate(valid == 0 ? null : round4(done / (double) valid)).build();
        List<String> blockers = manager && !Boolean.TRUE.equals(project.getClosed())
                ? closeBlockers(allTasks) : Collections.emptyList();
        boolean canClose = manager && !Boolean.TRUE.equals(project.getClosed()) && blockers.isEmpty();
        List<String> allowed = new ArrayList<>();
        if (manager && !Boolean.TRUE.equals(project.getClosed())) {
            allowed.add("ADD_TASK");
            if (canClose) {
                allowed.add("CLOSE_PROJECT");
            }
        }
        List<TaskViews.EventView> events = events(eventRows, users);
        return builder.participants(participants).tasks(taskViews).progress(progress)
                .canClose(canClose).closeBlockers(blockers).allowedActions(allowed).events(events).build();
    }

    private TaskViews.TaskDetailView buildTaskDetail(UserEntity actor, CollabTaskEntity task, LocalDateTime now) {
        CollabProjectEntity project = task.getProjectId() == null ? null : projectMapper.selectById(task.getProjectId());
        boolean manager = isManagedBy(actor, project, task.getScope());
        boolean assignee = Objects.equals(actor.getId(), task.getAssigneeId());
        boolean projectClosed = project != null && Boolean.TRUE.equals(project.getClosed());
        boolean openClaim = project != null && !projectClosed && MODE_CLAIM.equals(task.getAssignmentMode())
                && UNASSIGNED.equals(task.getStatus()) && task.getAssigneeId() == null;
        boolean claimAreaVisible = openClaim && !manager && isProjectMember(task.getProjectId(), actor.getId());
        List<CollabTaskClaimEntity> allClaims = claimMapper.selectList(new LambdaQueryWrapper<CollabTaskClaimEntity>()
                .eq(CollabTaskClaimEntity::getTaskId, task.getId())
                .orderByAsc(CollabTaskClaimEntity::getAppliedAt)
                .orderByAsc(CollabTaskClaimEntity::getId));
        CollabTaskClaimEntity myClaimEntity = null;
        for (CollabTaskClaimEntity c : allClaims) {
            if (Objects.equals(c.getApplicantId(), actor.getId())) {
                myClaimEntity = c;
                break;
            }
        }
        // 允许曾申请认领的成员继续查看自己的拒绝/关闭原因，但不暴露新执行人、任务进度或他人成果
        if (!manager && !assignee && !claimAreaVisible && myClaimEntity == null) {
            throw new BusinessException(403, "无权查看该任务");
        }
        if (!manager && !assignee && !claimAreaVisible) {
            Map<String, UserEntity> claimUsers = loadUsersMap(List.of(
                    myClaimEntity.getApplicantId(),
                    myClaimEntity.getDecidedBy() == null ? "" : myClaimEntity.getDecidedBy()));
            TaskViews.ClaimView myClaim = toClaimView(myClaimEntity, claimUsers, false);
            return TaskViews.TaskDetailView.builder()
                    .id(task.getId())
                    .title(task.getTitle())
                    .projectId(task.getProjectId())
                    .projectTitle(project == null ? null : project.getTitle())
                    .scope(task.getScope())
                    .status(UNASSIGNED)
                    .assignmentMode(task.getAssignmentMode())
                    .requiredForClose(Boolean.TRUE.equals(task.getRequiredForClose()))
                    .version(task.getVersion())
                    .projectClosed(projectClosed)
                    .currentOverdue(false)
                    .overdueDone(false)
                    .viewerRole("APPLICANT")
                    .allowedActions(Collections.emptyList())
                    .canApplyClaim(false)
                    .canDecideClaims(false)
                    .myClaim(myClaim)
                    .claims(List.of(myClaim))
                    .submissions(Collections.emptyList())
                    .events(Collections.emptyList())
                    .build();
        }
        boolean canViewSubmissions = manager || assignee;
        List<CollabTaskSubmissionEntity> submissionRows = canViewSubmissions
                ? submissionMapper.selectList(new LambdaQueryWrapper<CollabTaskSubmissionEntity>()
                        .eq(CollabTaskSubmissionEntity::getTaskId, task.getId())
                        .orderByAsc(CollabTaskSubmissionEntity::getRoundNo))
                : Collections.emptyList();
        List<CollabTaskEventEntity> eventRows = manager
                ? eventMapper.selectList(new LambdaQueryWrapper<CollabTaskEventEntity>()
                        .eq(CollabTaskEventEntity::getTaskId, task.getId())
                        .orderByAsc(CollabTaskEventEntity::getCreatedAt)
                        .orderByAsc(CollabTaskEventEntity::getId))
                : Collections.emptyList();
        Set<String> userIds = new HashSet<>();
        userIds.add(task.getAssigneeId());
        userIds.add(task.getCreatedBy());
        for (CollabTaskClaimEntity c : allClaims) {
            if (manager || Objects.equals(c.getApplicantId(), actor.getId())) {
                userIds.add(c.getApplicantId());
                userIds.add(c.getDecidedBy());
            }
        }
        for (CollabTaskSubmissionEntity s : submissionRows) {
            userIds.add(s.getSubmitterId());
            userIds.add(s.getReviewerId());
        }
        eventRows.forEach(e -> userIds.add(e.getActorId()));
        Map<String, UserEntity> users = loadUsersMap(userIds);

        List<TaskViews.ClaimView> claimViews = new ArrayList<>();
        boolean hasDecidable = false;
        for (CollabTaskClaimEntity c : allClaims) {
            if (!manager && !Objects.equals(c.getApplicantId(), actor.getId())) {
                continue;
            }
            boolean canDecide = manager && !projectClosed && openClaim
                    && canManageClaimDecision(actor, task, project, c, users);
            if (canDecide) {
                hasDecidable = true;
            }
            claimViews.add(toClaimView(c, users, canDecide));
        }
        List<TaskViews.SubmissionView> submissions = submissionRows.stream()
                .map(s -> toSubmissionView(s, users))
                .collect(Collectors.toList());
        boolean showsCurrentSubmission = canViewSubmissions
                && (REVIEW.equals(task.getStatus()) || RETURNED.equals(task.getStatus())
                || DONE.equals(task.getStatus()));
        TaskViews.SubmissionView latest = showsCurrentSubmission && !submissions.isEmpty()
                ? submissions.get(submissions.size() - 1) : null;
        boolean canApply = !manager && canApplyClaim(actor, task, project, myClaimEntity);
        List<String> allowed = new ArrayList<>();
        if (!projectClosed) {
            if (assignee) {
                if (TODO.equals(task.getStatus())) {
                    allowed.add("START");
                }
                if (IN_PROGRESS.equals(task.getStatus()) || RETURNED.equals(task.getStatus())) {
                    allowed.add("SUBMIT");
                }
            }
            if (manager) {
                if (REVIEW.equals(task.getStatus())) {
                    allowed.add("REVIEW");
                }
                if (isActive(task)) {
                    allowed.add("DELAY");
                    if (StringUtils.hasText(task.getAssigneeId())) {
                        allowed.add("TRANSFER");
                    }
                    allowed.add("CANCEL");
                }
                if (project != null && DONE.equals(task.getStatus())) {
                    allowed.add("REOPEN");
                }
                if (project != null && CANCELED.equals(task.getStatus())
                        && Boolean.TRUE.equals(task.getRequiredForClose())) {
                    allowed.add("CHANGE_REQUIREMENT");
                }
            }
        }
        List<TaskViews.EventView> events = events(eventRows, users);
        return TaskViews.TaskDetailView.builder()
                .id(task.getId())
                .title(task.getTitle())
                .projectId(task.getProjectId())
                .projectTitle(project == null ? null : project.getTitle())
                .scope(task.getScope())
                .status(task.getStatus())
                .assignmentMode(task.getAssignmentMode())
                .goal(task.getGoal())
                .deliverable(task.getDeliverable())
                .dueAt(task.getDueAt())
                .requiredForClose(Boolean.TRUE.equals(task.getRequiredForClose()))
                .assignee(task.getAssigneeId() == null ? null : member(task.getAssigneeId(), users))
                .createdBy(member(task.getCreatedBy(), users))
                .createdAt(task.getCreatedAt())
                .updatedAt(task.getUpdatedAt())
                .completedAt(task.getCompletedAt())
                .canceledAt(task.getCanceledAt())
                .cancelReason(task.getCancelReason())
                .version(task.getVersion())
                .projectClosed(projectClosed)
                .currentOverdue(isCurrentOverdue(task, now))
                .overdueDone(isOverdueDone(task))
                .viewerRole(manager ? "MANAGER" : assignee ? "ASSIGNEE" : "PARTICIPANT")
                .allowedActions(allowed)
                .canApplyClaim(canApply)
                .canDecideClaims(hasDecidable)
                .myClaim(!manager && myClaimEntity != null ? toClaimView(myClaimEntity, users, false) : null)
                .claims(claimViews)
                .latestSubmission(latest)
                .submissions(submissions)
                .events(events)
                .build();
    }

    private TaskViews.ProjectSummaryView toProjectSummary(UserEntity actor, CollabProjectEntity p, boolean isParticipant) {
        return TaskViews.ProjectSummaryView.builder()
                .id(p.getId()).title(p.getTitle()).scope(p.getScope())
                .status(Boolean.TRUE.equals(p.getClosed()) ? "CLOSED" : "OPEN")
                .closed(Boolean.TRUE.equals(p.getClosed())).closedAt(p.getClosedAt())
                .dueAt(p.getDueAt()).createdAt(p.getCreatedAt())
                .canManage(isManagedBy(actor, p))
                .isParticipant(isParticipant)
                .build();
    }

    private TaskViews.TaskSummaryView toTaskSummary(CollabTaskEntity t, String projectTitle,
                                                    Map<String, String> myClaimStatuses,
                                                    Map<String, UserEntity> users, LocalDateTime now) {
        UserEntity assignee = t.getAssigneeId() == null ? null : users.get(t.getAssigneeId());
        return TaskViews.TaskSummaryView.builder()
                .id(t.getId()).title(t.getTitle()).projectId(t.getProjectId()).projectTitle(projectTitle)
                .scope(t.getScope()).status(t.getStatus()).assignmentMode(t.getAssignmentMode()).dueAt(t.getDueAt())
                .assigneeId(t.getAssigneeId())
                .assigneeName(assignee == null ? null : assignee.getName())
                .assigneeDepartment(assignee == null ? null : displayDepartment(assignee))
                .requiredForClose(Boolean.TRUE.equals(t.getRequiredForClose()))
                .completedAt(t.getCompletedAt()).canceledAt(t.getCanceledAt()).version(t.getVersion())
                .currentOverdue(isCurrentOverdue(t, now)).overdueDone(isOverdueDone(t))
                .myClaimStatus(myClaimStatuses.get(t.getId()))
                .build();
    }

    private TaskViews.SubmissionView toSubmissionView(CollabTaskSubmissionEntity s, Map<String, UserEntity> users) {
        UserEntity submitter = s.getSubmitterId() == null ? null : users.get(s.getSubmitterId());
        UserEntity reviewer = s.getReviewerId() == null ? null : users.get(s.getReviewerId());
        return TaskViews.SubmissionView.builder()
                .id(s.getId()).taskId(s.getTaskId()).roundNo(s.getRoundNo())
                .submitterId(s.getSubmitterId()).submitterName(submitter == null ? null : submitter.getName())
                .summary(s.getSummary()).link(s.getLink()).status(s.getStatus()).submittedAt(s.getSubmittedAt())
                .reviewerId(s.getReviewerId()).reviewerName(reviewer == null ? null : reviewer.getName())
                .reviewComment(s.getReviewComment()).reviewedAt(s.getReviewedAt()).completedAt(s.getCompletedAt())
                .build();
    }

    private TaskViews.ClaimView toClaimView(CollabTaskClaimEntity c, Map<String, UserEntity> users, boolean canDecide) {
        UserEntity applicant = c.getApplicantId() == null ? null : users.get(c.getApplicantId());
        UserEntity decider = c.getDecidedBy() == null ? null : users.get(c.getDecidedBy());
        return TaskViews.ClaimView.builder()
                .id(c.getId()).taskId(c.getTaskId())
                .applicant(applicant == null ? null : toMember(applicant))
                .status(c.getStatus()).statement(c.getStatement()).appliedAt(c.getAppliedAt())
                .decidedBy(decider == null ? null : toMember(decider)).decidedAt(c.getDecidedAt())
                .decisionReason(c.getDecisionReason()).canDecide(canDecide)
                .build();
    }

    private List<TaskViews.EventView> events(List<CollabTaskEventEntity> rows, Map<String, UserEntity> users) {
        return rows.stream().map(e -> TaskViews.EventView.builder()
                        .id(e.getId()).taskId(e.getTaskId()).projectId(e.getProjectId()).eventType(e.getEventType())
                        .actor(e.getActorId() == null ? null : member(e.getActorId(), users))
                        .fromStatus(e.getFromStatus()).toStatus(e.getToStatus())
                        .fromValue(e.getFromValue()).toValue(e.getToValue()).reason(e.getReason())
                        .createdAt(e.getCreatedAt()).build())
                .collect(Collectors.toList());
    }

    // ------------------------------------------------------------------ 权限与数据校验辅助

    private UserEntity requireActor(String actorId) {
        if (!StringUtils.hasText(actorId)) {
            throw new BusinessException(401, "请先登录");
        }
        UserEntity actor = userMapper.selectById(actorId);
        if (actor == null) {
            throw new BusinessException(401, "登录用户不存在或已失效");
        }
        return actor;
    }

    private boolean isTeacher(UserEntity user) {
        return user != null && "TEACHER".equalsIgnoreCase(user.getRole());
    }

    private boolean isStudent(UserEntity user) {
        return user != null && !isTeacher(user);
    }

    private boolean isLead(UserEntity user) {
        return isStudent(user) && Boolean.TRUE.equals(user.getDepartmentLead())
                && DEPARTMENTS.contains(user.getOrganization());
    }

    private boolean canManageScope(UserEntity actor, String scope) {
        return isTeacher(actor) || (isLead(actor) && Objects.equals(actor.getOrganization(), scope));
    }

    private boolean isManagedBy(UserEntity actor, CollabProjectEntity project) {
        return project != null && canManageScope(actor, project.getScope());
    }

    private boolean isManagedBy(UserEntity actor, CollabProjectEntity project, String taskScope) {
        return project != null ? isManagedBy(actor, project) : canManageScope(actor, taskScope);
    }

    private boolean canViewProject(UserEntity actor, CollabProjectEntity project) {
        if (isManagedBy(actor, project)) {
            return true;
        }
        if (Objects.equals(actor.getOrganization(), project.getScope())) {
            return true;
        }
        return isProjectMember(project.getId(), actor.getId());
    }

    private void requireProjectManager(UserEntity actor, CollabProjectEntity project) {
        if (!isManagedBy(actor, project)) {
            throw new BusinessException(403, "无权管理该项目");
        }
    }

    private void requireTaskManager(UserEntity actor, CollabTaskEntity task) {
        if (!canManageScope(actor, task.getScope())) {
            throw new BusinessException(403, "仅管理员/教师或本部门负责人可执行此操作");
        }
    }

    private void requireProjectOpen(CollabProjectEntity project) {
        if (project != null && Boolean.TRUE.equals(project.getClosed())) {
            throw new BusinessException(409, "项目已结项，任务已锁定");
        }
    }

    private void requireOpenProjectForTask(CollabProjectEntity project) {
        requireProjectOpen(project);
    }

    private void requireActive(CollabTaskEntity task) {
        if (!isActive(task)) {
            throw new BusinessException(409, "已完成或已取消的任务不能再执行此操作");
        }
    }

    private boolean isActive(CollabTaskEntity task) {
        return !DONE.equals(task.getStatus()) && !CANCELED.equals(task.getStatus());
    }

    private void checkTaskVersion(CollabTaskEntity task, Integer expectedVersion) {
        if (expectedVersion == null) {
            throw new BusinessException(400, "缺少版本号，请刷新后重试");
        }
        if (!Objects.equals(task.getVersion(), expectedVersion)) {
            throw new BusinessException(409, "数据已更新，请刷新后重试");
        }
    }

    private void checkProjectVersion(CollabProjectEntity project, Integer expectedVersion) {
        if (expectedVersion == null) {
            throw new BusinessException(400, "缺少版本号，请刷新后重试");
        }
        if (!Objects.equals(project.getVersion(), expectedVersion)) {
            throw new BusinessException(409, "数据已更新，请刷新后重试");
        }
    }

    private boolean isProjectMember(String projectId, String userId) {
        if (projectId == null || userId == null) {
            return false;
        }
        return projectMemberMapper.selectCount(new LambdaQueryWrapper<CollabProjectMemberEntity>()
                .eq(CollabProjectMemberEntity::getProjectId, projectId)
                .eq(CollabProjectMemberEntity::getUserId, userId)) > 0;
    }

    private Set<String> projectMemberIds(String projectId) {
        return projectMemberMapper.selectList(new LambdaQueryWrapper<CollabProjectMemberEntity>()
                        .eq(CollabProjectMemberEntity::getProjectId, projectId)).stream()
                .map(CollabProjectMemberEntity::getUserId).collect(Collectors.toSet());
    }

    /**
     * 校验一个真实账号在本次指派中有候选资格：
     * - 教师/管理员一律不能作为项目参与成员或任务执行人；
     * - 部门项目/独立任务只能选该部门学生；
     * - 项目子任务只能选当前项目已有参与成员（不允许自动入项）。
     */
    private UserEntity validateAssignee(UserEntity actor, CollabProjectEntity project, String scope, String assigneeId) {
        UserEntity user = userMapper.selectById(assigneeId);
        if (user == null) {
            throw new BusinessException(400, "所选执行人不存在或已失效");
        }
        if (!isStudent(user)) {
            throw new BusinessException(400, "教师/管理员不能作为任务执行人");
        }
        String effectiveScope = project != null ? project.getScope() : scope;
        if (DEPARTMENTS.contains(effectiveScope) && !Objects.equals(effectiveScope, user.getOrganization())) {
            throw new BusinessException(400, "所选执行人不在该部门范围内");
        }
        if (!isTeacher(actor) && !Objects.equals(actor.getOrganization(), user.getOrganization())) {
            throw new BusinessException(400, "所选执行人不在可指派范围内");
        }
        if (project != null && !isProjectMember(project.getId(), user.getId())) {
            throw new BusinessException(400, "不允许选择项目外成员");
        }
        return user;
    }

    private List<UserEntity> validateParticipants(UserEntity actor, String scope, List<String> participantIds) {
        if (participantIds == null || participantIds.isEmpty()) {
            throw new BusinessException(400, "请至少选择一名参与成员");
        }
        LinkedHashSet<String> unique = new LinkedHashSet<>();
        for (String raw : participantIds) {
            if (!StringUtils.hasText(raw)) {
                throw new BusinessException(400, "参与成员账号不能为空");
            }
            String id = raw.trim();
            if (!unique.add(id)) {
                throw new BusinessException(400, "参与成员不能重复");
            }
        }
        Map<String, UserEntity> found = userMapper.selectBatchIds(unique).stream()
                .collect(Collectors.toMap(UserEntity::getId, Function.identity(), (a, b) -> a));
        if (found.size() != unique.size()) {
            throw new BusinessException(400, "参与成员中存在无效账号，请刷新成员列表后重试");
        }
        List<UserEntity> users = new ArrayList<>();
        for (String id : unique) {
            UserEntity user = found.get(id);
            if (!isStudent(user)) {
                throw new BusinessException(400, "教师/管理员不能作为项目参与成员");
            }
            if (DEPARTMENTS.contains(scope) && !Objects.equals(scope, user.getOrganization())) {
                throw new BusinessException(400, "部门项目只能选择本部门的学生成员");
            }
            if (!isTeacher(actor) && !Objects.equals(actor.getOrganization(), user.getOrganization())) {
                throw new BusinessException(400, "部门负责人只能选择本部门的学生成员");
            }
            users.add(user);
        }
        return users;
    }

    private CollabTaskClaimEntity requireClaim(CollabTaskEntity task, String claimId) {
        CollabTaskClaimEntity claim = StringUtils.hasText(claimId) ? claimMapper.selectById(claimId.trim()) : null;
        if (claim == null || !Objects.equals(claim.getTaskId(), task.getId())) {
            throw new BusinessException(404, "认领申请不存在");
        }
        return claim;
    }

    private boolean canManageClaimDecision(UserEntity actor, CollabTaskEntity task, CollabProjectEntity project,
                                           CollabTaskClaimEntity claim) {
        return canManageClaimDecision(actor, task, project, claim, null);
    }

    private boolean canManageClaimDecision(UserEntity actor, CollabTaskEntity task, CollabProjectEntity project,
                                           CollabTaskClaimEntity claim, Map<String, UserEntity> users) {
        if (claim == null || project == null || task == null || !Objects.equals(claim.getTaskId(), task.getId())) {
            return false;
        }
        if (!isManagedBy(actor, project)) {
            return false;
        }
        UserEntity applicant = users != null
                ? users.get(claim.getApplicantId())
                : userMapper.selectById(claim.getApplicantId());
        if (applicant == null || !isProjectMember(project.getId(), applicant.getId())) {
            return false;
        }
        if (isTeacher(actor)) {
            return true;
        }
        return isStudent(applicant) && Objects.equals(actor.getOrganization(), applicant.getOrganization())
                && Objects.equals(project.getScope(), actor.getOrganization());
    }

    private boolean canApplyClaim(UserEntity actor, CollabTaskEntity task, CollabProjectEntity project,
                                  CollabTaskClaimEntity knownClaim) {
        if (project == null || task == null || Boolean.TRUE.equals(project.getClosed())
                || !MODE_CLAIM.equals(task.getAssignmentMode()) || !UNASSIGNED.equals(task.getStatus())
                || task.getAssigneeId() != null || isManagedBy(actor, project)
                || !isProjectMember(project.getId(), actor.getId())) {
            return false;
        }
        if (knownClaim != null) {
            return false;
        }
        return claimMapper.selectCount(new LambdaQueryWrapper<CollabTaskClaimEntity>()
                .eq(CollabTaskClaimEntity::getTaskId, task.getId())
                .eq(CollabTaskClaimEntity::getApplicantId, actor.getId())) == 0;
    }

    // ------------------------------------------------------------------ 幂等回放与数据读写辅助

    private TaskViews.ProjectDetailView replayExistingProject(UserEntity actor, String requestId) {
        CollabProjectEntity existing = projectMapper.selectOne(new LambdaQueryWrapper<CollabProjectEntity>()
                .eq(CollabProjectEntity::getCreatedBy, actor.getId())
                .eq(CollabProjectEntity::getClientRequestId, requestId));
        return existing == null ? null : buildProjectDetail(actor, existing, now());
    }

    private TaskViews.TaskDetailView replayExistingTask(UserEntity actor, String requestId, String expectedProjectId) {
        CollabTaskEntity existing = taskMapper.selectOne(new LambdaQueryWrapper<CollabTaskEntity>()
                .eq(CollabTaskEntity::getCreatedBy, actor.getId())
                .eq(CollabTaskEntity::getClientRequestId, requestId));
        if (existing == null) {
            return null;
        }
        if (!Objects.equals(existing.getProjectId(), expectedProjectId)) {
            throw new BusinessException(409, "请求标识已被其他任务使用，请勿重复使用");
        }
        return buildTaskDetail(actor, existing, now());
    }

    private CollabProjectEntity requireProject(String projectId) {
        CollabProjectEntity project = StringUtils.hasText(projectId) ? projectMapper.selectById(projectId.trim()) : null;
        if (project == null) {
            throw new BusinessException(404, "项目不存在");
        }
        return project;
    }

    private CollabTaskEntity requireTask(String taskId) {
        CollabTaskEntity task = StringUtils.hasText(taskId) ? taskMapper.selectById(taskId.trim()) : null;
        if (task == null) {
            throw new BusinessException(404, "任务不存在");
        }
        return task;
    }

    /**
     * 统一锁顺序：先项目行，再任务行。这样结项（先项目后批量任务）与任务内动作不会互相死锁。
     */
    private LockedTask lockTask(String taskId) {
        CollabTaskEntity snapshot = requireTask(taskId);
        CollabProjectEntity project = null;
        if (snapshot.getProjectId() != null) {
            project = projectMapper.lockById(snapshot.getProjectId());
            if (project == null) {
                throw new BusinessException(404, "项目不存在");
            }
        }
        CollabTaskEntity task = taskMapper.lockById(snapshot.getId());
        if (task == null) {
            throw new BusinessException(404, "任务不存在");
        }
        return new LockedTask(task, project);
    }

    private record LockedTask(CollabTaskEntity task, CollabProjectEntity project) {
    }

    private List<CollabTaskEntity> projectTasks(String projectId) {
        return taskMapper.selectList(new LambdaQueryWrapper<CollabTaskEntity>()
                .eq(CollabTaskEntity::getProjectId, projectId)
                .orderByAsc(CollabTaskEntity::getCreatedAt)
                .orderByAsc(CollabTaskEntity::getId));
    }

    private CollabTaskSubmissionEntity latestSubmissionEntity(String taskId) {
        List<CollabTaskSubmissionEntity> rows = submissionMapper.selectList(
                new LambdaQueryWrapper<CollabTaskSubmissionEntity>()
                        .eq(CollabTaskSubmissionEntity::getTaskId, taskId)
                        .orderByDesc(CollabTaskSubmissionEntity::getRoundNo));
        return rows.isEmpty() ? null : rows.get(0);
    }

    private void bumpTask(CollabTaskEntity task, LocalDateTime now) {
        task.setVersion(task.getVersion() + 1);
        task.setUpdatedAt(now);
    }

    private void insertProjectMember(String projectId, String userId, String addedBy, LocalDateTime now) {
        projectMemberMapper.insert(CollabProjectMemberEntity.builder()
                .projectId(projectId).userId(userId).addedBy(addedBy).createdAt(now).build());
    }

    private void closePendingSubmissions(String taskId, String actorId, LocalDateTime now, String comment) {
        List<CollabTaskSubmissionEntity> pending = submissionMapper.selectList(
                new LambdaQueryWrapper<CollabTaskSubmissionEntity>()
                        .eq(CollabTaskSubmissionEntity::getTaskId, taskId)
                        .eq(CollabTaskSubmissionEntity::getStatus, SUBMISSION_PENDING));
        for (CollabTaskSubmissionEntity submission : pending) {
            submission.setStatus(SUBMISSION_CLOSED);
            submission.setReviewerId(actorId);
            submission.setReviewComment(comment);
            submission.setReviewedAt(now);
            submissionMapper.updateById(submission);
        }
    }

    private void closePendingClaims(CollabTaskEntity task, String actorId, LocalDateTime now,
                                    String reason, String projectId) {
        List<CollabTaskClaimEntity> pending = claimMapper.selectList(new LambdaQueryWrapper<CollabTaskClaimEntity>()
                .eq(CollabTaskClaimEntity::getTaskId, task.getId())
                .eq(CollabTaskClaimEntity::getStatus, CLAIM_PENDING));
        for (CollabTaskClaimEntity claim : pending) {
            claim.setStatus(CLAIM_CLOSED);
            claim.setDecidedBy(actorId);
            claim.setDecidedAt(now);
            claim.setDecisionReason(reason);
            claimMapper.updateById(claim);
            logEvent(task.getId(), projectId, "CLAIM_CLOSED", actorId, CLAIM_PENDING, CLAIM_CLOSED,
                    claim.getApplicantId(), claim.getApplicantId(), reason, now);
        }
    }

    private void logEvent(String taskId, String projectId, String type, String actorId,
                          String fromStatus, String toStatus, String fromValue, String toValue,
                          String reason, LocalDateTime now) {
        eventMapper.insert(CollabTaskEventEntity.builder()
                .taskId(taskId).projectId(projectId).eventType(type).actorId(actorId)
                .fromStatus(fromStatus).toStatus(toStatus).fromValue(fromValue).toValue(toValue)
                .reason(reason).createdAt(now).build());
    }

    private List<String> closeBlockers(List<CollabTaskEntity> tasks) {
        List<String> blockers = new ArrayList<>();
        long valid = tasks.stream().filter(t -> !CANCELED.equals(t.getStatus())).count();
        if (valid == 0) {
            blockers.add("至少需要一项未取消的有效子任务");
        }
        for (CollabTaskEntity task : tasks) {
            if (!Boolean.TRUE.equals(task.getRequiredForClose())) {
                continue;
            }
            if (CANCELED.equals(task.getStatus())) {
                blockers.add("必需子任务「" + task.getTitle() + "」已取消，请调整结项要求或重开");
            } else if (!DONE.equals(task.getStatus())) {
                blockers.add("必需子任务「" + task.getTitle() + "」尚未完成");
            }
        }
        return blockers;
    }

    private boolean isCurrentOverdue(CollabTaskEntity task, LocalDateTime now) {
        return !DONE.equals(task.getStatus()) && !CANCELED.equals(task.getStatus())
                && task.getDueAt() != null && now.isAfter(task.getDueAt());
    }

    private boolean isOverdueDone(CollabTaskEntity task) {
        return DONE.equals(task.getStatus()) && task.getCompletedAt() != null && task.getDueAt() != null
                && task.getCompletedAt().isAfter(task.getDueAt());
    }

    private Set<String> memberProjectIds(String userId) {
        if (!StringUtils.hasText(userId)) {
            return Collections.emptySet();
        }
        return projectMemberMapper.selectList(new LambdaQueryWrapper<CollabProjectMemberEntity>()
                        .eq(CollabProjectMemberEntity::getUserId, userId))
                .stream()
                .map(CollabProjectMemberEntity::getProjectId)
                .filter(Objects::nonNull)
                .collect(Collectors.toSet());
    }

    private Map<String, UserEntity> loadUsersMap(Collection<String> rawIds) {
        if (rawIds == null || rawIds.isEmpty()) {
            return Collections.emptyMap();
        }
        Set<String> ids = rawIds.stream().filter(StringUtils::hasText).collect(Collectors.toSet());
        if (ids.isEmpty()) {
            return Collections.emptyMap();
        }
        return userMapper.selectBatchIds(ids).stream()
                .collect(Collectors.toMap(UserEntity::getId, Function.identity(), (a, b) -> a));
    }

    private TaskViews.MemberView member(String userId, Map<String, UserEntity> users) {
        if (userId == null) {
            return null;
        }
        UserEntity user = users.get(userId);
        if (user != null) {
            return toMember(user);
        }
        return TaskViews.MemberView.builder().id(userId).name("未知成员").role("STUDENT")
                .department("未知部门").organization(null).departmentLead(false).build();
    }

    private TaskViews.MemberView member(String userId) {
        if (userId == null) {
            return null;
        }
        UserEntity user = userMapper.selectById(userId);
        if (user != null) {
            return toMember(user);
        }
        return TaskViews.MemberView.builder().id(userId).name("未知成员").role("STUDENT")
                .department("未知部门").organization(null).departmentLead(false).build();
    }

    private TaskViews.MemberView toMember(UserEntity user) {
        String role = user.getRole() == null ? "STUDENT" : user.getRole().toUpperCase(Locale.ROOT);
        return TaskViews.MemberView.builder()
                .id(user.getId()).name(user.getName()).role(role).organization(user.getOrganization())
                .department(displayDepartment(user)).departmentLead(isLead(user)).build();
    }

    private String displayDepartment(UserEntity user) {
        if (isTeacher(user)) {
            return "管理员/教师";
        }
        return StringUtils.hasText(user.getOrganization()) ? user.getOrganization() : "未知部门";
    }

    // ------------------------------------------------------------------ 文本/时间归一化

    private LocalDateTime now() {
        return LocalDateTime.now(ORG_ZONE);
    }

    private void requireFuture(LocalDateTime value, LocalDateTime now, String message) {
        if (value == null || !value.isAfter(now)) {
            throw new BusinessException(400, message);
        }
    }

    private LocalDateTime parseDateTime(String raw, String label) {
        if (!StringUtils.hasText(raw)) {
            throw new BusinessException(400, label + "不能为空");
        }
        String value = raw.trim().replace(' ', 'T');
        try {
            return LocalDateTime.parse(value, DateTimeFormatter.ISO_LOCAL_DATE_TIME);
        } catch (DateTimeParseException e) {
            throw new BusinessException(400, label + "格式不正确，请使用 yyyy-MM-ddTHH:mm");
        }
    }

    private LocalDateTime parseStatBoundary(String raw, String label) {
        String value = raw.trim().replace(' ', 'T');
        try {
            if (value.length() == 10) {
                return LocalDate.parse(value, DateTimeFormatter.ISO_LOCAL_DATE).atStartOfDay();
            }
            return LocalDateTime.parse(value, DateTimeFormatter.ISO_LOCAL_DATE_TIME);
        } catch (DateTimeParseException e) {
            throw new BusinessException(400, label + "格式不正确，请使用 yyyy-MM-dd 或 yyyy-MM-ddTHH:mm");
        }
    }

    private String normalizeRequestId(String raw) {
        return normalizeText(raw, "请求标识", 64, false);
    }

    private String requireId(String raw, String message) {
        if (!StringUtils.hasText(raw)) {
            throw new BusinessException(400, message);
        }
        return raw.trim();
    }

    private String trimToNull(String raw) {
        return StringUtils.hasText(raw) ? raw.trim() : null;
    }

    private String normalizeTitle(String raw, String label) {
        String value = normalizeText(raw, label, 100, true);
        if (value.contains("\n") || value.contains("\r")) {
            throw new BusinessException(400, label + "不能包含换行");
        }
        return value;
    }

    private String normalizeText(String raw, String label, int maxLength, boolean required) {
        if (raw == null) {
            if (required) {
                throw new BusinessException(400, "请填写" + label);
            }
            return null;
        }
        String value = raw.replace("\r\n", "\n").replace('\r', '\n').trim();
        for (int i = 0; i < value.length(); i++) {
            char c = value.charAt(i);
            if ((c < 0x20 && c != '\n' && c != '\t') || c == 0x7F) {
                throw new BusinessException(400, label + "包含不可用的控制字符");
            }
        }
        if (value.isEmpty()) {
            if (required) {
                throw new BusinessException(400, "请填写" + label);
            }
            return null;
        }
        if (value.length() > maxLength) {
            throw new BusinessException(400, label + "不能超过 " + maxLength + " 个字符");
        }
        return value;
    }

    private String normalizeAssignmentMode(String raw) {
        String mode = trimToNull(raw);
        if (mode == null) {
            return MODE_ASSIGN;
        }
        mode = mode.toUpperCase(Locale.ROOT);
        if ("DIRECT".equals(mode)) {
            return MODE_ASSIGN;
        }
        if (!MODE_ASSIGN.equals(mode) && !MODE_CLAIM.equals(mode)) {
            throw new BusinessException(400, "分派方式仅支持 ASSIGN 或 CLAIM");
        }
        return mode;
    }

    private double round4(double value) {
        return Math.round(value * 10000.0) / 10000.0;
    }
}
