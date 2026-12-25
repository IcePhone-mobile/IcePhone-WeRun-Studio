package com.werun.icephone.websocket;

import com.werun.icephone.dto.chat.WsChatPacket;

/**
 * 实时聊天事件分发抽象。默认使用单机内存实现，后续多实例部署可平滑替换为 Redis Pub/Sub。
 */
public interface ChatEventDispatcher {

    void sendToUser(String userId, WsChatPacket packet);

    void sendToUserExceptSession(String userId, String excludeSessionId, WsChatPacket packet);
}
