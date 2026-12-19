package com.werun.icephone.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableField;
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
@TableName("collab_task_submission")
public class CollabTaskSubmissionEntity {
    @TableId(type = IdType.ASSIGN_UUID)
    private String id;
    private String taskId;
    private Integer roundNo;
    private String submitterId;
    @TableField("result_summary")
    private String summary;
    @TableField("result_link")
    private String link;
    private String status;
    private LocalDateTime submittedAt;
    private String reviewerId;
    private String reviewComment;
    private LocalDateTime reviewedAt;
    private LocalDateTime completedAt;
}
