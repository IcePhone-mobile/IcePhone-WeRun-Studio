package com.werun.icephone.dto.chat;

import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class SendMessageRequest implements Serializable {

    private static final long serialVersionUID = 1L;

    /**
     * 客户端生成的消息防重 ID
     */
    @NotBlank(message = "clientMsgId 不能为空")
    private String clientMsgId;

    /**
     * 接收方用户 ID
     */
    @NotBlank(message = "接收方 ID 不能为空")
    private String receiverId;

    /**
     * 消息内容 (文本或文件URL)
     */
    @NotBlank(message = "消息内容不能为空")
    private String content;

    /**
     * 消息类型: TEXT, IMAGE, FILE (默认 TEXT)
     */
    @Builder.Default
    private String msgType = "TEXT";

    /**
     * 文件名称 (FILE 类型)
     */
    private String fileName;

    /**
     * 文件大小 (字节)
     */
    private Long fileSize;
}
