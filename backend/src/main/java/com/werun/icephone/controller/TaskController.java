package com.werun.icephone.controller;

import com.werun.icephone.common.api.Result;
import com.werun.icephone.common.security.UserContext;
import com.werun.icephone.dto.task.TaskRequests;
import com.werun.icephone.dto.task.TaskViews;
import com.werun.icephone.service.TaskService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;

/**
 * 实验室协作工作台 · 任务模块 API。
 * 当前登录人只从 JWT 对应的 UserContext 读取，所有资源权限由 Service 根据数据库身份判定。
 */
@Tag(name = "协作任务模块", description = "项目、独立任务、子任务分派、执行提交、审核、延期转派取消、认领与统计")
@RestController
@RequestMapping("/api/tasks")
@RequiredArgsConstructor
public class TaskController {

    private final TaskService taskService;

    @Operation(summary = "获取当前用户的任务工作台", description = "返回可见项目、独立任务、当前角色能力与服务器组织时区时间；所有时间均为 Asia/Shanghai 本地时间。")
    @GetMapping("/workspace")
    public Result<TaskViews.WorkspaceView> getWorkspace() {
        return Result.success(taskService.getWorkspace(UserContext.getUserId()));
    }

    @Operation(summary = "获取当前用户可指派的候选成员", description = "负责人仅本部门（项目内则还须已在项目）；教师可选任意有效账号，项目外成员 willJoinProject=true。不传 projectId 时返回创建项目/独立任务的候选范围。")
    @GetMapping("/candidates")
    public Result<List<TaskViews.CandidateView>> getCandidates(
            @Parameter(description = "项目 ID；创建项目或独立任务时留空") @RequestParam(value = "projectId", required = false) String projectId) {
        return Result.success(taskService.getCandidates(UserContext.getUserId(), projectId));
    }

    @Operation(summary = "创建项目并设置参与成员", description = "管理员/教师可选任意有效账号；部门负责人只能在本部门学生中选择。requestId 为选填幂等键，同一创建人重复使用会返回首次创建的项目。")
    @PostMapping("/projects")
    public Result<TaskViews.ProjectDetailView> createProject(@Valid @RequestBody TaskRequests.CreateProjectRequest request) {
        return Result.success(taskService.createProject(UserContext.getUserId(), request));
    }

    @Operation(summary = "查看项目详情", description = "本部门学生可看项目概要；参与者另看自己的任务/开放认领、进度与参与名单；管理者看全部子任务、结项条件与审计记录。")
    @GetMapping("/projects/{projectId}")
    public Result<TaskViews.ProjectDetailView> getProject(@PathVariable("projectId") String projectId) {
        return Result.success(taskService.getProject(UserContext.getUserId(), projectId));
    }

    @Operation(summary = "确认项目结项", description = "需提交当前 version。至少一条未取消子任务且所有 requiredForClose=true 的子任务均为 DONE 才能结项；结项会自动取消未完成的选做子任务并关闭待审认领。")
    @PostMapping("/projects/{projectId}/close")
    public Result<TaskViews.ProjectDetailView> closeProject(
            @PathVariable("projectId") String projectId,
            @Valid @RequestBody TaskRequests.CloseProjectRequest request) {
        return Result.success(taskService.closeProject(UserContext.getUserId(), projectId, request));
    }

    @Operation(summary = "为项目新增子任务", description = "assignmentMode=ASSIGN 时直接指派执行人并进入待执行；assignmentMode=CLAIM 时不填执行人，进入待分派开放认领。教师指派项目外成员会在同一事务加入项目。")
    @PostMapping("/projects/{projectId}/tasks")
    public Result<TaskViews.TaskDetailView> createProjectTask(
            @PathVariable("projectId") String projectId,
            @Valid @RequestBody TaskRequests.CreateProjectTaskRequest request) {
        return Result.success(taskService.createProjectTask(UserContext.getUserId(), projectId, request));
    }

