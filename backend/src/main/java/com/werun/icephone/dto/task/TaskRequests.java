package com.werun.icephone.dto.task;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import lombok.Data;

import java.util.List;

/**
 * 任务模块写入请求。除控制器注解外，服务层会按需求文档的文本/时间规则再次归一化和校验。
 */
public final class TaskRequests {

    private TaskRequests() {
    }

    @Data
    public static class CreateProjectRequest {
        @NotBlank(message = "请填写项目名称")
        private String title;
        @NotBlank(message = "请填写项目目标")
        private String goal;
        @NotBlank(message = "请填写交付要求")
        private String deliverable;
        @NotBlank(message = "请选择项目截止时间")
        private String dueAt;
        private String scope;
        @NotEmpty(message = "请至少选择一名参与成员")
        private List<String> participantIds;
        private String requestId;
    }

    @Data
    public static class CreateProjectTaskRequest {
        @NotBlank(message = "请填写子任务名称")
        private String title;
        @NotBlank(message = "请填写子任务目标")
        private String goal;
        @NotBlank(message = "请填写交付要求")
        private String deliverable;
        @NotBlank(message = "请选择截止时间")
        private String dueAt;
        private String assignmentMode;
        private String assigneeId;
        private Boolean requiredForClose;
        private String requestId;
    }

    @Data
    public static class CreateStandaloneTaskRequest {
        @NotBlank(message = "请填写任务名称")
        private String title;
        @NotBlank(message = "请填写任务目标")
        private String goal;
        @NotBlank(message = "请填写交付要求")
        private String deliverable;
        @NotBlank(message = "请选择截止时间")
        private String dueAt;
        private String scope;
        @NotBlank(message = "请选择执行人")
        private String assigneeId;
        private String requestId;
    }

    @Data
    public static class SubmitRequest {
        private String summary;
        private String link;
        @NotNull(message = "缺少版本号，请刷新后重试")
        private Integer expectedVersion;
    }

    @Data
    public static class ReviewRequest {
        @NotBlank(message = "请选择审核结果")
        private String decision;
        private String comment;
        @NotNull(message = "缺少版本号，请刷新后重试")
        private Integer expectedVersion;
    }

    @Data
    public static class ReasonRequest {
        @NotBlank(message = "请填写原因")
        private String reason;
        @NotNull(message = "缺少版本号，请刷新后重试")
        private Integer expectedVersion;
    }

    @Data
    public static class DelayRequest {
        @NotBlank(message = "请选择新的截止时间")
        private String dueAt;
        @NotBlank(message = "请填写延期原因")
        private String reason;
        @NotNull(message = "缺少版本号，请刷新后重试")
        private Integer expectedVersion;
    }

    @Data
    public static class TransferRequest {
        @NotBlank(message = "请选择新执行人")
        private String assigneeId;
        @NotBlank(message = "请填写转派原因")
        private String reason;
        @NotNull(message = "缺少版本号，请刷新后重试")
        private Integer expectedVersion;
    }

    @Data
    public static class ClaimApplyRequest {
        private String statement;
    }

    @Data
    public static class ClaimDecisionRequest {
        private String reason;
        @NotNull(message = "缺少版本号，请刷新后重试")
        private Integer expectedVersion;
    }

    @Data
    public static class CloseProjectRequest {
        @NotNull(message = "缺少版本号，请刷新后重试")
        private Integer expectedVersion;
    }

    @Data
    public static class VersionRequest {
        @NotNull(message = "缺少版本号，请刷新后重试")
        private Integer expectedVersion;
    }
}
