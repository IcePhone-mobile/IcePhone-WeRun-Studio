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
 * 系统通知事件：一条事件对应一位接收人，幂等键为
 * 事件类型 + 对象类型 + 对象ID + 对象版本 + 接收人
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@TableName("notification_event")
public class NotificationEventEntity implements Serializable {

    private static final long serialVersionUID = 1L;

    @TableId(type = IdType.ASSIGN_UUID)
    private String id;

    private String eventType;

    private String objectType;

    private String objectId;

    private Integer objectVersion;

    private String recipientId;

    private String templateKey;

    private String status;

    private LocalDateTime readAt;

    @TableField(fill = FieldFill.INSERT)
    private LocalDateTime createTime;

    @TableField(fill = FieldFill.INSERT_UPDATE)
    private LocalDateTime updateTime;
}
