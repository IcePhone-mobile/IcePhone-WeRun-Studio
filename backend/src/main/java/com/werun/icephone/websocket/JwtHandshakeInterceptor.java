package com.werun.icephone.websocket;

import com.auth0.jwt.interfaces.DecodedJWT;
import com.werun.icephone.common.security.JwtUtils;
import com.werun.icephone.service.AuthSessionService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.http.HttpStatus;
import org.springframework.http.server.ServerHttpRequest;
import org.springframework.http.server.ServerHttpResponse;
import org.springframework.stereotype.Component;
import org.springframework.util.StringUtils;
import org.springframework.web.socket.WebSocketHandler;
import org.springframework.web.socket.server.HandshakeInterceptor;

import java.net.URI;
import java.util.Map;

@Slf4j
@Component
@RequiredArgsConstructor
public class JwtHandshakeInterceptor implements HandshakeInterceptor {

    private final AuthSessionService sessions;

    @Override
    public boolean beforeHandshake(ServerHttpRequest request,
                                   ServerHttpResponse response,
                                   WebSocketHandler wsHandler,
                                   Map<String, Object> attributes) {
        String token = null;

        // 1. 尝试从 Query 参数中提取: /ws/chat?token=...
        URI uri = request.getURI();
        if (uri.getQuery() != null) {
            String[] queryParams = uri.getQuery().split("&");
            for (String param : queryParams) {
                String[] pair = param.split("=", 2);
                if (pair.length == 2 && "token".equalsIgnoreCase(pair[0])) {
                    token = pair[1];
                    break;
                }
            }
        }

        // 2. 尝试从 Authorization Header 中提取
        if (!StringUtils.hasText(token)) {
            String authHeader = request.getHeaders().getFirst("Authorization");
            if (StringUtils.hasText(authHeader) && authHeader.startsWith("Bearer ")) {
                token = authHeader.substring(7);
            }
        }

        // 3. 校验 Token 并提取用户 ID
        if (StringUtils.hasText(token)) {
            DecodedJWT jwt = sessions.authenticateAccess(token);
            if (jwt != null) {
                attributes.put("userId", jwt.getSubject());
                attributes.put("authSessionId", jwt.getClaim(JwtUtils.SESSION_ID).asString());
                attributes.put("authExpiresAt", jwt.getExpiresAtAsInstant());
                log.info("WebSocket 握手鉴权成功: userId={}", jwt.getSubject());
                return true;
            }
        }

        log.warn("WebSocket 握手被拦截: 缺失有效 Token");
        response.setStatusCode(HttpStatus.UNAUTHORIZED);
        return false;
    }

    @Override
    public void afterHandshake(ServerHttpRequest request,
                               ServerHttpResponse response,
                               WebSocketHandler wsHandler,
                               Exception exception) {
        // 握手完成无需额外处理
    }
}
