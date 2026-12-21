package com.werun.icephone.dto.meeting;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 会议对外视图，字段与移动端 MeetingModel 对齐
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class MeetingDTO {

    private String id;
    private String title;

    /**
     * group / internal / exchange
     */
    private String type;

    private LocalDateTime startAt;
    private LocalDateTime endAt;
    private String venue;
    private String agenda;
    private String department;
    private String organizerId;
    private String organizerName;
    private Integer revision;
    private Boolean canceled;
    private String cancelReason;
    private List<InviteeDTO> invitees;
    private OutputDTO output;
    private List<LogDTO> logs;

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class InviteeDTO {
        private String userId;
        private String name;
        private String department;
        private String response;
        private String leaveReason;
        private Integer inviteVersion;
        private LocalDateTime signedAt;
        private MakeupDTO makeup;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class MakeupDTO {
        private String reason;
        private LocalDateTime requestedAt;
        private String state;
        private String decidedBy;
        private String decisionReason;
        private LocalDateTime decidedAt;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class OutputDTO {
        private String content;
        private String minutes;
        private String actions;
        private String submittedBy;
        private LocalDateTime submittedAt;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class LogDTO {
        private String label;
        private String detail;
        private String actorId;
        private String actorName;
        private LocalDateTime time;
    }
}