    @Operation(summary = "创建独立任务并直接指派", description = "独立任务不参与任何项目结项；归属只能是 IcePhone 或 WeRun。负责人仅可指派本部门学生，教师可跨部门指派任意有效账号。")
    @PostMapping("/standalone")
    public Result<TaskViews.TaskDetailView> createStandaloneTask(
            @Valid @RequestBody TaskRequests.CreateStandaloneTaskRequest request) {
        return Result.success(taskService.createStandaloneTask(UserContext.getUserId(), request));
    }

    @Operation(summary = "查看任务详情", description = "管理者看全部认领与审计；执行人看自己的任务和成果历史；未结项项目的参与成员可查看开放认领并申请。非管理者只返回本人的认领申请。")
    @GetMapping("/{taskId}")
    public Result<TaskViews.TaskDetailView> getTask(@PathVariable("taskId") String taskId) {
        return Result.success(taskService.getTask(UserContext.getUserId(), taskId));
    }

    @Operation(summary = "开始执行任务", description = "仅当前执行人可将待执行子任务/独立任务开始；需传当前 version。")
    @PostMapping("/{taskId}/start")
    public Result<TaskViews.TaskDetailView> startTask(
            @PathVariable("taskId") String taskId,
            @Valid @RequestBody TaskRequests.VersionRequest request) {
        return Result.success(taskService.startTask(UserContext.getUserId(), taskId, request));
    }

    @Operation(summary = "提交成果", description = "仅当前执行人可对进行中或已退回任务提交；成果说明 summary 与资料链接 link 至少填一项，各最多 1500 字符。提交后进入待审核并保留历史轮次。")
    @PostMapping("/{taskId}/submit")
    public Result<TaskViews.TaskDetailView> submitTask(
            @PathVariable("taskId") String taskId,
            @Valid @RequestBody TaskRequests.SubmitRequest request) {
        return Result.success(taskService.submitTask(UserContext.getUserId(), taskId, request));
    }

    @Operation(summary = "审核成果", description = "仅管理者可审核待审核任务；decision=APPROVE 通过并完成，comment 选填；decision=RETURN 退回，comment 必填且作为退回原因。")
    @PostMapping("/{taskId}/review")
    public Result<TaskViews.TaskDetailView> reviewTask(
            @PathVariable("taskId") String taskId,
            @Valid @RequestBody TaskRequests.ReviewRequest request) {
        return Result.success(taskService.reviewTask(UserContext.getUserId(), taskId, request));
    }

    @Operation(summary = "延期任务", description = "管理者对未完成且未取消的任务填写原因并设置更晚的截止时间；新截止必须晚于当前时间和原截止时间。")
    @PostMapping("/{taskId}/delay")
    public Result<TaskViews.TaskDetailView> delayTask(
            @PathVariable("taskId") String taskId,
            @Valid @RequestBody TaskRequests.DelayRequest request) {
        return Result.success(taskService.delayTask(UserContext.getUserId(), taskId, request));
    }

    @Operation(summary = "转派任务", description = "管理者将未完成且未取消且已有执行人的任务转给新的合格成员；必须填写原因，状态回到待执行，历史成果保留但不再作为当前成果。")
    @PostMapping("/{taskId}/transfer")
    public Result<TaskViews.TaskDetailView> transferTask(
            @PathVariable("taskId") String taskId,
            @Valid @RequestBody TaskRequests.TransferRequest request) {
        return Result.success(taskService.transferTask(UserContext.getUserId(), taskId, request));
    }

    @Operation(summary = "取消任务", description = "管理者取消未完成且未取消的任务；原因必填。取消后不可再流转，改为手动取消的必需项会阻止项目结项，除非调整为选做或结项前重开。")
    @PostMapping("/{taskId}/cancel")
    public Result<TaskViews.TaskDetailView> cancelTask(
            @PathVariable("taskId") String taskId,
            @Valid @RequestBody TaskRequests.ReasonRequest request) {
        return Result.success(taskService.cancelTask(UserContext.getUserId(), taskId, request));
    }

