package com.werun.icephone.entity;

import com.baomidou.mybatisplus.annotation.FieldFill;
import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableField;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;
import java.time.LocalDateTime;

/**
 * 会议主表实体
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@TableName("meeting")
public class MeetingEntity implements Serializable {

    private static final long serialVersionUID = 1L;

    @TableId(type = IdType.ASSIGN_UUID)
    private String id;

    private String title;

    /**
     * 类型: group=组会, internal=内部集会, exchange=交流预约
     */
    private String type;

    private LocalDateTime startAt;

    private LocalDateTime endAt;

    private String venue;

    private String agenda;

    /**
     * 归属部门: WeRun / IcePhone
     */
    private String department;

    private String organizerId;

    private String organizerName;

    /**
     * 创建幂等键：客户端一次提交一个，重试复用同一个即不会重复建会
     */
    private String requestId;

    /**
     * 改期次数 + 1，> 1 表示已改期
     */
    private Integer revision;

    private Boolean canceled;

    private String cancelReason;

    private String outputContent;

    private String outputMinutes;

    private String outputActions;

    private String outputSubmittedBy;

    private LocalDateTime outputSubmittedAt;

    @TableField(fill = FieldFill.INSERT)
    private LocalDateTime createTime;

    @TableField(fill = FieldFill.INSERT_UPDATE)
    private LocalDateTime updateTime;
}
