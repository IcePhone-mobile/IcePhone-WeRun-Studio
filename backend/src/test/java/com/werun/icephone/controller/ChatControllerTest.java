package com.werun.icephone.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.werun.icephone.dto.auth.LoginRequest;
import com.werun.icephone.dto.chat.SendMessageRequest;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.transaction.annotation.Transactional;

import java.util.Map;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class ChatControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    private String obtainToken(String phone, String password) throws Exception {
        LoginRequest loginRequest = LoginRequest.builder()
                .phone(phone)
                .password(password)
                .build();

        MvcResult result = mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginRequest)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andReturn();

        String responseJson = result.getResponse().getContentAsString(java.nio.charset.StandardCharsets.UTF_8);
        Map<?, ?> map = objectMapper.readValue(responseJson, Map.class);
        Map<?, ?> data = (Map<?, ?>) map.get("data");
        return (String) data.get("token");
    }

    @Test
    @DisplayName("通过 Token 能够查询当前用户的最近会话列表")
    void testGetConversations() throws Exception {
        String token = obtainToken("13800000001", "123456");

        mockMvc.perform(get("/api/chat/conversations")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data").isArray());
    }

    @Test
    @DisplayName("分页拉取与指定好友的历史聊天记录")
    void testGetMessages() throws Exception {
        String token = obtainToken("13800000001", "123456");

        mockMvc.perform(get("/api/chat/messages/u_teacher_1?page=1&size=10")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data").isArray());
    }

    @Test
    @DisplayName("HTTP 方式发送单聊消息")
    void testSendMessageHttp() throws Exception {
        String token = obtainToken("13800000001", "123456");

        SendMessageRequest request = SendMessageRequest.builder()
                .clientMsgId("mock_http_send_01")
                .receiverId("u_student_2")
                .content("测试通过 HTTP 接口发送单聊消息")
                .msgType("TEXT")
                .build();

        mockMvc.perform(post("/api/chat/send")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(request)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.content").value("测试通过 HTTP 接口发送单聊消息"));
    }

    @Test
    @DisplayName("标记与指定联系人的消息为已读")
    void testMarkAsRead() throws Exception {
        String token = obtainToken("13800000001", "123456");

        mockMvc.perform(post("/api/chat/read/u_teacher_1")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200));
    }

    @Test
    @DisplayName("测试聊天图片与文件上传接口")
    void testUploadChatFile() throws Exception {
        String token = obtainToken("13800000001", "123456");

        MockMultipartFile file = new MockMultipartFile(
                "file",
                "test_avatar.png",
                "image/png",
                "Mock Image Binary Data".getBytes()
        );

        mockMvc.perform(multipart("/api/chat/upload")
                        .file(file)
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.url").exists())
                .andExpect(jsonPath("$.data.fileName").value("test_avatar.png"));
    }

    @Test
    @DisplayName("游标历史分页、单会话增量补齐、全局补偿与水位已读接口")
    void testCursorSyncAndWatermarkReadEndpoints() throws Exception {
        String token = obtainToken("13800000001", "123456");

        mockMvc.perform(get("/api/chat/messages/u_teacher_1?limit=2")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.length()").value(2))
                .andExpect(jsonPath("$.data[0].seq").value(3))
                .andExpect(jsonPath("$.data[1].seq").value(4));

        mockMvc.perform(get("/api/chat/messages/u_teacher_1?beforeSeq=3&limit=2")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.length()").value(2))
                .andExpect(jsonPath("$.data[0].seq").value(1))
                .andExpect(jsonPath("$.data[1].seq").value(2));

        mockMvc.perform(get("/api/chat/messages/u_teacher_1/sync?afterSeq=2&limit=10")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.hasMore").value(false))
                .andExpect(jsonPath("$.data.messages.length()").value(2))
                .andExpect(jsonPath("$.data.nextAfterSeq").value(4))
                .andExpect(jsonPath("$.data.latestSeq").value(4));

        mockMvc.perform(get("/api/chat/sync")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.serverTime").exists())
                .andExpect(jsonPath("$.data.conversations").isArray())
                .andExpect(jsonPath("$.data.totalUnreadCount").isNumber());

        mockMvc.perform(post("/api/chat/read/u_teacher_1")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"upToSeq\":4}"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200));
    }
}
