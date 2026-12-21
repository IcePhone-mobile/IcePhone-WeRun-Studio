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
@TableName("collab_project")
public class CollabProjectEntity {
    @TableId(type = IdType.ASSIGN_UUID)
    private String id;
    private String title;
    private String goal;
    private String deliverable;
    private LocalDateTime dueAt;
    private String scope;
    private String createdBy;
    private Boolean closed;
    private LocalDateTime closedAt;
    private String closedBy;
    private String clientRequestId;
    private Integer version;
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;
}
