package com.werun.icephone.service;

import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.task.TaskRequests;
import com.werun.icephone.dto.task.TaskViews;
import com.werun.icephone.entity.CollabTaskEntity;
import com.werun.icephone.mapper.CollabTaskMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.Objects;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

/**
 * 覆盖任务模块的核心闭环、认领并发前置约束、权限边界及统计口径。
 */
@SpringBootTest
@ActiveProfiles("test")
@Transactional
class TaskServiceIntegrationTest {

    private static final String LEAD = "u_student_1";
    private static final String MEMBER = "u_student_2";
    private static final String OTHER_LEAD = "u_student_3";
    private static final String OTHER_MEMBER = "u_student_4";
    private static final String TEACHER = "u_teacher_1";
    private static final DateTimeFormatter MINUTE = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm");

    @Autowired
    private TaskService taskService;
    @Autowired
    private CollabTaskMapper taskMapper;
    @Autowired
    private JdbcTemplate jdbcTemplate;

    @BeforeEach
    void setUpDepartmentLeads() {
        jdbcTemplate.update("UPDATE sys_user SET is_department_lead = CASE WHEN id IN ('u_student_1', 'u_student_3') THEN TRUE ELSE FALSE END WHERE role = 'STUDENT'");
    }

    @Test
    void projectFullFlowAndCloseGuard() {
        String due = text(LocalDateTime.now().plusDays(20));
        TaskRequests.CreateProjectRequest projectReq = projectRequest("测试项目 Alpha", "WeRun", List.of(LEAD, MEMBER), due);
        projectReq.setRequestId("it-project-alpha");
        TaskViews.ProjectDetailView project = taskService.createProject(TEACHER, projectReq);
        assertThat(project.getStatus()).isEqualTo("OPEN");
        assertThat(project.getCanManage()).isTrue();
        assertThat(project.getParticipants()).extracting(TaskViews.MemberView::getId).containsExactlyInAnyOrder(LEAD, MEMBER);

        TaskViews.ProjectDetailView retried = taskService.createProject(TEACHER, projectReq);
        assertThat(retried.getId()).isEqualTo(project.getId());
        assertThat(countOpenProjects()).isEqualTo(1);

        TaskViews.TaskDetailView required = taskService.createProjectTask(TEACHER, project.getId(),
                projectTaskRequest("必需交付物", "DIRECT", MEMBER, true, due));
        assertEquals("TODO", required.getStatus());
        assertEquals(1, required.getVersion());
        assertTrue(required.getRequiredForClose());

        TaskViews.TaskDetailView started = taskService.startTask(MEMBER, required.getId(), version(required.getVersion()));
        assertEquals("IN_PROGRESS", started.getStatus());
        assertEquals(2, started.getVersion());

        TaskRequests.SubmitRequest submit = new TaskRequests.SubmitRequest();
        submit.setSummary("首轮提交：已完成需求分析与原型走查");
        submit.setLink("https://example.test/deliverable/first");
        submit.setExpectedVersion(started.getVersion());
        TaskViews.TaskDetailView submitted = taskService.submitTask(MEMBER, required.getId(), submit);
        assertEquals("REVIEW", submitted.getStatus());
        assertEquals(1, submitted.getLatestSubmission().getRoundNo());
        assertEquals("PENDING", submitted.getLatestSubmission().getStatus());

        TaskRequests.ReviewRequest reject = new TaskRequests.ReviewRequest();
        reject.setDecision("RETURN");
        reject.setComment("验收说明不足，请补充测试结果");
        reject.setExpectedVersion(submitted.getVersion());
        TaskViews.TaskDetailView returned = taskService.reviewTask(TEACHER, required.getId(), reject);
        assertEquals("RETURNED", returned.getStatus());
        assertEquals("RETURNED", returned.getLatestSubmission().getStatus());
        assertEquals("验收说明不足，请补充测试结果", returned.getLatestSubmission().getReviewComment());
        assertTrue(returned.getLatestSubmission().getReviewComment() != null);

        TaskRequests.SubmitRequest resubmit = new TaskRequests.SubmitRequest();
        resubmit.setSummary("第二轮提交：已补齐测试结果");
        resubmit.setLink("https://example.test/deliverable/second");
        resubmit.setExpectedVersion(returned.getVersion());
        TaskViews.TaskDetailView resubmitted = taskService.submitTask(MEMBER, required.getId(), resubmit);
        assertEquals("REVIEW", resubmitted.getStatus());
        assertEquals(2, resubmitted.getLatestSubmission().getRoundNo());
        assertEquals(2, resubmitted.getSubmissions().size());

        TaskRequests.ReviewRequest approve = new TaskRequests.ReviewRequest();
        approve.setDecision("APPROVE");
        approve.setComment("验收通过");
        approve.setExpectedVersion(resubmitted.getVersion());
        TaskViews.TaskDetailView done = taskService.reviewTask(TEACHER, required.getId(), approve);
        assertEquals("DONE", done.getStatus());
        assertThat(done.getCompletedAt()).isNotNull();
        assertEquals("APPROVED", done.getLatestSubmission().getStatus());
        assertFalse(done.getCurrentOverdue());
        assertFalse(done.getOverdueDone());

        TaskViews.TaskDetailView optional = taskService.createProjectTask(TEACHER, project.getId(),
                projectTaskRequest("可取消的选做项", "DIRECT", MEMBER, false, due));
        TaskViews.TaskDetailView optionalStarted = taskService.startTask(MEMBER, optional.getId(), version(optional.getVersion()));

        TaskViews.ProjectDetailView beforeClose = taskService.getProject(TEACHER, project.getId());
        assertTrue(beforeClose.getCanClose());
        assertEquals(2, beforeClose.getProgress().getValidCount());
        assertEquals(1, beforeClose.getProgress().getDoneCount());
        assertEquals(0.5, beforeClose.getProgress().getRate());
        assertThat(beforeClose.getEvents()).isNotEmpty();
        assertTrue(beforeClose.getEvents().stream().anyMatch(e -> "TASK_RETURNED".equals(e.getEventType())));

        TaskViews.ProjectDetailView closed = taskService.closeProject(TEACHER, project.getId(), close(beforeClose.getVersion()));
        assertTrue(closed.getClosed());
        assertEquals("CLOSED", closed.getStatus());
        TaskViews.TaskSummaryView optionalAfterClose = closed.getTasks().stream()
                .filter(t -> optional.getId().equals(t.getId())).findFirst().orElseThrow();
        assertEquals("CANCELED", optionalAfterClose.getStatus());
        assertNotNull(optionalAfterClose.getCanceledAt());

        BusinessException afterClose = assertThrows(BusinessException.class,
                () -> taskService.startTask(MEMBER, optionalStarted.getId(), version(optionalStarted.getVersion())));
        assertEquals(409, afterClose.getCode());
    }

