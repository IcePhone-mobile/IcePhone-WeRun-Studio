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
 * 会议变更记录实体
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@TableName("meeting_log")
public class MeetingLogEntity implements Serializable {

    private static final long serialVersionUID = 1L;

    @TableId(type = IdType.ASSIGN_UUID)
    private String id;

    private String meetingId;

    private String label;

    private String detail;

    private String actorId;

    private String actorName;

    @TableField(fill = FieldFill.INSERT)
    private LocalDateTime createTime;
}
