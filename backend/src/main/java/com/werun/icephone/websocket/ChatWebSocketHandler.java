package com.werun.icephone.websocket;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.werun.icephone.common.exception.BusinessException;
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
    private final ObjectMapper objectMapper;

    public ChatWebSocketHandler(
            WebSocketSessionManager sessionManager,
            @Lazy ChatService chatService,
            ObjectMapper objectMapper
    ) {
        this.sessionManager = sessionManager;
        this.chatService = chatService;
        this.objectMapper = objectMapper;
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

        String clientMsgId = null;
        try {
            WsChatPacket packet = objectMapper.readValue(message.getPayload(), WsChatPacket.class);
            clientMsgId = packet.getClientMsgId();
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
                        chatService.markAsRead(userId, packet.getPeerId(), packet.getUpToSeq());
                    }
                    break;

                default:
                    log.warn("未知 WebSocket 信令 action: {}", action);
                    sendError(session, 400, clientMsgId, "不支持的信令操作");
                    break;
            }
        } catch (BusinessException e) {
            log.warn("WebSocket 业务异常: sessionId={}, code={}, msg={}", session.getId(), e.getCode(), e.getMessage());
            sendError(session, e.getCode(), clientMsgId, e.getMessage());
        } catch (Exception e) {
            log.error("处理 WebSocket 消息异常: sessionId={}", session.getId(), e);
            sendError(session, 500, clientMsgId, "消息处理失败，请稍后重试");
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

        MessageDTO messageDTO = chatService.sendMessage(senderId, request, session.getId());

        // 回复发送端权威 ACK（携带服务端生成的 id 与会话内 seq）
        sessionManager.sendPacket(session, WsChatPacket.builder()
                .event("ACK")
                .clientMsgId(packet.getClientMsgId())
                .id(messageDTO.getId())
                .pairKey(messageDTO.getPairKey())
                .seq(messageDTO.getSeq())
                .status("SUCCESS")
                .timestamp(messageDTO.getTimestamp().toString())
                .build());
    }

    private void sendError(WebSocketSession session, int code, String clientMsgId, String message) {
        sessionManager.sendPacket(session, WsChatPacket.builder()
                .event("ERROR")
                .code(code)
                .clientMsgId(clientMsgId)
                .message(message)
                .timestamp(LocalDateTime.now().toString())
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
