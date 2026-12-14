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

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@TableName("im_conversation")
public class ConversationEntity implements Serializable {

    private static final long serialVersionUID = 1L;

    /**
     * 会话 ID, 格式: conv_{userId}_{peerId}
     */
    @TableId(type = IdType.INPUT)
    private String id;

    /**
     * 归属用户 ID
     */
    private String userId;

    /**
     * 对端用户 ID
     */
    private String peerId;

    /**
     * 最后一条消息 ID
     */
    private String lastMsgId;

    /**
     * 最后一条消息内容摘要
     */
    private String lastMsgContent;

    /**
     * 最后一条消息类型: TEXT / IMAGE / FILE
     */
    private String lastMsgType;

    /**
     * 最后一条消息时间
     */
    private LocalDateTime lastMsgTime;

    /**
     * 未读消息数
     */
    private Integer unreadCount;

    @TableField(fill = FieldFill.INSERT_UPDATE)
    private LocalDateTime updateTime;
}
