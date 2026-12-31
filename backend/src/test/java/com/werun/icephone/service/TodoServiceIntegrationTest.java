package com.werun.icephone.service;

import com.werun.icephone.dto.meeting.CreateMeetingRequest;
import com.werun.icephone.dto.meeting.MeetingDTO;
import com.werun.icephone.dto.task.TaskRequests;
import com.werun.icephone.dto.task.TaskViews;
import com.werun.icephone.dto.todo.TodoViews;
import com.werun.icephone.entity.CollabTaskEventEntity;
import com.werun.icephone.mapper.CollabTaskEventMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class TodoServiceIntegrationTest {

    private static final String LEAD = "u_student_5";
    private static final String MEMBER = "u_student_2";
    private static final String OTHER_MEMBER = "u_student_3";
    private static final String TEACHER = "u_teacher_1";
    private static final ZoneId ORG_ZONE = ZoneId.of("Asia/Shanghai");
    private static final DateTimeFormatter MINUTE = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm");

    @Autowired
    private TodoService todoService;
    @Autowired
    private TaskService taskService;
    @Autowired
    private MeetingService meetingService;
    @Autowired
    private CollabTaskEventMapper eventMapper;
    @Autowired
    private JdbcTemplate jdbcTemplate;

    @BeforeEach
    void setupLead() {
        jdbcTemplate.update("UPDATE sys_user SET is_department_lead = TRUE WHERE id = ?", LEAD);
    }

    @Test
    void inProgressTaskWithoutDueSoonIsIncludedAndHistoryTracksRevokedAccess() {
        LocalDateTime futureDue = LocalDateTime.now(ORG_ZONE).plusDays(10);
        TaskRequests.CreateStandaloneTaskRequest create = new TaskRequests.CreateStandaloneTaskRequest();
        create.setTitle("远期进行中任务");
        create.setGoal("验证非临期进行中任务也会出现在待办");
        create.setDeliverable("测试报告");
        create.setDueAt(futureDue.format(MINUTE));
        create.setScope("WeRun");
        create.setAssigneeId(MEMBER);
        TaskViews.TaskDetailView task = taskService.createStandaloneTask(LEAD, create);

        // 刚分派为待执行
        TodoViews.TodoSummaryView initial = todoService.getTodos(MEMBER, "pending", "soon");
        assertThat(initial.getItems())
                .anySatisfy(i -> {
                    assertThat(i.getTargetId()).isEqualTo(task.getId());
                    assertThat(i.getTag()).isEqualTo("待执行");
                });
        assertThat(initial.getCanUseTimetable()).isTrue();
        assertThat(initial.getCanViewAvailability()).isTrue();

        // 开始执行后变成远期 IN_PROGRESS，仍应留在待办中且标签为「进行中」
        TaskRequests.VersionRequest start = new TaskRequests.VersionRequest();
        start.setExpectedVersion(task.getVersion());
        TaskViews.TaskDetailView started = taskService.startTask(MEMBER, task.getId(), start);

        TodoViews.TodoSummaryView inProgressView = todoService.getTodos(MEMBER, "pending", "soon");
        assertThat(inProgressView.getItems())
                .anySatisfy(i -> {
                    assertThat(i.getTargetId()).isEqualTo(task.getId());
                    assertThat(i.getTag()).isEqualTo("进行中");
                });

        // 转派给其他人后，原执行人「已处理」历史保留记录但 canOpenDetail=false
        TaskRequests.TransferRequest transfer = new TaskRequests.TransferRequest();
        transfer.setExpectedVersion(started.getVersion());
        transfer.setAssigneeId("u_student_1");
        transfer.setReason("工作量调整");
        taskService.transferTask(LEAD, task.getId(), transfer);

        TodoViews.TodoSummaryView afterTransferPending = todoService.getTodos(MEMBER, "pending", "soon");
        assertThat(afterTransferPending.getItems())
                .noneMatch(i -> task.getId().equals(i.getTargetId()));

        TodoViews.TodoSummaryView afterTransferDone = todoService.getTodos(MEMBER, "done", "recent");
        assertThat(afterTransferDone.getItems())
                .anySatisfy(i -> {
                    assertThat(i.getTargetId()).isEqualTo(task.getId());
                    assertThat(i.getTag()).isEqualTo("开始执行");
                    assertThat(i.getCanOpenDetail()).isFalse();
                });
    }

    @Test
    void teacherSeesReviewAndMeetingTodosWithoutTimetableEntry() {
        LocalDateTime due = LocalDateTime.now(ORG_ZONE).plusDays(2);
        TaskRequests.CreateStandaloneTaskRequest create = new TaskRequests.CreateStandaloneTaskRequest();
        create.setTitle("待教师审核任务");
        create.setGoal("验证审核待办聚合");
        create.setDeliverable("交付链接");
        create.setDueAt(due.format(MINUTE));
        create.setScope("IcePhone");
        create.setAssigneeId(OTHER_MEMBER);
        TaskViews.TaskDetailView task = taskService.createStandaloneTask(TEACHER, create);

        TaskRequests.VersionRequest start = new TaskRequests.VersionRequest();
        start.setExpectedVersion(task.getVersion());
        TaskViews.TaskDetailView started = taskService.startTask(OTHER_MEMBER, task.getId(), start);

        TaskRequests.SubmitRequest submit = new TaskRequests.SubmitRequest();
        submit.setExpectedVersion(started.getVersion());
        submit.setSummary("已完成联调验证");
        taskService.submitTask(OTHER_MEMBER, task.getId(), submit);

        // 同时创建一场未开始的会议，验证受邀者待回应
        CreateMeetingRequest meetingReq = new CreateMeetingRequest();
        meetingReq.setTitle("接口评审会");
        meetingReq.setType("group");
        meetingReq.setDepartment("WeRun");
        meetingReq.setStartAt(LocalDateTime.now(ORG_ZONE).plusDays(1));
        meetingReq.setEndAt(LocalDateTime.now(ORG_ZONE).plusDays(1).plusHours(1));
        meetingReq.setVenue("实验楼 B402");
        meetingReq.setAgenda("评审待办接口");
        meetingReq.setInviteeIds(List.of(MEMBER));
        MeetingDTO meeting = meetingService.createMeeting(TEACHER, meetingReq);

        TodoViews.TodoSummaryView teacherTodos = todoService.getTodos(TEACHER, "pending", "soon");
        assertThat(teacherTodos.getCanUseTimetable()).isFalse();
        assertThat(teacherTodos.getCanViewAvailability()).isTrue();
        assertThat(teacherTodos.getItems())
                .anySatisfy(i -> {
                    assertThat(i.getTargetId()).isEqualTo(task.getId());
                    assertThat(i.getTag()).isEqualTo("待审核");
                    assertThat(i.getDetail()).contains("提交人：");
                });

        TodoViews.TodoSummaryView memberTodos = todoService.getTodos(MEMBER, "pending", "soon");
        assertThat(memberTodos.getItems())
                .anySatisfy(i -> {
                    assertThat(i.getTargetId()).isEqualTo(meeting.getId());
                    assertThat(i.getTag()).isEqualTo("待回应");
                    assertThat(i.getTimeLabel()).isEqualTo("会议开始");
                });
    }

    @Test
    void doneHistoryFiltersInSqlBeforeLimitAndAggregatesClaims() {
        // 创建项目 + 开放认领子任务并提交认领申请，验证「认领待审批」聚合
        LocalDateTime due = LocalDateTime.now(ORG_ZONE).plusDays(5);
        TaskRequests.CreateProjectRequest projReq = new TaskRequests.CreateProjectRequest();
        projReq.setTitle("认领聚合项目");
        projReq.setGoal("验证认领待审批聚合");
        projReq.setDeliverable("交付件");
        projReq.setDueAt(due.format(MINUTE));
        projReq.setScope("WeRun");
        projReq.setParticipantIds(List.of(MEMBER));
        TaskViews.ProjectDetailView project = taskService.createProject(LEAD, projReq);

        TaskRequests.CreateProjectTaskRequest subReq = new TaskRequests.CreateProjectTaskRequest();
        subReq.setTitle("开放认领子任务");
        subReq.setGoal("测试认领");
        subReq.setDeliverable("记录");
        subReq.setDueAt(due.format(MINUTE));
        subReq.setAssignmentMode("CLAIM");
        subReq.setRequiredForClose(false);
        TaskViews.TaskDetailView claimTask = taskService.createProjectTask(LEAD, project.getId(), subReq);
        taskService.applyClaim(MEMBER, claimTask.getId(), new TaskRequests.ClaimApplyRequest());

        TodoViews.TodoSummaryView leadPending = todoService.getTodos(LEAD, "pending", "soon");
        assertThat(leadPending.getItems())
                .anySatisfy(i -> {
                    assertThat(i.getTargetId()).isEqualTo(claimTask.getId());
                    assertThat(i.getTag()).isEqualTo("认领待审批");
                    assertThat(i.getDetail()).isEqualTo("1 条待处理申请");
                });

        // 在 LEAD 下插入 1 条真实已处理事件 + 105 条更晚的非待办事件（TASK_CREATED），确认 SQL 先过滤再 LIMIT 不会挤出真实记录
        eventMapper.insert(CollabTaskEventEntity.builder()
                .id("evt_real_1")
                .taskId(claimTask.getId())
                .projectId(project.getId())
                .eventType("TASK_APPROVED")
                .actorId(LEAD)
                .createdAt(LocalDateTime.now(ORG_ZONE).minusMinutes(500))
                .build());
        for (int i = 0; i < 105; i++) {
            eventMapper.insert(CollabTaskEventEntity.builder()
                    .id("evt_noise_" + i)
                    .taskId(claimTask.getId())
                    .projectId(project.getId())
                    .eventType("TASK_CREATED")
                    .actorId(LEAD)
                    .createdAt(LocalDateTime.now(ORG_ZONE).minusMinutes(i))
                    .build());
        }

        TodoViews.TodoSummaryView leadDone = todoService.getTodos(LEAD, "done", "recent");
        assertThat(leadDone.getItems())
                .anySatisfy(i -> {
                    assertThat(i.getKey()).isEqualTo("done:task:evt_real_1");
                    assertThat(i.getTag()).isEqualTo("审核通过");
                });
    }
}
