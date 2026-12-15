package com.werun.icephone.websocket;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.werun.icephone.dto.chat.MessageDTO;
import com.werun.icephone.dto.chat.SendMessageRequest;
import com.werun.icephone.dto.chat.WsChatPacket;
import com.werun.icephone.service.ChatService;
import lombok.extern.slf4j.Slf4j;
import org.springframework.context.annotation.Lazy;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;
import org.springframework.web.socket.CloseStatus;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.handler.TextWebSocketHandler;

import java.time.LocalDateTime;

@Slf4j
@Component
public class ChatWebSocketHandler extends TextWebSocketHandler {

    private final WebSocketSessionManager sessionManager;
    private final ChatService chatService;
    private final ObjectMapper objectMapper = new ObjectMapper();

    public ChatWebSocketHandler(WebSocketSessionManager sessionManager, @Lazy ChatService chatService) {
        this.sessionManager = sessionManager;
        this.chatService = chatService;
    }

    @Override
    public void afterConnectionEstablished(WebSocketSession session) {
        String userId = (String) session.getAttributes().get("userId");
        if (StringUtils.hasText(userId)) {
            sessionManager.registerSession(userId, session);
        } else {
            try {
                session.close(CloseStatus.NOT_ACCEPTABLE);
            } catch (Exception ignored) {
            }
        }
    }

    @Override
    protected void handleTextMessage(WebSocketSession session, TextMessage message) {
        if (!sessionManager.checkAuthorization(session)) return;
        String userId = (String) session.getAttributes().get("userId");
        if (!StringUtils.hasText(userId)) {
            return;
        }

        try {
            WsChatPacket packet = objectMapper.readValue(message.getPayload(), WsChatPacket.class);
            String action = packet.getAction();

            if (!StringUtils.hasText(action)) {
                return;
            }

            switch (action.toUpperCase()) {
                case "PING":
                    sessionManager.sendPacket(session, WsChatPacket.builder()
                            .event("PONG")
                            .timestamp(LocalDateTime.now().toString())
                            .build());
                    break;

                case "SEND":
                    handleSendMessage(session, userId, packet);
                    break;

                case "READ":
                    if (StringUtils.hasText(packet.getPeerId())) {
                        chatService.markAsRead(userId, packet.getPeerId());
                    }
                    break;

                default:
                    log.warn("未知 WebSocket 信令 action: {}", action);
                    break;
            }
        } catch (Exception e) {
            log.error("处理 WebSocket 消息异常: sessionId={}, err={}", session.getId(), e.getMessage());
            sessionManager.sendPacket(session, WsChatPacket.builder()
                    .event("ERROR")
                    .message(e.getMessage())
                    .timestamp(LocalDateTime.now().toString())
                    .build());
        }
    }

    private void handleSendMessage(WebSocketSession session, String senderId, WsChatPacket packet) {
        SendMessageRequest request = SendMessageRequest.builder()
                .clientMsgId(packet.getClientMsgId())
                .receiverId(packet.getReceiverId())
                .content(packet.getContent())
                .msgType(StringUtils.hasText(packet.getMsgType()) ? packet.getMsgType() : "TEXT")
                .fileName(packet.getFileName())
                .fileSize(packet.getFileSize())
                .build();

        MessageDTO messageDTO = chatService.sendMessage(senderId, request);

        // 回复发送方 ACK 确认
        sessionManager.sendPacket(session, WsChatPacket.builder()
                .event("ACK")
                .clientMsgId(packet.getClientMsgId())
                .id(messageDTO.getId())
                .status("SUCCESS")
                .timestamp(messageDTO.getTimestamp().toString())
                .build());
    }

    @Override
    public void afterConnectionClosed(WebSocketSession session, CloseStatus status) {
        sessionManager.removeSession(session);
    }

    @Override
    public void handleTransportError(WebSocketSession session, Throwable exception) {
        log.error("WebSocket 传输层异常: sessionId={}, err={}", session.getId(), exception.getMessage());
        sessionManager.removeSession(session);
    }
}
