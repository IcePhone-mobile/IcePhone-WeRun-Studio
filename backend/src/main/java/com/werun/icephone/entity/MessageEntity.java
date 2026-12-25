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
@TableName("im_message")
public class MessageEntity implements Serializable {

    private static final long serialVersionUID = 1L;

    @TableId(type = IdType.ASSIGN_UUID)
    private String id;

    /**
     * 客户端生成的消息防重 ID
     */
    private String clientMsgId;

    /**
     * 发送方用户 ID
     */
    private String senderId;

    /**
     * 接收方用户 ID
     */
    private String receiverId;

    /**
     * 消息类型: TEXT / IMAGE / FILE
     */
    private String msgType;

    /**
     * 文本内容或文件/图片访问 URL
     */
    private String content;

    /**
     * 文件名称 (FILE 类型)
     */
    private String fileName;

    /**
     * 文件大小 (字节)
     */
    private Long fileSize;

    /**
     * 是否已读: 0=未读, 1=已读
     */
    private Integer isRead;

    /**
     * 单聊关系主键: min(userA, userB):max(userA, userB)
     */
    private String pairKey;

    /**
     * 单聊会话内严格递增序列号
     */
    private Long seq;

    /**
     * 是否已撤回: 0=正常, 1=已撤回
     */
    private Integer recalled;

    @TableField(fill = FieldFill.INSERT)
    private LocalDateTime createTime;
}
