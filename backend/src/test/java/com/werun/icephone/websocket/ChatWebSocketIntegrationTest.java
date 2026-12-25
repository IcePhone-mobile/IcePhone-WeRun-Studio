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
        assertNotNull(ackPacket.getPairKey());
        assertNotNull(ackPacket.getSeq());
        assertTrue(ackPacket.getSeq() >= 1L);

        session.close();
    }

    @Test
    @DisplayName("WebSocket 自发消息返回脱敏 400 ERROR 包")
    void testWebSocketRejectsSelfSendWithErrorCode() throws Exception {
        String token = login().getAccessToken();
        URI uri = new URI("ws://localhost:" + port + "/ws/chat?token=" + token);

        CompletableFuture<WsChatPacket> errorFuture = new CompletableFuture<>();
        WebSocketSession session = new StandardWebSocketClient().execute(new TextWebSocketHandler() {
            @Override
            protected void handleTextMessage(WebSocketSession session, TextMessage message) throws Exception {
                WsChatPacket packet = objectMapper.readValue(message.getPayload(), WsChatPacket.class);
                if ("ERROR".equalsIgnoreCase(packet.getEvent())) {
                    errorFuture.complete(packet);
                }
            }
        }, null, uri).get(5, TimeUnit.SECONDS);

        WsChatPacket sendPacket = WsChatPacket.builder()
                .action("SEND")
                .clientMsgId("ws_self_err_1")
                .receiverId("u_student_1")
                .content("不允许给自己发")
                .msgType("TEXT")
                .build();
        session.sendMessage(new TextMessage(objectMapper.writeValueAsString(sendPacket)));

        WsChatPacket err = errorFuture.get(5, TimeUnit.SECONDS);
        assertEquals(400, err.getCode());
        assertEquals("ws_self_err_1", err.getClientMsgId());
        assertEquals("不能给自己发送消息", err.getMessage());

        session.close();
    }

    @Test
    @DisplayName("同账号双设备自同步、接收方实时收信及 READ 水位回执")
    void testMultiDeviceSyncAndWatermarkReadReceipt() throws Exception {
        AuthResponse senderDev1Auth = login();
        AuthResponse senderDev2Auth = login();
        AuthResponse receiverAuth = authService.login(
                LoginRequest.builder().phone("13800000004").password("123456").build());

        CompletableFuture<WsChatPacket> dev1Ack = new CompletableFuture<>();
        CompletableFuture<Boolean> dev1Echoed = new CompletableFuture<>();
        CompletableFuture<WsChatPacket> dev2Msg = new CompletableFuture<>();
        CompletableFuture<WsChatPacket> recvMsg = new CompletableFuture<>();
        CompletableFuture<WsChatPacket> senderReceipt = new CompletableFuture<>();

        StandardWebSocketClient client = new StandardWebSocketClient();
        WebSocketSession dev1 = client.execute(new TextWebSocketHandler() {
            @Override
            protected void handleTextMessage(WebSocketSession session, TextMessage message) throws Exception {
                WsChatPacket p = objectMapper.readValue(message.getPayload(), WsChatPacket.class);
                if ("ACK".equalsIgnoreCase(p.getEvent()) && "ws_multi_1".equals(p.getClientMsgId())) {
                    dev1Ack.complete(p);
                } else if ("MESSAGE".equalsIgnoreCase(p.getEvent()) && "ws_multi_1".equals(p.getClientMsgId())) {
                    dev1Echoed.complete(true);
                } else if ("READ_RECEIPT".equalsIgnoreCase(p.getEvent()) && "u_student_4".equals(p.getPeerId())) {
                    senderReceipt.complete(p);
                }
            }
        }, null, new URI("ws://localhost:" + port + "/ws/chat?token=" + senderDev1Auth.getAccessToken()))
                .get(5, TimeUnit.SECONDS);

        WebSocketSession dev2 = client.execute(new TextWebSocketHandler() {
            @Override
            protected void handleTextMessage(WebSocketSession session, TextMessage message) throws Exception {
                WsChatPacket p = objectMapper.readValue(message.getPayload(), WsChatPacket.class);
                if ("MESSAGE".equalsIgnoreCase(p.getEvent()) && "ws_multi_1".equals(p.getClientMsgId())) {
                    dev2Msg.complete(p);
                }
            }
        }, null, new URI("ws://localhost:" + port + "/ws/chat?token=" + senderDev2Auth.getAccessToken()))
                .get(5, TimeUnit.SECONDS);

        WebSocketSession receiver = client.execute(new TextWebSocketHandler() {
            @Override
            protected void handleTextMessage(WebSocketSession session, TextMessage message) throws Exception {
                WsChatPacket p = objectMapper.readValue(message.getPayload(), WsChatPacket.class);
                if ("MESSAGE".equalsIgnoreCase(p.getEvent()) && "ws_multi_1".equals(p.getClientMsgId())) {
                    recvMsg.complete(p);
                }
            }
        }, null, new URI("ws://localhost:" + port + "/ws/chat?token=" + receiverAuth.getAccessToken()))
                .get(5, TimeUnit.SECONDS);

        try {
            WsChatPacket send = WsChatPacket.builder()
                    .action("SEND")
                    .clientMsgId("ws_multi_1")
                    .receiverId("u_student_4")
                    .content("多端同步测试消息")
                    .msgType("TEXT")
                    .build();
            dev1.sendMessage(new TextMessage(objectMapper.writeValueAsString(send)));

            WsChatPacket ack = dev1Ack.get(5, TimeUnit.SECONDS);
            WsChatPacket syncedOnDev2 = dev2Msg.get(5, TimeUnit.SECONDS);
            WsChatPacket delivered = recvMsg.get(5, TimeUnit.SECONDS);

            assertEquals(ack.getSeq(), syncedOnDev2.getSeq());
            assertEquals(ack.getSeq(), delivered.getSeq());
            assertEquals(ack.getPairKey(), delivered.getPairKey());
            assertFalse(dev1Echoed.isDone(), "来源连接不应收到重复 echo MESSAGE");

            // 接收方上报 READ 水位
            WsChatPacket read = WsChatPacket.builder()
                    .action("READ")
                    .peerId("u_student_1")
                    .upToSeq(delivered.getSeq())
                    .build();
            receiver.sendMessage(new TextMessage(objectMapper.writeValueAsString(read)));

            WsChatPacket receipt = senderReceipt.get(5, TimeUnit.SECONDS);
            assertEquals("u_student_4", receipt.getPeerId());
            assertEquals(delivered.getSeq(), receipt.getUpToSeq());
        } finally {
            dev1.close();
            dev2.close();
            receiver.close();
        }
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