    @Test
    void requiredTaskBlocksCloseUntilCanceledOrRelaxed() {
        String due = text(LocalDateTime.now().plusDays(10));
        TaskViews.ProjectDetailView project = taskService.createProject(TEACHER,
                projectRequest("结项校验项目", "WeRun", List.of(MEMBER), due));
        TaskViews.TaskDetailView required = taskService.createProjectTask(TEACHER, project.getId(),
                projectTaskRequest("必须完成的子任务", "DIRECT", MEMBER, true, due));

        TaskViews.ProjectDetailView blocked = taskService.getProject(TEACHER, project.getId());
        assertFalse(blocked.getCanClose());
        assertThat(blocked.getCloseBlockers()).anyMatch(text -> text.contains("必须完成的子任务"));
        BusinessException exception = assertThrows(BusinessException.class,
                () -> taskService.closeProject(TEACHER, project.getId(), close(blocked.getVersion())));
        assertEquals(409, exception.getCode());

        TaskRequests.ReasonRequest cancel = new TaskRequests.ReasonRequest();
        cancel.setReason("需求调整，取消该必需子任务");
        cancel.setExpectedVersion(required.getVersion());
        TaskViews.TaskDetailView canceled = taskService.cancelTask(TEACHER, required.getId(), cancel);
        assertEquals("CANCELED", canceled.getStatus());

        TaskViews.ProjectDetailView stillBlocked = taskService.getProject(TEACHER, project.getId());
        assertFalse(stillBlocked.getCanClose());
        assertThat(stillBlocked.getCloseBlockers()).anyMatch(text -> text.contains("必须完成的子任务"));

        TaskRequests.ReasonRequest relax = new TaskRequests.ReasonRequest();
        relax.setReason("经负责人同意，该项不再作为结项必需项");
        relax.setExpectedVersion(canceled.getVersion());
        TaskViews.TaskDetailView relaxed = taskService.changeRequirement(TEACHER, required.getId(), relax);
        assertFalse(relaxed.getRequiredForClose());

        TaskViews.TaskDetailView optional = taskService.createProjectTask(TEACHER, project.getId(),
                projectTaskRequest("保留的有效子任务", "DIRECT", MEMBER, false, due));
        assertEquals("TODO", optional.getStatus());
        TaskViews.ProjectDetailView ready = taskService.getProject(TEACHER, project.getId());
        assertTrue(ready.getCanClose());
        TaskViews.ProjectDetailView closed = taskService.closeProject(TEACHER, project.getId(), close(ready.getVersion()));
        assertTrue(closed.getClosed());
    }