    @Operation(summary = "重开已完成的项目子任务", description = "未结项项目的管理者填写原因，将已完成的子任务退回待执行；保留原执行人、原提交和审核记录及原完成时间历史，任务回到待执行并清空当前完成时间。")
    @PostMapping("/{taskId}/reopen")
    public Result<TaskViews.TaskDetailView> reopenTask(
            @PathVariable("taskId") String taskId,
            @Valid @RequestBody TaskRequests.ReasonRequest request) {
        return Result.success(taskService.reopenTask(UserContext.getUserId(), taskId, request));
    }

    @Operation(summary = "调整结项要求", description = "未结项项目的管理者填写原因，将已取消的必需子任务改为选做；不会恢复任务，取消状态保持不变。")
    @PostMapping("/{taskId}/requirement")
    public Result<TaskViews.TaskDetailView> changeRequirement(
            @PathVariable("taskId") String taskId,
            @Valid @RequestBody TaskRequests.ReasonRequest request) {
        return Result.success(taskService.changeRequirement(UserContext.getUserId(), taskId, request));
    }

    @Operation(summary = "申请认领开放子任务", description = "未结项项目且无项目管理权的参与成员可申请一次；管理者不能申请。申请不会改变任务状态或执行人，同一任务每人最多一条认领记录。")
    @PostMapping("/{taskId}/claims")
    public Result<TaskViews.TaskDetailView> applyClaim(
            @PathVariable("taskId") String taskId,
            @RequestBody(required = false) TaskRequests.ClaimApplyRequest request) {
        return Result.success(taskService.applyClaim(UserContext.getUserId(), taskId,
                request == null ? new TaskRequests.ClaimApplyRequest() : request));
    }

    @Operation(summary = "通过认领申请", description = "管理者在认领任务仍待分派时审批有权的申请；通过后任务进入待执行并指派给申请人，其他待审认领自动关闭，reason 选填。")
    @PostMapping("/{taskId}/claims/{claimId}/approve")
    public Result<TaskViews.TaskDetailView> approveClaim(
            @PathVariable("taskId") String taskId,
            @PathVariable("claimId") String claimId,
            @Valid @RequestBody TaskRequests.ClaimDecisionRequest request) {
        return Result.success(taskService.approveClaim(UserContext.getUserId(), taskId, claimId, request));
    }

    @Operation(summary = "拒绝认领申请", description = "管理者拒绝有权处理且仍待审的申请；拒绝原因必填，任务保持待分派且其他待审申请不受影响。")
    @PostMapping("/{taskId}/claims/{claimId}/reject")
    public Result<TaskViews.TaskDetailView> rejectClaim(
            @PathVariable("taskId") String taskId,
            @PathVariable("claimId") String claimId,
            @Valid @RequestBody TaskRequests.ClaimDecisionRequest request) {
        return Result.success(taskService.rejectClaim(UserContext.getUserId(), taskId, claimId, request));
    }

    @Operation(summary = "任务统计面板", description = "仅管理员/教师和部门负责人。department 支持 IcePhone、WeRun、合作项目（负责人仅本部门）；taskFilter=ALL/STANDALONE/PROJECT；时间按截止时间归属，半开区间 [from,to)，日期格式 yyyy-MM-dd 或 yyyy-MM-ddTHH:mm，缺省为本月。取消项只计 canceledCount 不进入有效统计；completionRate=doneCount/validCount，零分母为 null。")
    @GetMapping("/statistics")
    public Result<TaskViews.StatisticsView> getStatistics(
            @RequestParam(value = "department", required = false) String department,
            @RequestParam(value = "taskFilter", required = false) String taskFilter,
            @RequestParam(value = "projectId", required = false) String projectId,
            @RequestParam(value = "from", required = false) String from,
            @RequestParam(value = "to", required = false) String to) {
        return Result.success(taskService.getStatistics(UserContext.getUserId(), department, taskFilter,
                projectId, from, to));
    }
}
