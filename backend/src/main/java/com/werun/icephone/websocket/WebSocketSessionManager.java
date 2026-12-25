package com.werun.icephone.websocket;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.werun.icephone.dto.chat.WsChatPacket;
import com.werun.icephone.service.AuthSessionService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.web.socket.CloseStatus;
import org.springframework.stereotype.Component;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;

import java.io.IOException;
import java.time.Instant;
import java.util.Collections;
import java.util.Map;
import java.util.Set;
import java.util.concurrent.ConcurrentHashMap;

@Slf4j
@Component
@RequiredArgsConstructor
public class WebSocketSessionManager {

    private final AuthSessionService authSessions;
    private final ObjectMapper objectMapper;

    /**
     * 用户 ID -> 活跃 WebSocket 会话集合 (支持同用户多端登录)
     */
    private final Map<String, Set<WebSocketSession>> userSessions = new ConcurrentHashMap<>();

    /**
     * Session ID -> 用户 ID 反向映射
     */
    private final Map<String, String> sessionUserMap = new ConcurrentHashMap<>();

    /**
     * 注册客户端会话
     */
    public void registerSession(String userId, WebSocketSession session) {
        // Adding the session and removing the empty user bucket must be atomic, otherwise a
        // concurrent connect/disconnect can leave the new session inside an orphaned bucket.
        userSessions.compute(userId, (id, existing) -> {
            Set<WebSocketSession> sessions = existing != null
                    ? existing
                    : Collections.newSetFromMap(new ConcurrentHashMap<>());
            sessions.add(session);
            return sessions;
        });
        sessionUserMap.put(session.getId(), userId);
        log.info("WebSocket 会话已建立: userId={}, sessionId={}, 当前用户连接数={}",
                userId, session.getId(), userSessions.getOrDefault(userId, Collections.emptySet()).size());
    }

    /**
     * 移除客户端会话
     */
    public void removeSession(WebSocketSession session) {
        String userId = sessionUserMap.remove(session.getId());
        if (userId != null) {
            userSessions.computeIfPresent(userId, (id, sessions) -> {
                sessions.remove(session);
                return sessions.isEmpty() ? null : sessions;
            });
            log.info("WebSocket 会话已注销: userId={}, sessionId={}", userId, session.getId());
        }
    }

    /**
     * 判断用户是否在线
     */
    public boolean isUserOnline(String userId) {
        Set<WebSocketSession> sessions = userSessions.get(userId);
        return sessions != null && sessions.stream().anyMatch(this::checkAuthorization);
    }

    public boolean checkAuthorization(WebSocketSession session) {
        if (!session.isOpen()) return false;
        Instant expiresAt = (Instant) session.getAttributes().get("authExpiresAt");
        String sid = (String) session.getAttributes().get("authSessionId");
        String userId = (String) session.getAttributes().get("userId");
        if (expiresAt != null && expiresAt.isAfter(Instant.now()) && authSessions.isActive(sid, userId)) {
            return true;
        }
        removeSession(session);
        try {
            session.close(CloseStatus.POLICY_VIOLATION.withReason("Authentication expired"));
        } catch (IOException e) {
            log.debug("关闭失效 WebSocket 失败: sessionId={}", session.getId());
        }
        return false;
    }

    /**
     * 向指定用户的所有活跃连接推送信令包
     */
    public void sendPacketToUser(String userId, WsChatPacket packet) {
        sendPacketToUserExcept(userId, null, packet);
    }

    /**
     * 向指定用户除 excludeSessionId 外的所有活跃连接推送信令包（多端自同步）
     */
    public void sendPacketToUserExcept(String userId, String excludeSessionId, WsChatPacket packet) {
        Set<WebSocketSession> sessions = userSessions.get(userId);
        if (sessions == null || sessions.isEmpty()) {
            return;
        }

        for (WebSocketSession session : sessions) {
            if (excludeSessionId != null && excludeSessionId.equals(session.getId())) {
                continue;
            }
            if (session.isOpen()) {
                sendPacket(session, packet);
            }
        }
    }

    /**
     * 向指定 Session 单发信令包
     */
    public void sendPacket(WebSocketSession session, WsChatPacket packet) {
        if (session == null || !checkAuthorization(session)) {
            return;
        }
        try {
            String json = objectMapper.writeValueAsString(packet);
            synchronized (session) {
                if (session.isOpen()) {
                    session.sendMessage(new TextMessage(json));
                }
            }
        } catch (IOException e) {
            log.error("WebSocket 消息推送失败: sessionId={}, err={}", session.getId(), e.getMessage());
        }
    }
}