    @Test
    void claimOnlyProjectParticipantsCanApplyAndOnlyOneWins() {
        String due = text(LocalDateTime.now().plusDays(10));
        TaskViews.ProjectDetailView project = taskService.createProject(TEACHER,
                projectRequest("认领制纳新项目", "合作项目", List.of(MEMBER, OTHER_MEMBER), due));
        TaskRequests.CreateProjectTaskRequest request = projectTaskRequest("认领任务：整理开放日素材", "CLAIM", null, true, due);
        TaskViews.TaskDetailView created = taskService.createProjectTask(TEACHER, project.getId(), request);
        assertEquals("UNASSIGNED", created.getStatus());
        assertNull(created.getAssignee());
        assertFalse(created.getCanApplyClaim());
        assertTrue(taskService.getTask(MEMBER, created.getId()).getCanApplyClaim());

        TaskRequests.ClaimApplyRequest firstApply = new TaskRequests.ClaimApplyRequest();
        firstApply.setStatement("我有相关素材整理经验");
        TaskViews.TaskDetailView afterFirst = taskService.applyClaim(MEMBER, created.getId(), firstApply);
        assertEquals("UNASSIGNED", afterFirst.getStatus());
        assertEquals("PENDING", afterFirst.getMyClaim().getStatus());
        String firstClaimId = afterFirst.getMyClaim().getId();
        assertFalse(afterFirst.getCanApplyClaim());

        BusinessException duplicate = assertThrows(BusinessException.class,
                () -> taskService.applyClaim(MEMBER, created.getId(), firstApply));
        assertEquals(409, duplicate.getCode());

        TaskRequests.ClaimApplyRequest secondApply = new TaskRequests.ClaimApplyRequest();
        secondApply.setStatement("我也可以认领并按时交付");
        TaskViews.TaskDetailView afterSecond = taskService.applyClaim(OTHER_MEMBER, created.getId(), secondApply);
        TaskViews.TaskDetailView managerView = taskService.getTask(TEACHER, created.getId());
        assertEquals(2, managerView.getClaims().size());
        String secondClaimId = managerView.getClaims().stream()
                .filter(c -> OTHER_MEMBER.equals(c.getApplicant().getId()))
                .map(TaskViews.ClaimView::getId).findFirst().orElseThrow();
        assertFalse(afterSecond.getCanDecideClaims());
        assertTrue(managerView.getCanDecideClaims());

        TaskRequests.ClaimDecisionRequest decision = new TaskRequests.ClaimDecisionRequest();
        decision.setReason("综合考虑匹配度，由苏晓月负责");
        decision.setExpectedVersion(afterSecond.getVersion());
        TaskViews.TaskDetailView approved = taskService.approveClaim(TEACHER, created.getId(), firstClaimId, decision);
        assertEquals("TODO", approved.getStatus());
        assertEquals(MEMBER, approved.getAssignee().getId());
        assertEquals(1, approved.getClaims().stream().filter(c -> "APPROVED".equals(c.getStatus())).count());
        assertEquals(0, approved.getClaims().stream().filter(c -> "PENDING".equals(c.getStatus())).count());
        assertFalse(approved.getCanApplyClaim());

        TaskRequests.ClaimDecisionRequest lateDecision = new TaskRequests.ClaimDecisionRequest();
        lateDecision.setReason("过期操作");
        lateDecision.setExpectedVersion(approved.getVersion());
        BusinessException late = assertThrows(BusinessException.class,
                () -> taskService.approveClaim(TEACHER, created.getId(), secondClaimId, lateDecision));
        assertEquals(409, late.getCode());

        TaskViews.TaskDetailView started = taskService.startTask(MEMBER, created.getId(), version(approved.getVersion()));
        assertEquals("IN_PROGRESS", started.getStatus());
        assertEquals("APPROVED", started.getClaims().stream()
                .filter(c -> firstClaimId.equals(c.getId())).findFirst().orElseThrow().getStatus());

        // 中选人提交成果后，落选申请人仍可查看本人关闭原因，但看不到他人认领和提交成果
        TaskRequests.SubmitRequest winnerSubmit = new TaskRequests.SubmitRequest();
        winnerSubmit.setSummary("中选人内部成果");
        winnerSubmit.setExpectedVersion(started.getVersion());
        taskService.submitTask(MEMBER, created.getId(), winnerSubmit);

        TaskViews.TaskDetailView loserView = taskService.getTask(OTHER_MEMBER, created.getId());
        assertNotNull(loserView.getMyClaim());
        assertEquals("CLOSED", loserView.getMyClaim().getStatus());
        assertThat(loserView.getMyClaim().getDecisionReason()).isNotBlank();
        assertEquals(1, loserView.getClaims().size());
        assertEquals(OTHER_MEMBER, loserView.getClaims().get(0).getApplicant().getId());
        assertNull(loserView.getAssignee());
        assertEquals("UNASSIGNED", loserView.getStatus());
        assertNull(loserView.getLatestSubmission());
        assertThat(loserView.getSubmissions()).isEmpty();
    }

