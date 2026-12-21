package com.werun.icephone.service;

import com.werun.icephone.dto.task.TaskRequests;
import com.werun.icephone.dto.task.TaskViews;

import java.util.List;

/**
 * 实验室协作工作台 · 任务模块（项目、独立任务、子任务、认领、审核与统计）。
 */
public interface TaskService {

    TaskViews.WorkspaceView getWorkspace(String actorId);

    List<TaskViews.CandidateView> getCandidates(String actorId, String projectId);

    TaskViews.ProjectDetailView createProject(String actorId, TaskRequests.CreateProjectRequest request);

    TaskViews.ProjectDetailView getProject(String actorId, String projectId);

    TaskViews.ProjectDetailView closeProject(String actorId, String projectId, TaskRequests.CloseProjectRequest request);

    TaskViews.TaskDetailView createProjectTask(String actorId, String projectId, TaskRequests.CreateProjectTaskRequest request);

    TaskViews.TaskDetailView createStandaloneTask(String actorId, TaskRequests.CreateStandaloneTaskRequest request);

    TaskViews.TaskDetailView getTask(String actorId, String taskId);

    TaskViews.TaskDetailView startTask(String actorId, String taskId, TaskRequests.VersionRequest request);

    TaskViews.TaskDetailView submitTask(String actorId, String taskId, TaskRequests.SubmitRequest request);

    TaskViews.TaskDetailView reviewTask(String actorId, String taskId, TaskRequests.ReviewRequest request);

    TaskViews.TaskDetailView delayTask(String actorId, String taskId, TaskRequests.DelayRequest request);

    TaskViews.TaskDetailView transferTask(String actorId, String taskId, TaskRequests.TransferRequest request);

    TaskViews.TaskDetailView cancelTask(String actorId, String taskId, TaskRequests.ReasonRequest request);

    TaskViews.TaskDetailView reopenTask(String actorId, String taskId, TaskRequests.ReasonRequest request);

    TaskViews.TaskDetailView changeRequirement(String actorId, String taskId, TaskRequests.ReasonRequest request);

    TaskViews.TaskDetailView applyClaim(String actorId, String taskId, TaskRequests.ClaimApplyRequest request);

    TaskViews.TaskDetailView approveClaim(String actorId, String taskId, String claimId, TaskRequests.ClaimDecisionRequest request);

    TaskViews.TaskDetailView rejectClaim(String actorId, String taskId, String claimId, TaskRequests.ClaimDecisionRequest request);

    TaskViews.StatisticsView getStatistics(String actorId, String department, String taskFilter,
                                           String projectId, String from, String to);
}
