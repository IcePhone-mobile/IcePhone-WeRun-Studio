package com.werun.icephone.dto.chat;

import com.werun.icephone.dto.user.UserDTO;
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
public class ConversationDTO implements Serializable {

    private static final long serialVersionUID = 1L;

    /**
     * 会话 ID
     */
    private String id;

    /**
     * 聊天对端用户详细信息
     */
    private UserDTO partner;

    /**
     * 最新一条消息
     */
    private MessageDTO lastMessage;

    /**
     * 该会话的未读消息数
     */
    private Integer unreadCount;

    /**
     * 会话最新活动时间
     */
    private LocalDateTime updatedAt;
}
