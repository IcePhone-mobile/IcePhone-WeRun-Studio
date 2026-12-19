package com.werun.icephone.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@TableName("collab_task")
public class CollabTaskEntity {
    @TableId(type = IdType.ASSIGN_UUID)
    private String id;
    private String projectId;
    private String scope;
    private String title;
    private String goal;
    private String deliverable;
    private LocalDateTime dueAt;
    private String assignmentMode;
    private String assigneeId;
    private Boolean requiredForClose;
    private String status;
    private String createdBy;
    private LocalDateTime completedAt;
    private LocalDateTime canceledAt;
    private String canceledBy;
    private String cancelReason;
    private String clientRequestId;
    private Integer version;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
