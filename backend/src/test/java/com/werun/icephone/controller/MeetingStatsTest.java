package com.werun.icephone.controller;

import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.meeting.CancelMeetingRequest;
import com.werun.icephone.dto.meeting.MeetingStatsDTO;
import com.werun.icephone.entity.MeetingEntity;
import com.werun.icephone.entity.MeetingInviteeEntity;
import com.werun.icephone.mapper.MeetingInviteeMapper;
import com.werun.icephone.mapper.MeetingMapper;
import com.werun.icephone.service.MeetingService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.time.LocalDateTime;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class MeetingStatsTest {

    private static final String LEAD = "u_student_5";
    private static final String TEACHER = "u_teacher_1";
    private static final String STUDENT = "u_student_2";

    @Autowired
    private MeetingService meetingService;

    @Autowired
    private MeetingMapper meetingMapper;

    @Autowired
    private MeetingInviteeMapper inviteeMapper;

    private void insertPastMeeting(String id, LocalDateTime end, String output) {
        MeetingEntity meeting = MeetingEntity.builder()
                .id(id)
                .title("统计口径-" + id)
                .type("group")
                .startAt(end.minusHours(1))
                .endAt(end)
                .venue("实验楼 B402")
                .agenda("口径验证")
                .department("WeRun")
                .organizerId(LEAD)
                .organizerName("李云泽")
                .revision(1)
                .canceled(false)
                .outputContent(output)
                .build();
        meetingMapper.insert(meeting);
    }

    private void insertInvitee(String id, String meetingId, String userId, String name,
                               String response, boolean signed, String makeupState) {
        inviteeMapper.insert(MeetingInviteeEntity.builder()
                .id(id)
                .meetingId(meetingId)
                .userId(userId)
                .name(name)
                .department("WeRun")
                .response(response)
                .inviteVersion(1)
                .signedAt(signed ? LocalDateTime.now().minusDays(1) : null)
                .makeupState(makeupState)
                .build());
    }

    @Test
    @DisplayName("负责人只统计本部门：未结束会议可计场次，但不出席产出统计")
    void leadScopedToOwnDepartment() {
        MeetingStatsDTO stats = meetingService.getDepartmentStats(
                LEAD, null, LocalDate.now().minusDays(7), LocalDate.now().plusDays(7));

        assertEquals("WeRun", stats.getDepartment());
        // mt_1 进行中、mt_2 明天、mt_4 上周组会计入场次；mt_5 已取消不计
        assertEquals(3, stats.getSessions());
        assertEquals(1, stats.getFinishedSessions());
        assertEquals(2, stats.getExpectedAttendances(), "mt_4 的请假成员不计应到");
        assertTrue(stats.getItems().stream().noneMatch(i -> "IcePhone".equals(i.getDepartment())));
    }

    @Test
    @DisplayName("教师可看全部部门，已结束会议的出席与产出进入统计")
    void teacherSeesAllDepartments() {
        MeetingStatsDTO stats = meetingService.getDepartmentStats(
                TEACHER, null, LocalDate.now().minusDays(7), LocalDate.now().plusDays(7));

        assertEquals("ALL", stats.getDepartment());
        assertEquals(4, stats.getSessions());
        assertEquals(2, stats.getFinishedSessions());
        // mt_3 应到 1 签到 0，mt_4 应到 2 签到 2
        assertEquals(3, stats.getExpectedAttendances());
        assertEquals(2, stats.getNormalCheckins());
        assertEquals(Math.round(2 * 10000.0 / 3) / 10000.0, stats.getAttendanceRate());
        assertEquals(2, stats.getOutputRequired());
        assertEquals(1, stats.getOutputArchived());
    }

    @Test
    @DisplayName("统计口径为空时出席率为空值，前端显示 —")
    void emptyRangeKeepsRateNull() {
        MeetingStatsDTO stats = meetingService.getDepartmentStats(
                LEAD, null, LocalDate.now().plusMonths(2), LocalDate.now().plusMonths(2));

        assertEquals(0, stats.getSessions());
        assertEquals(0, stats.getExpectedAttendances());
        assertNull(stats.getAttendanceRate());
    }

    @Test
    @DisplayName("出席率口径：请假不计应到，正常签到与补签通过不重复计")
    void attendanceRateRules() {
        LocalDateTime end = LocalDateTime.now().minusDays(2);
        insertPastMeeting("mt_stat_1", end, "已归档成果");
        insertInvitee("mi_stat_1", "mt_stat_1", "u_student_2", "苏晓月", "accepted", true, null);
        insertInvitee("mi_stat_2", "mt_stat_1", "u_student_3", "陈皓宇", "leave", false, null);
        insertInvitee("mi_stat_3", "mt_stat_1", "u_student_4", "林嘉怡", "invited", false, "approved");

        MeetingStatsDTO stats = meetingService.getDepartmentStats(
                LEAD, null, LocalDate.now().minusDays(7), LocalDate.now());

        assertEquals(2, stats.getFinishedSessions(), "mt_4 与 mt_stat_1 都已结束");
        assertEquals(4, stats.getExpectedAttendances(), "请假者不计应到，未回应仍计入");
        assertEquals(3, stats.getNormalCheckins());
        assertEquals(1, stats.getMakeupCheckins());
        assertEquals(1.0, stats.getAttendanceRate());
        assertEquals(2, stats.getOutputRequired());
        assertEquals(2, stats.getOutputArchived());
    }

    @Test
    @DisplayName("取消会议不计场次，也不进出席与产出统计")
    void canceledMeetingExcluded() {
        int before = meetingService.getDepartmentStats(
                LEAD, null, LocalDate.now().minusDays(7), LocalDate.now().plusDays(7)).getSessions();

        meetingService.cancel("mt_2", LEAD, CancelMeetingRequest.builder().reason("场地冲突").build());

        MeetingStatsDTO stats = meetingService.getDepartmentStats(
                LEAD, null, LocalDate.now().minusDays(7), LocalDate.now().plusDays(7));
        assertEquals(before - 1, stats.getSessions());
        assertTrue(stats.getItems().stream()
                .filter(i -> "mt_2".equals(i.getId()))
                .allMatch(MeetingStatsDTO.Item::isCanceled));
    }

    @Test
    @DisplayName("教师显式传 ALL 等于两部门合并")
    void teacherExplicitAll() {
        MeetingStatsDTO all = meetingService.getDepartmentStats(
                TEACHER, "ALL", LocalDate.now().minusDays(7), LocalDate.now().plusDays(7));
        MeetingStatsDTO weRun = meetingService.getDepartmentStats(
                TEACHER, "WeRun", LocalDate.now().minusDays(7), LocalDate.now().plusDays(7));

        assertEquals("ALL", all.getDepartment());
        assertEquals("WeRun", weRun.getDepartment());
        assertTrue(all.getSessions() >= weRun.getSessions());
    }

    @Test
    @DisplayName("学生无统计权限，负责人不能查其他部门")
    void permissionRules() {
        BusinessException student = assertThrows(BusinessException.class,
                () -> meetingService.getDepartmentStats(STUDENT, null, null, null));
        assertEquals(403, student.getCode());

        BusinessException crossDept = assertThrows(BusinessException.class,
                () -> meetingService.getDepartmentStats(LEAD, "IcePhone", null, null));
        assertEquals(403, crossDept.getCode());

        BusinessException badRange = assertThrows(BusinessException.class,
                () -> meetingService.getDepartmentStats(LEAD, null,
                        LocalDate.now(), LocalDate.now().minusDays(3)));
        assertEquals(400, badRange.getCode());
    }
}
