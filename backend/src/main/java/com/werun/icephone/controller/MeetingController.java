package com.werun.icephone.controller;

import com.werun.icephone.common.api.Result;
import com.werun.icephone.common.security.UserContext;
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
import com.werun.icephone.service.MeetingService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.time.LocalDate;
import java.util.List;

@Tag(name = "会议预约模块", description = "会议发起、邀请回应、签到补签、改期取消与会后产出归档")
@RestController
@RequestMapping("/api/meetings")
@RequiredArgsConstructor
public class MeetingController {

    private final MeetingService meetingService;

    @Operation(summary = "获取会议列表 (负责人看本部门，教师看全部，学生看本人相关)")
    @GetMapping
    public Result<List<MeetingDTO>> listMeetings() {
        return Result.success(meetingService.listMeetings(UserContext.getUserId()));
    }

    @Operation(summary = "获取会议详情")
    @GetMapping("/{id}")
    public Result<MeetingDTO> getMeeting(@PathVariable("id") String id) {
        return Result.success(meetingService.getMeeting(id, UserContext.getUserId()));
    }

    @Operation(summary = "发起会议预约")
    @PostMapping
    public Result<MeetingDTO> createMeeting(@Valid @RequestBody CreateMeetingRequest request) {
        MeetingDTO created = meetingService.createMeeting(UserContext.getUserId(), request);
        return Result.success(created, "会议邀请已发出");
    }

    @Operation(summary = "部门内会议统计 (负责人限本部门，教师可看全部，按开始日期筛选)")
    @GetMapping("/stats")
    public Result<MeetingStatsDTO> departmentStats(
            @RequestParam(value = "department", required = false) String department,
            @RequestParam(value = "from", required = false)
            @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(value = "to", required = false)
            @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to) {
        return Result.success(meetingService.getDepartmentStats(
                UserContext.getUserId(), department, from, to));
    }

    @Operation(summary = "获取可邀请成员 (不含自己与管理员/教师)")
    @GetMapping("/members")
    public Result<List<MeetingMemberDTO>> listAssignableMembers() {
        return Result.success(meetingService.listAssignableMembers(UserContext.getUserId()));
    }

    @Operation(summary = "接受邀请或登记请假")
    @PostMapping("/{id}/respond")
    public Result<MeetingDTO> respond(@PathVariable("id") String id,
                                     @Valid @RequestBody RespondMeetingRequest request) {
        return Result.success(meetingService.respond(id, UserContext.getUserId(), request));
    }

    @Operation(summary = "会议签到 (仅签到窗口内)")
    @PostMapping("/{id}/checkin")
    public Result<MeetingDTO> checkIn(@PathVariable("id") String id) {
        return Result.success(meetingService.checkIn(id, UserContext.getUserId()), "签到成功");
    }

    @Operation(summary = "申请补签 (会议结束后)")
    @PostMapping("/{id}/makeup")
    public Result<MeetingDTO> applyMakeup(@PathVariable("id") String id,
                                          @Valid @RequestBody ApplyMakeupRequest request) {
        return Result.success(meetingService.applyMakeup(id, UserContext.getUserId(), request));
    }

    @Operation(summary = "补签审批 (仅管理者)")
    @PostMapping("/{id}/makeup/{userId}/decide")
    public Result<MeetingDTO> decideMakeup(@PathVariable("id") String id,
                                           @PathVariable("userId") String userId,
                                           @Valid @RequestBody MakeupDecisionRequest request) {
        return Result.success(meetingService.decideMakeup(id, userId, UserContext.getUserId(), request));
    }

    @Operation(summary = "会议改期 (仅管理者，未开始)")
    @PostMapping("/{id}/reschedule")
    public Result<MeetingDTO> reschedule(@PathVariable("id") String id,
                                         @Valid @RequestBody RescheduleMeetingRequest request) {
        return Result.success(meetingService.reschedule(id, UserContext.getUserId(), request));
    }

    @Operation(summary = "取消会议 (仅管理者，未开始)")
    @PostMapping("/{id}/cancel")
    public Result<MeetingDTO> cancel(@PathVariable("id") String id,
                                     @Valid @RequestBody CancelMeetingRequest request) {
        return Result.success(meetingService.cancel(id, UserContext.getUserId(), request));
    }

    @Operation(summary = "提交会后产出并归档 (仅管理者，已结束，不可覆盖)")
    @PostMapping("/{id}/output")
    public Result<MeetingDTO> submitOutput(@PathVariable("id") String id,
                                           @Valid @RequestBody SubmitMeetingOutputRequest request) {
        return Result.success(meetingService.submitOutput(id, UserContext.getUserId(), request),
                "产出已归档");
    }
}
