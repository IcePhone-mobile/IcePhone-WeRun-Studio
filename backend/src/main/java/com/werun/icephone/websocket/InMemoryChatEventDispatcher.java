package com.werun.icephone.websocket;

import com.werun.icephone.dto.chat.WsChatPacket;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
public class InMemoryChatEventDispatcher implements ChatEventDispatcher {

    private final WebSocketSessionManager sessionManager;

    @Override
    public void sendToUser(String userId, WsChatPacket packet) {
        sessionManager.sendPacketToUser(userId, packet);
    }

    @Override
    public void sendToUserExceptSession(String userId, String excludeSessionId, WsChatPacket packet) {
        sessionManager.sendPacketToUserExcept(userId, excludeSessionId, packet);
    }
}
