package com.werun.icephone.websocket;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.werun.icephone.dto.auth.LoginRequest;
import com.werun.icephone.dto.auth.AuthResponse;
import com.werun.icephone.dto.auth.RefreshTokenRequest;
import com.werun.icephone.service.AuthService;
import com.werun.icephone.dto.chat.WsChatPacket;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.web.socket.TextMessage;
import org.springframework.web.socket.WebSocketSession;
import org.springframework.web.socket.client.standard.StandardWebSocketClient;
import org.springframework.web.socket.handler.TextWebSocketHandler;

import java.net.URI;
import java.util.concurrent.CompletableFuture;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@ActiveProfiles("test")
class ChatWebSocketIntegrationTest {

    @LocalServerPort
    private int port;

    @Autowired
    private AuthService authService;

    private final ObjectMapper objectMapper = new ObjectMapper();

    @Test
    @DisplayName("WebSocket 鉴权连接与 PING/PONG 心跳交互")
    void testWebSocketConnectionAndPingPong() throws Exception {
        String token = login().getAccessToken();
        URI uri = new URI("ws://localhost:" + port + "/ws/chat?token=" + token);

        StandardWebSocketClient client = new StandardWebSocketClient();
        CompletableFuture<WsChatPacket> future = new CompletableFuture<>();

        WebSocketSession session = client.execute(new TextWebSocketHandler() {
            @Override
            protected void handleTextMessage(WebSocketSession session, TextMessage message) throws Exception {
                WsChatPacket packet = objectMapper.readValue(message.getPayload(), WsChatPacket.class);
                if ("PONG".equalsIgnoreCase(packet.getEvent())) {
                    future.complete(packet);
                }
            }
        }, null, uri).get(5, TimeUnit.SECONDS);

        assertTrue(session.isOpen(), "WebSocket 连接必须成功建立");

        // 发送 PING 心跳信令
        WsChatPacket pingPacket = WsChatPacket.builder().action("PING").build();
        session.sendMessage(new TextMessage(objectMapper.writeValueAsString(pingPacket)));

        // 等待 PONG 回复
        WsChatPacket pongPacket = future.get(5, TimeUnit.SECONDS);
        assertNotNull(pongPacket);
        assertEquals("PONG", pongPacket.getEvent());

        session.close();
    }

    @Test
    @DisplayName("WebSocket 单聊发送与服务端 ACK 回执确认")
    void testWebSocketSendMessageAndAck() throws Exception {
        String token = login().getAccessToken();
        URI uri = new URI("ws://localhost:" + port + "/ws/chat?token=" + token);

        StandardWebSocketClient client = new StandardWebSocketClient();
        CompletableFuture<WsChatPacket> ackFuture = new CompletableFuture<>();

        WebSocketSession session = client.execute(new TextWebSocketHandler() {
            @Override
            protected void handleTextMessage(WebSocketSession session, TextMessage message) throws Exception {
                WsChatPacket packet = objectMapper.readValue(message.getPayload(), WsChatPacket.class);
                if ("ACK".equalsIgnoreCase(packet.getEvent())) {
                    ackFuture.complete(packet);
                }
            }
        }, null, uri).get(5, TimeUnit.SECONDS);

        WsChatPacket sendPacket = WsChatPacket.builder()
                .action("SEND")
                .clientMsgId("ws_test_msg_999")
                .receiverId("u_student_2")
                .content("来自集成测试的 WebSocket 单聊消息")
                .msgType("TEXT")
                .build();

        session.sendMessage(new TextMessage(objectMapper.writeValueAsString(sendPacket)));

        WsChatPacket ackPacket = ackFuture.get(5, TimeUnit.SECONDS);
        assertNotNull(ackPacket);
        assertEquals("ACK", ackPacket.getEvent());
        assertEquals("ws_test_msg_999", ackPacket.getClientMsgId());
        assertEquals("SUCCESS", ackPacket.getStatus());

        session.close();
    }
    @Test
    void revokedSessionClosesEstablishedSocketOnNextActivity() throws Exception {
        AuthResponse login = login();
        URI uri = new URI("ws://localhost:" + port + "/ws/chat?token=" + login.getAccessToken());
        CompletableFuture<org.springframework.web.socket.CloseStatus> closed = new CompletableFuture<>();
        WebSocketSession socket = new StandardWebSocketClient().execute(new TextWebSocketHandler() {
            @Override
            public void afterConnectionClosed(WebSocketSession session, org.springframework.web.socket.CloseStatus status) {
                closed.complete(status);
            }
        }, null, uri).get(5, TimeUnit.SECONDS);
        try {
            authService.logout(RefreshTokenRequest.builder().refreshToken(login.getRefreshToken()).build());
            socket.sendMessage(new TextMessage("{\"action\":\"PING\"}"));
            assertEquals(1008, closed.get(5, TimeUnit.SECONDS).getCode());
        } finally {
            socket.close();
        }
    }

    private AuthResponse login() {
        return authService.login(LoginRequest.builder().phone("13800000001").password("123456").build());
    }
}