    @Test
    void newMemberRulesRejectTeacherCrossDeptAndOutsideProject() {
        String due = text(LocalDateTime.now().plusDays(10));
        // 教师不能作为项目参与成员
        assertThrows(BusinessException.class, () -> taskService.createProject(TEACHER,
                projectRequest("含教师项目", "合作项目", List.of(TEACHER), due)));
        // 部门项目不能包含部门外学生（即使操作者是教师）
        assertThrows(BusinessException.class, () -> taskService.createProject(TEACHER,
                projectRequest("越界部门项目", "WeRun", List.of(OTHER_MEMBER), due)));
        // 部门项目合法创建后，不能向项目外成员直接指派子任务（不自动加入项目）
        TaskViews.ProjectDetailView project = taskService.createProject(TEACHER,
                projectRequest("仅本部门项目", "WeRun", List.of(MEMBER), due));
        assertThrows(BusinessException.class, () -> taskService.createProjectTask(TEACHER, project.getId(),
                projectTaskRequest("指派给项目外成员", "DIRECT", LEAD, true, due)));
        // 教师也不能成为独立任务执行人
        assertThrows(BusinessException.class, () -> taskService.createStandaloneTask(TEACHER,
                standaloneRequest("指派给教师", "WeRun", TEACHER, due)));
    }

    @Test
    void transferAndCancelClosePendingSubmissions() {
        String due = text(LocalDateTime.now().plusDays(15));
        TaskViews.TaskDetailView task = taskService.createStandaloneTask(TEACHER,
                standaloneRequest("转派关闭待审提交", "WeRun", MEMBER, due));
        TaskViews.TaskDetailView started = taskService.startTask(MEMBER, task.getId(), version(task.getVersion()));
        TaskRequests.SubmitRequest submit = new TaskRequests.SubmitRequest();
        submit.setSummary("待审首轮成果");
        submit.setExpectedVersion(started.getVersion());
        TaskViews.TaskDetailView reviewing = taskService.submitTask(MEMBER, task.getId(), submit);
        assertEquals("PENDING", reviewing.getLatestSubmission().getStatus());

        TaskRequests.TransferRequest transfer = new TaskRequests.TransferRequest();
        transfer.setAssigneeId(LEAD);
        transfer.setReason("人员调整转派");
        transfer.setExpectedVersion(reviewing.getVersion());
        TaskViews.TaskDetailView transferred = taskService.transferTask(TEACHER, task.getId(), transfer);
        assertEquals("TODO", transferred.getStatus());
        assertNull(transferred.getLatestSubmission());
        assertEquals("CLOSED", transferred.getSubmissions().get(0).getStatus());

        TaskViews.TaskDetailView restarted = taskService.startTask(LEAD, task.getId(), version(transferred.getVersion()));
        TaskRequests.SubmitRequest resubmit = new TaskRequests.SubmitRequest();
        resubmit.setSummary("新执行人待审成果");
        resubmit.setExpectedVersion(restarted.getVersion());
        TaskViews.TaskDetailView reviewingAgain = taskService.submitTask(LEAD, task.getId(), resubmit);

        TaskRequests.ReasonRequest cancel = new TaskRequests.ReasonRequest();
        cancel.setReason("需求变更取消");
        cancel.setExpectedVersion(reviewingAgain.getVersion());
        TaskViews.TaskDetailView canceled = taskService.cancelTask(TEACHER, task.getId(), cancel);
        assertEquals("CANCELED", canceled.getStatus());
        assertEquals("CLOSED", canceled.getSubmissions().get(1).getStatus());
    }

