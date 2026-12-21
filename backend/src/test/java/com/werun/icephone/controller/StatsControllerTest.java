package com.werun.icephone.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.werun.icephone.dto.auth.LoginRequest;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class StatsControllerTest {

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

        String responseJson = result.getResponse().getContentAsString(StandardCharsets.UTF_8);
        Map<?, ?> map = objectMapper.readValue(responseJson, Map.class);
        Map<?, ?> data = (Map<?, ?>) map.get("data");
        return (String) data.get("token");
    }

    @Test
    @DisplayName("GET /api/stats/monthly: 教师成功拉取学生月度统计与排行榜")
    void testGetMonthlyStatsByTeacher() throws Exception {
        String teacherToken = obtainToken("13900000001", "123456");

        mockMvc.perform(get("/api/stats/monthly")
                        .header("Authorization", "Bearer " + teacherToken)
                        .param("month", "2026-10")
                        .param("department", "全部部门"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data").isArray())
                .andExpect(jsonPath("$.data.length()").value(5))
                .andExpect(jsonPath("$.data[0].userName").isNotEmpty())
                .andExpect(jsonPath("$.data[0].postCount").isNumber());
    }

    @Test
    @DisplayName("GET /api/stats/overview: 教师获取数据大盘宏观指标")
    void testGetOverviewByTeacher() throws Exception {
        String teacherToken = obtainToken("13900000001", "123456");

        mockMvc.perform(get("/api/stats/overview")
                        .header("Authorization", "Bearer " + teacherToken)
                        .param("month", "2026-10"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.month").value("2026-10"))
                .andExpect(jsonPath("$.data.totalPosts").isNumber())
                .andExpect(jsonPath("$.data.activeStudentCount").isNumber())
                .andExpect(jsonPath("$.data.topPoster").isNotEmpty());
    }

    @Test
    @DisplayName("GET /api/stats/students/{id}/posts: 教师穿透查看学生发帖明细")
    void testGetStudentPostsByTeacher() throws Exception {
        String teacherToken = obtainToken("13900000001", "123456");

        mockMvc.perform(get("/api/stats/students/u_student_1/posts")
                        .header("Authorization", "Bearer " + teacherToken)
                        .param("month", "2026-10"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data").isArray())
                .andExpect(jsonPath("$.data[0].authorName").value("李云泽"));
    }

    @Test
    @DisplayName("GET /api/stats/export: 教师成功下载带有 UTF-8 BOM 的 CSV 报表")
    void testExportStatsByTeacher() throws Exception {
        String teacherToken = obtainToken("13900000001", "123456");

        MvcResult result = mockMvc.perform(get("/api/stats/export")
                        .header("Authorization", "Bearer " + teacherToken)
                        .param("month", "2026-10")
                        .param("department", "全部部门"))
                .andExpect(status().isOk())
                .andExpect(header().string(HttpHeaders.CONTENT_TYPE, "text/csv; charset=UTF-8"))
                .andExpect(header().exists(HttpHeaders.CONTENT_DISPOSITION))
                .andReturn();

        byte[] content = result.getResponse().getContentAsByteArray();
        assertTrue(content.length > 0);
        String csvString = new String(content, StandardCharsets.UTF_8);
        assertTrue(csvString.startsWith("\uFEFF"));
        assertTrue(csvString.contains("学号,姓名,性别"));
    }

    @Test
    @DisplayName("GET /api/stats/monthly: 学生越权调用看板直接拦截并返回 403")
    void testStudentAccessForbidden() throws Exception {
        String studentToken = obtainToken("13800000001", "123456");

        mockMvc.perform(get("/api/stats/monthly")
                        .header("Authorization", "Bearer " + studentToken))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(403))
                .andExpect(jsonPath("$.message").value("仅教师具备访问数据看板的权限"));
    }
}
