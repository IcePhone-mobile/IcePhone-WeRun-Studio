package com.werun.icephone.service;

import com.werun.icephone.dto.chat.ConversationDTO;
import com.werun.icephone.dto.chat.MessageDTO;
import com.werun.icephone.dto.chat.SendMessageRequest;

import java.util.List;

public interface ChatService {

    /**
     * 发送单聊消息 (持久化入库、维护双向会话并触发 WebSocket 实时分发)
     */
    MessageDTO sendMessage(String senderId, SendMessageRequest request);

    /**
     * 获取指定用户的“最近”会话列表 (聚合聊天对象资料、最后一条消息与未读数)
     */
    List<ConversationDTO> getRecentConversations(String currentUserId);

    /**
     * 分页查询当前用户与指定联系人的历史单聊记录
     */
    List<MessageDTO> getMessages(String currentUserId, String partnerId, Integer page, Integer size);

    /**
     * 标记指定联系人发给当前用户的消息为已读 (清零会话未读计数并向发送方推送已读回执)
     */
    void markAsRead(String currentUserId, String partnerId);

    /**
     * 获取当前用户的未读消息总数
     */
    int getTotalUnreadCount(String currentUserId);

    /**
     * 清空当前用户与指定联系人的聊天记录
     * (同时删除双方的消息明细与双方的会话索引记录)
     */
    void clearChatHistory(String currentUserId, String partnerId);
}