    @Test
    void departmentLeadBoundaryAndAssignmentChecks() {
        String due = text(LocalDateTime.now().plusDays(15));

        BusinessException wrongScope = assertThrows(BusinessException.class,
                () -> taskService.createProject(LEAD, projectRequest("跨部门违规项目", "IcePhone", List.of(MEMBER), due)));
        assertEquals(403, wrongScope.getCode());

        TaskViews.ProjectDetailView project = taskService.createProject(LEAD,
                projectRequest("WeRun 部门任务", "WeRun", List.of(MEMBER), due));
        assertTrue(project.getCanManage());
        assertFalse(project.getIsParticipant());

        BusinessException ordinaryCreate = assertThrows(BusinessException.class,
                () -> taskService.createStandaloneTask(MEMBER, standaloneRequest("普通成员违规创建", "WeRun", MEMBER, due)));
        assertEquals(403, ordinaryCreate.getCode());
        BusinessException otherLead = assertThrows(BusinessException.class,
                () -> taskService.createProjectTask(OTHER_LEAD, project.getId(),
                        projectTaskRequest("跨部门违规管理", "DIRECT", MEMBER, false, due)));
        assertEquals(403, otherLead.getCode());
        BusinessException outsiderAssignee = assertThrows(BusinessException.class,
                () -> taskService.createProjectTask(LEAD, project.getId(),
                        projectTaskRequest("指派给非参与成员", "DIRECT", OTHER_MEMBER, false, due)));
        assertEquals(400, outsiderAssignee.getCode());
        BusinessException teacherInsteadOfStudent = assertThrows(BusinessException.class,
                () -> taskService.createStandaloneTask(LEAD, standaloneRequest("指派给教师", "WeRun", TEACHER, due)));
        assertEquals(400, teacherInsteadOfStudent.getCode());

        TaskViews.TaskDetailView direct = taskService.createProjectTask(LEAD, project.getId(),
                projectTaskRequest("合法直接分派", "DIRECT", MEMBER, true, due));
        TaskViews.TaskDetailView standalone = taskService.createStandaloneTask(LEAD,
                standaloneRequest("合法独立任务", "WeRun", MEMBER, due));
        assertNull(standalone.getProjectId());
        assertEquals("WeRun", standalone.getScope());

        TaskViews.WorkspaceView workspace = taskService.getWorkspace(MEMBER);
        assertFalse(workspace.getCanViewStats());
        assertFalse(workspace.getCanCreateWork());
        assertThat(workspace.getProjects()).extracting(TaskViews.ProjectSummaryView::getId).contains(project.getId());
        assertThat(workspace.getStandaloneTasks()).extracting(TaskViews.TaskSummaryView::getId).contains(standalone.getId());

        TaskViews.WorkspaceView leadWorkspace = taskService.getWorkspace(LEAD);
        assertTrue(leadWorkspace.getCanViewStats());
        assertTrue(leadWorkspace.getCanCreateWork());

        BusinessException ordinaryStats = assertThrows(BusinessException.class,
                () -> taskService.getStatistics(MEMBER, "WeRun", "ALL", null, null, null));
        assertEquals(403, ordinaryStats.getCode());
        BusinessException leadOtherDeptStats = assertThrows(BusinessException.class,
                () -> taskService.getStatistics(LEAD, "IcePhone", "ALL", null, null, null));
        assertEquals(403, leadOtherDeptStats.getCode());

        List<TaskViews.CandidateView> candidates = taskService.getCandidates(LEAD, project.getId());
        TaskViews.MemberView teacherCandidate = candidates.stream().map(TaskViews.CandidateView::getMember)
                .filter(m -> TEACHER.equals(m.getId())).findFirst().orElse(null);
        assertNull(teacherCandidate, "部门负责人的候选执行人不应包含教师");
        assertThat(candidates).extracting(c -> c.getMember().getId()).contains(MEMBER).doesNotContain(OTHER_MEMBER);
        assertThat(direct.getAssignee().getId()).isEqualTo(MEMBER);
    }

