package com.werun.icephone.dto.task;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 任务模块只读视图。所有时间均为组织时区 Asia/Shanghai 的本地时间，不带设备时区偏移。
 */
public final class TaskViews {

    private TaskViews() {
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class MemberView {
        private String id;
        private String name;
        private String role;
        private String organization;
        private String department;
        private Boolean departmentLead;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class CandidateView {
        private MemberView member;
        private Boolean inProject;
        private Boolean willJoinProject;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class ProgressView {
        private Integer validCount;
        private Integer doneCount;
        private Double rate;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class ProjectSummaryView {
        private String id;
        private String title;
        private String scope;
        private String status;
        private Boolean closed;
        private LocalDateTime closedAt;
        private LocalDateTime dueAt;
        private LocalDateTime createdAt;
        private Boolean canManage;
        private Boolean isParticipant;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class ProjectDetailView {
        private String id;
        private String title;
        private String scope;
        private String status;
        private Boolean closed;
        private LocalDateTime closedAt;
        private LocalDateTime dueAt;
        private String goal;
        private String deliverable;
        private MemberView createdBy;
        private LocalDateTime createdAt;
        private LocalDateTime updatedAt;
        private Integer version;
        private Boolean canManage;
        private Boolean isParticipant;
        private Boolean summaryOnly;
        private List<MemberView> participants;
        private List<TaskSummaryView> tasks;
        private ProgressView progress;
        private Boolean canClose;
        private List<String> closeBlockers;
        private List<String> allowedActions;
        private List<EventView> events;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class TaskSummaryView {
        private String id;
        private String title;
        private String projectId;
        private String projectTitle;
        private String scope;
        private String status;
        private String assignmentMode;
        private LocalDateTime dueAt;
        private String assigneeId;
        private String assigneeName;
        private String assigneeDepartment;
        private Boolean requiredForClose;
        private LocalDateTime completedAt;
        private LocalDateTime canceledAt;
        private Integer version;
        private Boolean currentOverdue;
        private Boolean overdueDone;
        private String myClaimStatus;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class EventView {
        private String id;
        private String taskId;
        private String projectId;
        private String eventType;
        private MemberView actor;
        private String fromStatus;
        private String toStatus;
        private String fromValue;
        private String toValue;
        private String reason;
        private LocalDateTime createdAt;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class SubmissionView {
        private String id;
        private String taskId;
        private Integer roundNo;
        private String submitterId;
        private String submitterName;
        private String summary;
        private String link;
        private String status;
        private LocalDateTime submittedAt;
        private String reviewerId;
        private String reviewerName;
        private String reviewComment;
        private LocalDateTime reviewedAt;
        private LocalDateTime completedAt;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class ClaimView {
        private String id;
        private String taskId;
        private MemberView applicant;
        private String status;
        private String statement;
        private LocalDateTime appliedAt;
        private MemberView decidedBy;
        private LocalDateTime decidedAt;
        private String decisionReason;
        /** 当前查看者是否可以立即通过/拒绝这条认领申请；不改变申请本身的状态。 */
        private Boolean canDecide;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class TaskDetailView {
        private String id;
        private String title;
        private String projectId;
        private String projectTitle;
        private String scope;
        private String status;
        private String assignmentMode;
        private String goal;
        private String deliverable;
        private LocalDateTime dueAt;
        private Boolean requiredForClose;
        private MemberView assignee;
        private MemberView createdBy;
        private LocalDateTime createdAt;
        private LocalDateTime updatedAt;
        private LocalDateTime completedAt;
        private LocalDateTime canceledAt;
        private String cancelReason;
        private Integer version;
        private Boolean projectClosed;
        private Boolean currentOverdue;
        private Boolean overdueDone;
        private String viewerRole;
        private List<String> allowedActions;
        private Boolean canApplyClaim;
        private Boolean canDecideClaims;
        private ClaimView myClaim;
        private List<ClaimView> claims;
        private SubmissionView latestSubmission;
        private List<SubmissionView> submissions;
        private List<EventView> events;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class WorkspaceView {
        private LocalDateTime serverNow;
        private Boolean canViewStats;
        private Boolean canCreateWork;
        private List<ProjectSummaryView> projects;
        private List<TaskSummaryView> standaloneTasks;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class StatisticsView {
        private String department;
        private String taskFilter;
        private String projectId;
        private String projectTitle;
        private LocalDateTime from;
        private LocalDateTime to;
        private LocalDateTime generatedAt;
        private Integer validCount;
        private Integer canceledCount;
        private Integer unassignedCount;
        private Integer todoCount;
        private Integer inProgressCount;
        private Integer reviewCount;
        private Integer doneCount;
        private Integer currentOverdueCount;
        private Integer overdueDoneCount;
        private Double completionRate;
        private List<TaskSummaryView> items;
    }
}
