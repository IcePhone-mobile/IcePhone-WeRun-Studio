package com.werun.icephone.dto.chat;

import com.werun.icephone.entity.MessageEntity;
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
public class MessageDTO implements Serializable {

    private static final long serialVersionUID = 1L;

    private String id;
    private String clientMsgId;
    private String pairKey;
    private Long seq;
    private String senderId;
    private String receiverId;
    private String content;
    private String msgType;
    private String fileName;
    private Long fileSize;
    private Boolean isRead;
    private Boolean recalled;
    private LocalDateTime timestamp;

    public static MessageDTO fromEntity(MessageEntity entity) {
        if (entity == null) {
            return null;
        }
        return MessageDTO.builder()
                .id(entity.getId())
                .clientMsgId(entity.getClientMsgId())
                .pairKey(entity.getPairKey())
                .seq(entity.getSeq())
                .senderId(entity.getSenderId())
                .receiverId(entity.getReceiverId())
                .content(entity.getContent())
                .msgType(entity.getMsgType())
                .fileName(entity.getFileName())
                .fileSize(entity.getFileSize())
                .isRead(entity.getIsRead() != null && entity.getIsRead() == 1)
                .recalled(entity.getRecalled() != null && entity.getRecalled() == 1)
                .timestamp(entity.getCreateTime())
                .build();
    }
}