    @Test
    void statisticsSeparatesOverdueTypesAndExcludesCanceledItems() {
        String due = text(LocalDateTime.now().plusDays(20));
        TaskViews.ProjectDetailView project = taskService.createProject(TEACHER,
                projectRequest("统计口径项目", "WeRun", List.of(MEMBER), due));

        LocalDateTime now = LocalDateTime.now();
        TaskViews.TaskDetailView onTime = taskService.createProjectTask(TEACHER, project.getId(),
                projectTaskRequest("准时完成", "DIRECT", MEMBER, true, text(now.plusDays(4))));
        TaskViews.TaskDetailView late = taskService.createProjectTask(TEACHER, project.getId(),
                projectTaskRequest("超期后完成", "DIRECT", MEMBER, true, text(now.plusDays(3))));
        TaskViews.TaskDetailView inProgress = taskService.createProjectTask(TEACHER, project.getId(),
                projectTaskRequest("当前进行中且已逾期", "DIRECT", MEMBER, true, text(now.plusDays(4))));
        TaskViews.TaskDetailView todo = taskService.createProjectTask(TEACHER, project.getId(),
                projectTaskRequest("待开始未到期", "DIRECT", MEMBER, true, text(now.plusDays(4))));
        TaskViews.TaskDetailView canceled = taskService.createProjectTask(TEACHER, project.getId(),
                projectTaskRequest("已取消不纳入分母", "DIRECT", MEMBER, false, text(now.plusDays(4))));

        forceTaskState(onTime.getId(), "DONE", now.minusDays(1), now.minusDays(2), null);
        forceTaskState(late.getId(), "DONE", now.minusDays(1), now.minusHours(2), null);
        forceTaskState(inProgress.getId(), "IN_PROGRESS", now.minusHours(3), null, null);
        forceTaskState(todo.getId(), "TODO", now.plusDays(2), null, null);
        forceTaskState(canceled.getId(), "CANCELED", now.plusDays(2), null, "测试取消");

        TaskViews.StatisticsView stats = taskService.getStatistics(LEAD, "WeRun", "PROJECT", project.getId(),
                text(now.minusDays(2).withHour(0).withMinute(0)), text(now.plusDays(8).withHour(0).withMinute(0)));

        assertEquals("WeRun", stats.getDepartment());
        assertEquals(project.getId(), stats.getProjectId());
        assertEquals(4, stats.getValidCount());
        assertEquals(1, stats.getCanceledCount());
        assertEquals(1, stats.getTodoCount());
        assertEquals(1, stats.getInProgressCount());
        assertEquals(2, stats.getDoneCount());
        assertEquals(1, stats.getCurrentOverdueCount());
        assertEquals(1, stats.getOverdueDoneCount());
        assertEquals(0.5, stats.getCompletionRate(), 0.000001);
        assertEquals(4, stats.getItems().size());
        assertThat(stats.getItems()).extracting(TaskViews.TaskSummaryView::getId)
                .containsExactlyInAnyOrder(onTime.getId(), late.getId(), inProgress.getId(), todo.getId());
        TaskViews.TaskSummaryView lateItem = stats.getItems().stream()
                .filter(t -> late.getId().equals(t.getId())).findFirst().orElseThrow();
        assertTrue(lateItem.getOverdueDone());
        assertFalse(lateItem.getCurrentOverdue());
        TaskViews.TaskSummaryView inProgressItem = stats.getItems().stream()
                .filter(t -> inProgress.getId().equals(t.getId())).findFirst().orElseThrow();
        assertTrue(inProgressItem.getCurrentOverdue());
        assertFalse(inProgressItem.getOverdueDone());
        assertTrue(stats.getItems().stream().noneMatch(t -> canceled.getId().equals(t.getId())));

        TaskViews.StatisticsView empty = taskService.getStatistics(LEAD, "WeRun", "PROJECT", project.getId(),
                text(now.plusDays(100).withHour(0).withMinute(0)), text(now.plusDays(110).withHour(0).withMinute(0)));
        assertEquals(0, empty.getValidCount());
        assertNull(empty.getCompletionRate());
        assertTrue(empty.getItems().isEmpty());

        TaskViews.TaskDetailView detail = taskService.getTask(LEAD, late.getId());
        assertTrue(detail.getOverdueDone());
        assertFalse(detail.getCurrentOverdue());
    }

