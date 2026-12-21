package com.werun.icephone.service;

import com.werun.icephone.dto.meeting.ApplyMakeupRequest;
import com.werun.icephone.dto.meeting.CancelMeetingRequest;
import com.werun.icephone.dto.meeting.CreateMeetingRequest;
import com.werun.icephone.dto.meeting.MakeupDecisionRequest;
import com.werun.icephone.dto.meeting.MeetingDTO;
import com.werun.icephone.dto.meeting.MeetingMemberDTO;
import com.werun.icephone.dto.meeting.RescheduleMeetingRequest;
import com.werun.icephone.dto.meeting.RespondMeetingRequest;
import com.werun.icephone.dto.meeting.MeetingStatsDTO;
import com.werun.icephone.dto.meeting.SubmitMeetingOutputRequest;

import java.time.LocalDate;
import java.util.List;

public interface MeetingService {

    List<MeetingDTO> listMeetings(String currentUserId);

    MeetingDTO getMeeting(String meetingId, String currentUserId);

    MeetingDTO createMeeting(String currentUserId, CreateMeetingRequest request);

    List<MeetingMemberDTO> listAssignableMembers(String currentUserId);

    MeetingDTO respond(String meetingId, String currentUserId, RespondMeetingRequest request);

    MeetingDTO checkIn(String meetingId, String currentUserId);

    MeetingDTO applyMakeup(String meetingId, String currentUserId, ApplyMakeupRequest request);

    MeetingDTO decideMakeup(String meetingId, String targetUserId, String currentUserId,
                            MakeupDecisionRequest request);

    MeetingDTO reschedule(String meetingId, String currentUserId, RescheduleMeetingRequest request);

    MeetingDTO cancel(String meetingId, String currentUserId, CancelMeetingRequest request);

    MeetingDTO submitOutput(String meetingId, String currentUserId, SubmitMeetingOutputRequest request);

    /** 部门内会议统计：负责人限本部门，教师可指定部门或全部 */
    MeetingStatsDTO getDepartmentStats(String currentUserId, String department, LocalDate from, LocalDate to);
}
