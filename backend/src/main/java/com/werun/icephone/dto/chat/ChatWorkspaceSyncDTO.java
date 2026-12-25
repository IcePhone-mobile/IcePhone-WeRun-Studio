package com.werun.icephone.dto.chat;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;
import java.time.LocalDateTime;
import java.util.List;

/**
 * 重连/回到前台时的全局会话补偿结果。
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class ChatWorkspaceSyncDTO implements Serializable {

    private static final long serialVersionUID = 1L;

    private LocalDateTime serverTime;
    private List<ConversationDTO> conversations;
    private Integer totalUnreadCount;
}
