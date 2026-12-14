package com.werun.icephone.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.werun.icephone.dto.auth.LoginRequest;
import com.werun.icephone.dto.feed.CreateCommentRequest;
import com.werun.icephone.dto.feed.CreatePostRequest;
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

import java.util.List;
import java.util.Map;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class FeedControllerTest {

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
    @DisplayName("GET /api/feed/posts: 分页拉取社区动态列表")
    void testGetPosts() throws Exception {
        String token = obtainToken("13800000001", "123456");

        mockMvc.perform(get("/api/feed/posts")
                        .header("Authorization", "Bearer " + token)
                        .param("page", "1")
                        .param("size", "10"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.records").isArray())
                .andExpect(jsonPath("$.data.records[0].authorName").isNotEmpty())
                .andExpect(jsonPath("$.data.records[0].department").isNotEmpty());
    }

    @Test
    @DisplayName("POST /api/feed/posts: 发布带图组织动态")
    void testCreatePost() throws Exception {
        String token = obtainToken("13800000001", "123456");

        CreatePostRequest request = CreatePostRequest.builder()
                .content("【Controller测试】发布全新技术动态！")
                .images(List.of("https://example.com/img1.jpg"))
                .build();

        mockMvc.perform(post("/api/feed/posts")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(request)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.content").value("【Controller测试】发布全新技术动态！"))
                .andExpect(jsonPath("$.data.authorName").value("李云泽"))
                .andExpect(jsonPath("$.data.images.length()").value(1));
    }

    @Test
    @DisplayName("POST /api/feed/posts/{id}/like: 切换动态点赞状态")
    void testToggleLike() throws Exception {
        String token = obtainToken("13800000002", "123456"); // 苏晓月

        mockMvc.perform(post("/api/feed/posts/post_1/like")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.isLiked").value(true))
                .andExpect(jsonPath("$.data.likeCount").value(17));
    }

    @Test
    @DisplayName("POST & GET /api/feed/posts/{id}/comments: 发表与拉取动态评论")
    void testComments() throws Exception {
        String token = obtainToken("13800000001", "123456");

        CreateCommentRequest commentReq = CreateCommentRequest.builder()
                .content("HTTP 接口级评论测试通过！")
                .build();

        // 1. 发表评论
        mockMvc.perform(post("/api/feed/posts/post_1/comments")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(commentReq)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.userName").value("李云泽"))
                .andExpect(jsonPath("$.data.content").value("HTTP 接口级评论测试通过！"));

        // 2. 查询评论列表
        mockMvc.perform(get("/api/feed/posts/post_1/comments")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data").isArray())
                .andExpect(jsonPath("$.data.length()").value(3)); // 初始2条 + 新建1条
    }

    @Test
    @DisplayName("DELETE /api/feed/posts/{id}: 教师删帖成功 (200)")
    void testDeletePostByTeacher() throws Exception {
        String teacherToken = obtainToken("13900000001", "123456"); // 周明辉(教师)

        mockMvc.perform(delete("/api/feed/posts/post_4")
                        .header("Authorization", "Bearer " + teacherToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.message").value("动态删除成功"));
    }

    @Test
    @DisplayName("DELETE /api/feed/posts/{id}: 学生删帖被拒绝 (403)")
    void testDeletePostByStudentForbidden() throws Exception {
        String studentToken = obtainToken("13800000001", "123456"); // 李云泽(学生)

        mockMvc.perform(delete("/api/feed/posts/post_1")
                        .header("Authorization", "Bearer " + studentToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(403))
                .andExpect(jsonPath("$.message").value("仅教师具备删除动态权限"));
    }
}
