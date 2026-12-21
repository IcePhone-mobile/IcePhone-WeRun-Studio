package com.werun.icephone.controller;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.meeting.CreateMeetingRequest;
import com.werun.icephone.dto.meeting.MeetingDTO;
import com.werun.icephone.dto.meeting.RescheduleMeetingRequest;
import com.werun.icephone.dto.meeting.RespondMeetingRequest;
import com.werun.icephone.entity.MeetingEntity;
import com.werun.icephone.entity.MeetingInviteeEntity;
import com.werun.icephone.entity.MeetingLogEntity;
import com.werun.icephone.entity.NotificationEventEntity;
import com.werun.icephone.mapper.MeetingInviteeMapper;
import com.werun.icephone.mapper.MeetingLogMapper;
import com.werun.icephone.mapper.MeetingMapper;
import com.werun.icephone.mapper.NotificationEventMapper;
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
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class MeetingRulesTest {

    private static final String LEAD = "u_student_5";
    private static final String INVITED = "u_student_2";
    private static final String LEAVE = "u_student_1";

    @Autowired
    private MeetingService meetingService;

    @Autowired
    private NotificationService notificationService;

    @Autowired
    private NotificationEventMapper notificationEventMapper;

    @Autowired
    private MeetingMapper meetingMapper;

    @Autowired
    private MeetingInviteeMapper inviteeMapper;

    @Autowired
    private MeetingLogMapper meetingLogMapper;

    private String insertOngoingMeeting(boolean canceled) {
        LocalDateTime now = LocalDateTime.now();
        MeetingEntity meeting = MeetingEntity.builder()
                .id("mt_rule_" + (canceled ? "canceled" : "ongoing"))
                .title("规则校验会议")
                .type("group")
                .startAt(now.minusMinutes(10))
                .endAt(now.plusMinutes(20))
                .venue("实验楼 B402")
                .agenda("签到与回应规则")
                .department("WeRun")
                .organizerId(LEAD)
                .organizerName("周知远")
                .revision(1)
                .canceled(canceled)
                .build();
        meetingMapper.insert(meeting);
        inviteeMapper.insert(MeetingInviteeEntity.builder()
                .id("mi_rule_1")
                .meetingId(meeting.getId())
                .userId(INVITED)
                .name("苏晓月")
                .department("WeRun")
                .response("invited")
                .inviteVersion(1)
                .build());
        return meeting.getId();
    }

    private long logCount(String meetingId, String label) {
        return meetingLogMapper.selectCount(new LambdaQueryWrapper<MeetingLogEntity>()
                .eq(MeetingLogEntity::getMeetingId, meetingId)
                .eq(MeetingLogEntity::getLabel, label));
    }

    @Test
    @DisplayName("未接受邀请的成员不能签到")
    void checkInRequiresAcceptedInvitation() {
        String meetingId = insertOngoingMeeting(false);

        BusinessException ex = assertThrows(BusinessException.class,
                () -> meetingService.checkIn(meetingId, INVITED));
        assertEquals(400, ex.getCode());
        assertEquals("请先接受邀请再签到", ex.getMessage());

        meetingService.respond(meetingId, INVITED,
                RespondMeetingRequest.builder().action("accept").build());
        MeetingDTO signed = meetingService.checkIn(meetingId, INVITED);
        assertNotNull(signed.getInvitees().get(0).getSignedAt());
    }

    @Test
    @DisplayName("重复接受邀请不产生新的变更记录")
    void duplicateAcceptIsIdempotent() {
        String meetingId = insertOngoingMeeting(false);

        meetingService.respond(meetingId, INVITED,
                RespondMeetingRequest.builder().action("accept").build());
        long afterFirst = logCount(meetingId, "接受会议邀请");
        assertEquals(1, afterFirst);

        meetingService.respond(meetingId, INVITED,
                RespondMeetingRequest.builder().action("accept").build());
        assertEquals(afterFirst, logCount(meetingId, "接受会议邀请"));
    }

    @Test
    @DisplayName("已取消的会议不能再回应邀请")
    void canceledMeetingRejectsResponse() {
        String meetingId = insertOngoingMeeting(true);

        BusinessException ex = assertThrows(BusinessException.class,
                () -> meetingService.respond(meetingId, INVITED,
                        RespondMeetingRequest.builder().action("accept").build()));
        assertEquals(400, ex.getCode());
        assertEquals("会议已取消", ex.getMessage());
    }

    @Test
    @DisplayName("同一次填表重复提交只创建一场会议")
    void createMeetingIsIdempotentByRequestId() {
        LocalDateTime start = LocalDateTime.now().plusDays(2);

        CreateMeetingRequest request = CreateMeetingRequest.builder()
                .title("幂等校验会议")
                .type("group")
                .startAt(start)
                .endAt(start.plusHours(1))
                .venue("实验楼 B402")
                .agenda("重复提交只保留一场")
                .requestId("req-rule-idem-1")
                .inviteeIds(List.of(INVITED))
                .build();

        MeetingDTO first = meetingService.createMeeting(LEAD, request);
        MeetingDTO second = meetingService.createMeeting(LEAD, request);

        assertEquals(first.getId(), second.getId());
        assertEquals(1, meetingMapper.selectCount(new LambdaQueryWrapper<MeetingEntity>()
                .eq(MeetingEntity::getTitle, "幂等校验会议")));
        assertEquals(1, inviteeMapper.selectCount(new LambdaQueryWrapper<MeetingInviteeEntity>()
                .eq(MeetingInviteeEntity::getMeetingId, first.getId())));
    }

    @Test
    @DisplayName("改期时间与当前安排相同应被拒绝")
    void rescheduleRejectsSameSchedule() {
        LocalDateTime start = LocalDateTime.now().plusDays(3);
        String meetingId = insertUpcomingMeeting(start, start.plusHours(1));

        BusinessException ex = assertThrows(BusinessException.class,
                () -> meetingService.reschedule(meetingId, LEAD, RescheduleMeetingRequest.builder()
                        .startAt(start)
                        .endAt(start.plusHours(1))
                        .reason("想换个时间")
                        .build()));
        assertEquals(400, ex.getCode());
        assertEquals("新时间与当前安排相同，无需改期", ex.getMessage());
    }

    @Test
    @DisplayName("改期后请假者的旧邀请通知失效且不再收到新通知")
    void rescheduleRevokesLeaveeOldNotification() {
        LocalDateTime start = LocalDateTime.now().plusDays(4);
        String meetingId = insertUpcomingMeeting(start, start.plusHours(1));
        notificationService.publishMeetingInvited(meetingId, 1, List.of(INVITED, LEAVE));

        meetingService.respond(meetingId, LEAVE,
                RespondMeetingRequest.builder().action("leave").reason("课程冲突").build());
        meetingService.reschedule(meetingId, LEAD, RescheduleMeetingRequest.builder()
                .startAt(start.plusDays(1))
                .endAt(start.plusDays(1).plusHours(1))
                .reason("场地冲突")
                .build());

        assertEquals(0, notificationEventMapper.selectCount(
                new LambdaQueryWrapper<NotificationEventEntity>()
                        .eq(NotificationEventEntity::getObjectId, meetingId)
                        .eq(NotificationEventEntity::getRecipientId, LEAVE)
                        .eq(NotificationEventEntity::getStatus, "pending")));
        assertEquals(1, notificationEventMapper.selectCount(
                new LambdaQueryWrapper<NotificationEventEntity>()
                        .eq(NotificationEventEntity::getObjectId, meetingId)
                        .eq(NotificationEventEntity::getRecipientId, LEAVE)
                        .eq(NotificationEventEntity::getStatus, "revoked")));
        assertEquals(1, notificationEventMapper.selectCount(
                new LambdaQueryWrapper<NotificationEventEntity>()
                        .eq(NotificationEventEntity::getObjectId, meetingId)
                        .eq(NotificationEventEntity::getRecipientId, INVITED)
                        .eq(NotificationEventEntity::getEventType, "MEETING_RESCHEDULED")
                        .eq(NotificationEventEntity::getStatus, "pending")));
    }

    private String insertUpcomingMeeting(LocalDateTime start, LocalDateTime end) {
        String meetingId = "mt_rule_" + start.toLocalDate() + "_" + start.getHour();
        MeetingEntity meeting = MeetingEntity.builder()
                .id(meetingId)
                .title("改期校验会议")
                .type("group")
                .startAt(start)
                .endAt(end)
                .venue("实验楼 B402")
                .agenda("改期规则")
                .department("WeRun")
                .organizerId(LEAD)
                .organizerName("周知远")
                .revision(1)
                .canceled(false)
                .build();
        meetingMapper.insert(meeting);
        inviteeMapper.insert(MeetingInviteeEntity.builder()
                .id(meetingId + "_a")
                .meetingId(meetingId)
                .userId(INVITED)
                .name("苏晓月")
                .department("WeRun")
                .response("invited")
                .inviteVersion(1)
                .build());
        inviteeMapper.insert(MeetingInviteeEntity.builder()
                .id(meetingId + "_b")
                .meetingId(meetingId)
                .userId(LEAVE)
                .name("李云泽")
                .department("WeRun")
                .response("invited")
                .inviteVersion(1)
                .build());
        return meetingId;
    }
}
