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
@TableName("collab_task_event")
public class CollabTaskEventEntity {
    @TableId(type = IdType.ASSIGN_UUID)
    private String id;
    private String taskId;
    private String projectId;
    private String eventType;
    private String actorId;
    private String fromStatus;
    private String toStatus;
    private String fromValue;
    private String toValue;
    private String reason;
    private LocalDateTime createdAt;
}