    @Test
    void versionConfirmationAndDelayTransferRecordReasons() {
        String due = text(LocalDateTime.now().plusDays(12));
        TaskViews.TaskDetailView task = taskService.createStandaloneTask(TEACHER,
                standaloneRequest("可延期可转派的任务", "WeRun", MEMBER, due));
        TaskViews.TaskDetailView started = taskService.startTask(MEMBER, task.getId(), version(task.getVersion()));

        BusinessException stale = assertThrows(BusinessException.class,
                () -> taskService.delayTask(TEACHER, task.getId(), delay(task.getVersion(), text(LocalDateTime.now().plusDays(20)), "旧版本操作")));
        assertEquals(409, stale.getCode());

        LocalDateTime extended = LocalDateTime.now().plusDays(25).withSecond(0).withNano(0);
        TaskRequests.DelayRequest delayRequest = delay(started.getVersion(), text(extended), "校方评审时间调整");
        TaskViews.TaskDetailView delayed = taskService.delayTask(TEACHER, task.getId(), delayRequest);
        assertEquals(extended, delayed.getDueAt());
        assertThat(delayed.getEvents()).anyMatch(e -> e.getEventType() != null
                && Objects.equals(e.getEventType(), "TASK_DELAYED") && "校方评审时间调整".equals(e.getReason()));

        TaskRequests.TransferRequest transfer = new TaskRequests.TransferRequest();
        transfer.setAssigneeId(LEAD);
        transfer.setReason("原执行人课程冲突，由部门负责人接手");
        transfer.setExpectedVersion(delayed.getVersion());
        TaskViews.TaskDetailView transferred = taskService.transferTask(TEACHER, task.getId(), transfer);
        assertEquals(LEAD, transferred.getAssignee().getId());
        assertEquals("TODO", transferred.getStatus());
        assertThat(transferred.getEvents()).anyMatch(e -> Objects.equals("TASK_TRANSFERRED", e.getEventType())
                && "原执行人课程冲突，由部门负责人接手".equals(e.getReason()));

        TaskRequests.ReasonRequest cancel = new TaskRequests.ReasonRequest();
        cancel.setReason("需求方向调整，取消该任务");
        cancel.setExpectedVersion(transferred.getVersion());
        TaskViews.TaskDetailView canceled = taskService.cancelTask(TEACHER, task.getId(), cancel);
        assertEquals("CANCELED", canceled.getStatus());
        assertEquals("需求方向调整，取消该任务", canceled.getCancelReason());
        assertThat(canceled.getCanceledAt()).isNotNull();

        TaskRequests.ReasonRequest reopen = new TaskRequests.ReasonRequest();
        reopen.setReason("调整后重新纳入执行");
        reopen.setExpectedVersion(canceled.getVersion());
        BusinessException reopenCanceled = assertThrows(BusinessException.class,
                () -> taskService.reopenTask(TEACHER, task.getId(), reopen));
        assertEquals(409, reopenCanceled.getCode());
    }

    @Test
    void taskIdempotencyReplaysSameTargetAndRejectsCrossTargetReuse() {
        String due = text(LocalDateTime.now().plusDays(15));
        TaskViews.ProjectDetailView projectA = taskService.createProject(
                TEACHER, projectRequest("幂等项目 A", "WeRun", List.of(LEAD, MEMBER), due));
        TaskViews.ProjectDetailView projectB = taskService.createProject(
                TEACHER, projectRequest("幂等项目 B", "WeRun", List.of(LEAD, MEMBER), due));

        TaskRequests.CreateProjectTaskRequest projectTaskReq =
                projectTaskRequest("幂等子任务", "DIRECT", MEMBER, true, due);
        projectTaskReq.setRequestId("it-shared-task-req-1");
        TaskViews.TaskDetailView first = taskService.createProjectTask(TEACHER, projectA.getId(), projectTaskReq);
        TaskViews.TaskDetailView replayed = taskService.createProjectTask(TEACHER, projectA.getId(), projectTaskReq);
        assertEquals(first.getId(), replayed.getId());

        BusinessException crossProject = assertThrows(BusinessException.class,
                () -> taskService.createProjectTask(TEACHER, projectB.getId(), projectTaskReq));
        assertEquals(409, crossProject.getCode());

        TaskRequests.CreateStandaloneTaskRequest conflictingStandalone =
                standaloneRequest("冲突独立任务", "WeRun", MEMBER, due);
        conflictingStandalone.setRequestId("it-shared-task-req-1");
        BusinessException crossType = assertThrows(BusinessException.class,
                () -> taskService.createStandaloneTask(TEACHER, conflictingStandalone));
        assertEquals(409, crossType.getCode());

        TaskRequests.CreateStandaloneTaskRequest standaloneReq =
                standaloneRequest("幂等独立任务", "WeRun", MEMBER, due);
        standaloneReq.setRequestId("it-standalone-req-1");
        TaskViews.TaskDetailView standaloneFirst = taskService.createStandaloneTask(TEACHER, standaloneReq);
        TaskViews.TaskDetailView standaloneReplayed = taskService.createStandaloneTask(TEACHER, standaloneReq);
        assertEquals(standaloneFirst.getId(), standaloneReplayed.getId());

        TaskRequests.CreateProjectTaskRequest conflictingProjectTask =
                projectTaskRequest("冲突子任务", "DIRECT", MEMBER, true, due);
        conflictingProjectTask.setRequestId("it-standalone-req-1");
        BusinessException reverseCrossType = assertThrows(BusinessException.class,
                () -> taskService.createProjectTask(TEACHER, projectA.getId(), conflictingProjectTask));
        assertEquals(409, reverseCrossType.getCode());
    }

