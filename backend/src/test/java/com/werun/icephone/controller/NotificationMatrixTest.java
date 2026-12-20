package com.werun.icephone.controller;

import com.werun.icephone.dto.meeting.CreateMeetingRequest;
import com.werun.icephone.dto.meeting.RescheduleMeetingRequest;
import com.werun.icephone.dto.meeting.RespondMeetingRequest;
import com.werun.icephone.dto.meeting.CancelMeetingRequest;
import com.werun.icephone.dto.meeting.MeetingDTO;
import com.werun.icephone.dto.notification.NotificationDTO;
import com.werun.icephone.dto.notification.NotificationListDTO;
import com.werun.icephone.service.MeetingService;
import com.werun.icephone.service.NotificationService;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.List;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class NotificationMatrixTest {

    private static final String TEACHER = "u_teacher_1";
    private static final String LEAD = "u_student_5";
    private static final String STUDENT_A = "u_student_2";
    private static final String STUDENT_B = "u_student_3";

    @Autowired
    private MeetingService meetingService;

    @Autowired
    private NotificationService notificationService;

    private MeetingDTO createMeeting(String title, List<String> inviteeIds) {
        LocalDateTime start = LocalDateTime.now().plusDays(3);
        return meetingService.createMeeting(TEACHER, CreateMeetingRequest.builder()
                .title(title)
                .type("group")
                .startAt(start)
                .endAt(start.plusHours(1))
                .venue("实验楼 B402")
                .agenda("通知矩阵自测")
                .department("WeRun")
                .inviteeIds(inviteeIds)
                .build());
    }

    private List<NotificationDTO> visible(String userId) {
        return notificationService.list(userId, false).getItems();
    }

    @Test
    @DisplayName("会议创建后每个受邀成员一条邀请通知，组织者自己不收")
    void invitedOnlyGoesToInvitees() {
        MeetingDTO meeting = createMeeting("通知矩阵-邀请", List.of(STUDENT_A, STUDENT_B));

        List<NotificationDTO> forA = visible(STUDENT_A).stream()
                .filter(n -> n.getObjectId().equals(meeting.getId())).toList();
        assertEquals(1, forA.size());
        assertEquals("MEETING_INVITED", forA.get(0).getEventType());
        assertEquals("你收到一条会议邀请", forA.get(0).getTitle());
        assertEquals("打开 IcePhone 查看会议信息并回应。", forA.get(0).getBody());
        assertEquals("meeting/" + meeting.getId(), forA.get(0).getRoute());
        // 通知不带会议名称与地点，避免锁屏泄露
        assertTrue(forA.get(0).getBody().indexOf("实验楼") < 0);

        assertTrue(visible(TEACHER).stream().noneMatch(n -> n.getObjectId().equals(meeting.getId())));
    }

    @Test
    @DisplayName("改期只给需要重新确认的人发新版通知，旧版自动失效")
    void rescheduleReplacesOldNotification() {
        MeetingDTO meeting = createMeeting("通知矩阵-改期", List.of(STUDENT_A, STUDENT_B));
        // B 先请假，改期时不应再被打扰
        meetingService.respond(meeting.getId(), STUDENT_B,
                RespondMeetingRequest.builder().action("leave").reason("课程冲突").build());

        LocalDateTime start = LocalDateTime.now().plusDays(5);
        meetingService.reschedule(meeting.getId(), LEAD, RescheduleMeetingRequest.builder()
                .startAt(start)
                .endAt(start.plusHours(1))
                .reason("老师出差")
                .build());

        List<NotificationDTO> forA = visible(STUDENT_A).stream()
                .filter(n -> n.getObjectId().equals(meeting.getId())).toList();
        assertEquals(1, forA.size());
        assertEquals("MEETING_RESCHEDULED", forA.get(0).getEventType());
        assertEquals(2, forA.get(0).getObjectVersion());

        List<NotificationDTO> forB = visible(STUDENT_B).stream()
                .filter(n -> n.getObjectId().equals(meeting.getId())).toList();
        // 已请假者不会收到新通知，旧安排的邀请也不能继续留在待处理列表
        assertEquals(0, forB.size());
    }

    @Test
    @DisplayName("同一事件重复提交不产生第二条通知")
    void publishIsIdempotent() {
        MeetingDTO meeting = createMeeting("通知矩阵-幂等", List.of(STUDENT_A));
        int before = visible(STUDENT_A).stream()
                .filter(n -> n.getObjectId().equals(meeting.getId())).toList().size();

        notificationService.publishMeetingInvited(meeting.getId(), 1, List.of(STUDENT_A));
        notificationService.publishMeetingInvited(meeting.getId(), 1, List.of(STUDENT_A));

        int after = visible(STUDENT_A).stream()
                .filter(n -> n.getObjectId().equals(meeting.getId())).toList().size();
        assertEquals(before, after);
        assertEquals(1, before);
    }

    @Test
    @DisplayName("取消会议撤回未读提醒，且不新增系统通知")
    void cancelRevokesWithoutNewNotification() {
        MeetingDTO meeting = createMeeting("通知矩阵-取消", List.of(STUDENT_A));
        int before = visible(STUDENT_A).size();

        meetingService.cancel(meeting.getId(), LEAD,
                CancelMeetingRequest.builder().reason("场地被占用").build());

        List<NotificationDTO> forA = visible(STUDENT_A);
        assertTrue(forA.stream().noneMatch(n -> n.getObjectId().equals(meeting.getId())));
        assertEquals(before - 1, forA.size());
        assertEquals(0, visible(STUDENT_A).stream()
                .filter(n -> "revoked".equals(n.getStatus())).count());
    }

    @Test
    @DisplayName("已读状态独立于待办，读别人的通知被拒绝")
    void markReadAndOwnership() {
        MeetingDTO meeting = createMeeting("通知矩阵-已读", List.of(STUDENT_A));
        NotificationDTO notification = visible(STUDENT_A).stream()
                .filter(n -> n.getObjectId().equals(meeting.getId())).findFirst().orElseThrow();

        notificationService.markRead(notification.getId(), STUDENT_A);
        NotificationDTO read = visible(STUDENT_A).stream()
                .filter(n -> n.getId().equals(notification.getId())).findFirst().orElseThrow();
        assertEquals("read", read.getStatus());
        assertEquals(0, notificationService.list(STUDENT_A, true).getItems().stream()
                .filter(n -> n.getId().equals(notification.getId())).count());

        long unreadBefore = notificationService.list(STUDENT_B, true).getUnreadCount();
        com.werun.icephone.common.exception.BusinessException ex = assertThrows(
                com.werun.icephone.common.exception.BusinessException.class,
                () -> notificationService.markRead(notification.getId(), STUDENT_B));
        assertEquals(403, ex.getCode());
        assertEquals(unreadBefore, notificationService.list(STUDENT_B, true).getUnreadCount());
    }
}
