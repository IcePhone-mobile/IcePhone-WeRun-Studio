package com.werun.icephone.dto.chat;

import com.fasterxml.jackson.annotation.JsonInclude;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@JsonInclude(JsonInclude.Include.NON_NULL)
public class WsChatPacket implements Serializable {

    private static final long serialVersionUID = 1L;

    /**
     * 上行信令操作: SEND, READ, PING
     */
    private String action;

    /**
     * 下行信令事件: ACK, MESSAGE, READ_RECEIPT, PONG, ERROR
     */
    private String event;

    /**
     * 消息/信令关联的客户端 ID
     */
    private String clientMsgId;

    /**
     * 消息主键 ID
     */
    private String id;

    /**
     * 对端/接收方用户 ID
     */
    private String receiverId;

    /**
     * 聊天对端用户 ID (READ 回执等场景)
     */
    private String peerId;

    /**
     * 消息正文或 URL
     */
    private String content;

    /**
     * 消息类型: TEXT / IMAGE / FILE
     */
    private String msgType;

    /**
     * 文件名称 (FILE 类型)
     */
    private String fileName;

    /**
     * 文件大小 (字节)
     */
    private Long fileSize;

    /**
     * 时间戳 (毫秒或 ISO 格式)
     */
    private String timestamp;

    /**
     * 状态说明 (如 ACK 状态 SUCCESS / FAILED)
     */
    private String status;

    /**
     * 单聊关系主键
     */
    private String pairKey;

    /**
     * 消息在单聊会话内的递增序列号
     */
    private Long seq;

    /**
     * 已读水位序列号 (READ / READ_RECEIPT)
     */
    private Long upToSeq;

    /**
     * 业务错误码 (ERROR)
     */
    private Integer code;

    /**
     * 错误说明
     */
    private String message;

    /**
     * 下行携带的具体数据负载 (如 MessageDTO)
     */
    private Object data;
}
