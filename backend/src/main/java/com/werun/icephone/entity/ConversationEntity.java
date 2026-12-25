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

    /**
     * 单聊关系主键: min(userA, userB):max(userA, userB)
     */
    private String pairKey;

    /**
     * 会话最新消息序列号
     */
    private Long lastMsgSeq;

    /**
     * 本人已读水位序列号
     */
    private Long lastReadSeq;

    /**
     * 对端已读水位序列号
     */
    private Long peerReadSeq;

    /**
     * 单向清空水位序列号（seq <= clearedSeq 对本人不可见）
     */
    private Long clearedSeq;

    /**
     * 是否从本人会话列表隐藏: 0=显示, 1=隐藏
     */
    private Integer hidden;

    @TableField(fill = FieldFill.INSERT_UPDATE)
    private LocalDateTime updateTime;
}
