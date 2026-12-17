package com.werun.icephone.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.werun.icephone.dto.auth.LoginRequest;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.util.Map;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = "feed.pin.max-count=2")
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class FeedPinControllerTest {

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    private String obtainToken(String phone) throws Exception {
        LoginRequest request = LoginRequest.builder()
                .phone(phone)
                .password("123456")
                .build();

        MvcResult result = mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(request)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andReturn();

        Map<?, ?> map = objectMapper.readValue(
                result.getResponse().getContentAsString(StandardCharsets.UTF_8), Map.class);
        Map<?, ?> data = (Map<?, ?>) map.get("data");
        return (String) data.get("token");
    }

    private String dataString(MvcResult result, String field) throws Exception {
        Map<?, ?> map = objectMapper.readValue(
                result.getResponse().getContentAsString(StandardCharsets.UTF_8), Map.class);
        return String.valueOf(((Map<?, ?>) map.get("data")).get(field));
    }

    @Test
    @DisplayName("教师置顶后列表置顶优先，重复置顶不刷新置顶时间")
    void testPinAndSort() throws Exception {
        String teacherToken = obtainToken("13900000001");

        MvcResult first = mockMvc.perform(post("/api/feed/posts/post_4/pin")
                        .header("Authorization", "Bearer " + teacherToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.isPinned").value(true))
                .andExpect(jsonPath("$.data.pinnedAt").isNotEmpty())
                .andReturn();

        String pinnedAt = dataString(first, "pinnedAt");

        mockMvc.perform(post("/api/feed/posts/post_4/pin")
                        .header("Authorization", "Bearer " + teacherToken))
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.pinnedAt").value(pinnedAt));

        mockMvc.perform(get("/api/feed/posts")
                        .header("Authorization", "Bearer " + teacherToken)
                        .param("page", "1")
                        .param("size", "10"))
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.records[0].id").value("post_4"))
                .andExpect(jsonPath("$.data.records[0].isPinned").value(true));
    }

    @Test
    @DisplayName("学生置顶返回 403，未登录返回 401")
    void testPermission() throws Exception {
        String studentToken = obtainToken("13800000001");

        mockMvc.perform(post("/api/feed/posts/post_1/pin")
                        .header("Authorization", "Bearer " + studentToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(403))
                .andExpect(jsonPath("$.message").value("仅教师具备置顶动态权限"));

        mockMvc.perform(delete("/api/feed/posts/post_1/pin")
                        .header("Authorization", "Bearer " + studentToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(403))
                .andExpect(jsonPath("$.message").value("仅教师具备取消置顶动态权限"));

        mockMvc.perform(post("/api/feed/posts/post_1/pin"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(401));
    }

    @Test
    @DisplayName("超过上限返回 400，删除或取消置顶后可再次置顶")
    void testLimitAndDeleteAndUnpin() throws Exception {
        String teacherToken = obtainToken("13900000001");

        mockMvc.perform(post("/api/feed/posts/post_4/pin")
                        .header("Authorization", "Bearer " + teacherToken))
                .andExpect(jsonPath("$.code").value(200));

        mockMvc.perform(post("/api/feed/posts/post_3/pin")
                        .header("Authorization", "Bearer " + teacherToken))
                .andExpect(jsonPath("$.code").value(200));

        mockMvc.perform(post("/api/feed/posts/post_2/pin")
                        .header("Authorization", "Bearer " + teacherToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(400))
                .andExpect(jsonPath("$.message").value("最多只能置顶 2 条动态"));

        // 删除置顶动态后释放一个置顶名额
        mockMvc.perform(delete("/api/feed/posts/post_4")
                        .header("Authorization", "Bearer " + teacherToken))
                .andExpect(jsonPath("$.code").value(200));

        mockMvc.perform(post("/api/feed/posts/post_2/pin")
                        .header("Authorization", "Bearer " + teacherToken))
                .andExpect(jsonPath("$.code").value(200));

        // 取消置顶幂等
        mockMvc.perform(delete("/api/feed/posts/post_3/pin")
                        .header("Authorization", "Bearer " + teacherToken))
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.isPinned").value(false));

        mockMvc.perform(delete("/api/feed/posts/post_3/pin")
                        .header("Authorization", "Bearer " + teacherToken))
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.isPinned").value(false));
    }

    @Test
    @DisplayName("置顶不存在的动态返回 404")
    void testPinNotFound() throws Exception {
        String teacherToken = obtainToken("13900000001");

        mockMvc.perform(post("/api/feed/posts/not_exists/pin")
                        .header("Authorization", "Bearer " + teacherToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(404))
                .andExpect(jsonPath("$.message").value("动态不存在或已被删除"));
    }
}