    private int countOpenProjects() {
        Integer count = jdbcTemplate.queryForObject("SELECT COUNT(*) FROM collab_project WHERE title = ?", Integer.class, "测试项目 Alpha");
        return count == null ? 0 : count;
    }

    private void forceTaskState(String taskId, String status, LocalDateTime dueAt, LocalDateTime completedAt, String cancelReason) {
        CollabTaskEntity entity = taskMapper.selectById(taskId);
        entity.setStatus(status);
        entity.setDueAt(dueAt);
        entity.setCompletedAt(completedAt);
        if (cancelReason != null) {
            entity.setCancelReason(cancelReason);
            entity.setCanceledAt(LocalDateTime.now());
            entity.setCanceledBy(TEACHER);
        }
        taskMapper.updateById(entity);
    }

    private TaskRequests.CreateProjectRequest projectRequest(String title, String scope, List<String> participants, String due) {
        TaskRequests.CreateProjectRequest request = new TaskRequests.CreateProjectRequest();
        request.setTitle(title);
        request.setGoal("按任务书完成协作目标");
        request.setDeliverable("提交成果文档与验收链接");
        request.setDueAt(due);
        request.setScope(scope);
        request.setParticipantIds(participants);
        return request;
    }

    private TaskRequests.CreateProjectTaskRequest projectTaskRequest(String title, String mode, String assignee, boolean required, String due) {
        TaskRequests.CreateProjectTaskRequest request = new TaskRequests.CreateProjectTaskRequest();
        request.setTitle(title);
        request.setGoal("完成子任务目标");
        request.setDeliverable("提交成果说明与链接");
        request.setDueAt(due);
        request.setAssignmentMode(mode);
        request.setAssigneeId(assignee);
        request.setRequiredForClose(required);
        return request;
    }

    private TaskRequests.CreateStandaloneTaskRequest standaloneRequest(String title, String scope, String assignee, String due) {
        TaskRequests.CreateStandaloneTaskRequest request = new TaskRequests.CreateStandaloneTaskRequest();
        request.setTitle(title);
        request.setGoal("完成独立任务目标");
        request.setDeliverable("提交成果说明");
        request.setDueAt(due);
        request.setScope(scope);
        request.setAssigneeId(assignee);
        return request;
    }

    private TaskRequests.VersionRequest version(Integer expectedVersion) {
        TaskRequests.VersionRequest request = new TaskRequests.VersionRequest();
        request.setExpectedVersion(expectedVersion);
        return request;
    }

    private TaskRequests.CloseProjectRequest close(Integer expectedVersion) {
        TaskRequests.CloseProjectRequest request = new TaskRequests.CloseProjectRequest();
        request.setExpectedVersion(expectedVersion);
        return request;
    }

    private TaskRequests.DelayRequest delay(Integer expectedVersion, String due, String reason) {
        TaskRequests.DelayRequest request = new TaskRequests.DelayRequest();
        request.setExpectedVersion(expectedVersion);
        request.setDueAt(due);
        request.setReason(reason);
        return request;
    }

    private String text(LocalDateTime time) {
        return time.format(MINUTE);
    }
}
