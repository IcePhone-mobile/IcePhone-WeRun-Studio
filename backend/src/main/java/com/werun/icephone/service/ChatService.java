package com.werun.icephone.service;

import com.werun.icephone.dto.chat.ChatWorkspaceSyncDTO;
import com.werun.icephone.dto.chat.ConversationDTO;
import com.werun.icephone.dto.chat.MessageDTO;
import com.werun.icephone.dto.chat.MessageSyncDTO;
import com.werun.icephone.dto.chat.SendMessageRequest;

import java.time.LocalDateTime;
import java.util.List;

public interface ChatService {

    /**
     * 发送单聊消息 (持久化入库、维护双向会话并在事务提交后触发 WebSocket 实时分发)
     */
    MessageDTO sendMessage(String senderId, SendMessageRequest request);

    /**
     * 发送单聊消息（指定来源 WS 会话 ID，多端同步时跳过来源连接以免重复 echo）
     */
    MessageDTO sendMessage(String senderId, SendMessageRequest request, String originSessionId);

    /**
     * 获取指定用户的“最近”会话列表 (聚合聊天对象资料、最后一条消息与未读数)
     */
    List<ConversationDTO> getRecentConversations(String currentUserId);

    /**
     * 按更新时间增量获取指定用户的会话列表
     */
    List<ConversationDTO> getRecentConversations(String currentUserId, LocalDateTime updatedAfter);

    /**
     * 重连/回前台时的一次性全局会话补偿
     */
    ChatWorkspaceSyncDTO syncWorkspace(String currentUserId, LocalDateTime updatedAfter);

    /**
     * 分页查询当前用户与指定联系人的历史单聊记录（旧版兼容）
     */
    List<MessageDTO> getMessages(String currentUserId, String partnerId, Integer page, Integer size);

    /**
     * 游标分页查询更早的历史单聊记录（beforeSeq 为空时返回最新一页，结果按 seq 升序）
     */
    List<MessageDTO> getMessagesByCursor(String currentUserId, String partnerId, Long beforeSeq, Integer limit);

    /**
     * 按 seq 增量补齐单聊消息（用于断线重连和空洞补偿）
     */
    MessageSyncDTO syncMessages(String currentUserId, String partnerId, Long afterSeq, Integer limit);

    /**
     * 标记指定联系人发给当前用户的消息为已读 (清零会话未读计数并向发送方推送已读回执)
     */
    void markAsRead(String currentUserId, String partnerId);

    /**
     * 按水位标记已读 (仅推进至 upToSeq，避免误标在途新消息)
     */
    void markAsRead(String currentUserId, String partnerId, Long upToSeq);

    /**
     * 获取当前用户的未读消息总数
     */
    int getTotalUnreadCount(String currentUserId);

    /**
     * 清空当前用户视角与指定联系人的聊天记录（单向水位隐藏，不影响对端历史）
     */
    void clearChatHistory(String currentUserId, String partnerId);
}
