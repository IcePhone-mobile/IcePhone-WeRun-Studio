package com.werun.icephone.controller;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

/**
 * 走真实 JWT 过滤器与 JSON 序列化的任务模块接口契约测试。
 */
@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class TaskControllerTest {

    private static final DateTimeFormatter MINUTE = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm");

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    @Autowired
    private JdbcTemplate jdbcTemplate;

    @BeforeEach
    void makeWeRunLead() {
        jdbcTemplate.update("UPDATE sys_user SET is_department_lead = FALSE WHERE role = 'STUDENT'");
        jdbcTemplate.update("UPDATE sys_user SET is_department_lead = TRUE WHERE id = 'u_student_1'");
    }

    @Test
    void workspaceRequiresJwtAndExposesRoleCapabilities() throws Exception {
        mockMvc.perform(get("/api/tasks/workspace"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(401));

        JsonNode teacher = ok(get("/api/tasks/workspace"), login("13900000001"));
        assertTrue(teacher.path("canViewStats").asBoolean());
        assertTrue(teacher.path("canCreateWork").asBoolean());
        assertFalse(teacher.path("serverNow").asText().isEmpty());
        assertTrue(teacher.path("projects").isArray());
        assertTrue(teacher.path("standaloneTasks").isArray());

        JsonNode lead = ok(get("/api/tasks/workspace"), login("13800000001"));
        assertTrue(lead.path("canViewStats").asBoolean());
        assertTrue(lead.path("canCreateWork").asBoolean());

        JsonNode member = ok(get("/api/tasks/workspace"), login("13800000002"));
        assertFalse(member.path("canViewStats").asBoolean());
        assertFalse(member.path("canCreateWork").asBoolean());
    }

    @Test
    void projectLifecycleAndStatisticsOverHttp() throws Exception {
        String lead = login("13800000001");
        String member = login("13800000002");
        LocalDateTime now = LocalDateTime.now().withSecond(0).withNano(0);
        String due = now.plusDays(2).format(MINUTE);

        Map<String, Object> projectBody = new LinkedHashMap<>();
        projectBody.put("title", "接口联调验收项目");
        projectBody.put("goal", "验证 JWT 下的任务完整流转与错误包装");
        projectBody.put("deliverable", "通过测试的可演示成果");
        projectBody.put("dueAt", due);
        projectBody.put("scope", "WeRun");
        projectBody.put("participantIds", List.of("u_student_2"));
        projectBody.put("requestId", "controller-project-1");
        JsonNode project = ok(post("/api/tasks/projects"), lead, projectBody);
        String projectId = project.path("id").asText();
        assertTrue(project.path("canManage").asBoolean());
        assertEquals("WeRun", project.path("scope").asText());
        assertEquals(0, project.path("tasks").size());

        Map<String, Object> missingTitle = new LinkedHashMap<>(projectBody);
        missingTitle.remove("title");
        missingTitle.put("requestId", "controller-project-invalid");
        JsonNode validation = call(post("/api/tasks/projects"), lead, missingTitle, 400);
        assertTrue(validation.path("message").asText().contains("请填写项目名称"));

        Map<String, Object> taskBody = new LinkedHashMap<>();
        taskBody.put("title", "完成接口联调清单");
        taskBody.put("goal", "确认关键接口状态与错误码");
        taskBody.put("deliverable", "一份验收记录");
        taskBody.put("dueAt", due);
        taskBody.put("assignmentMode", "ASSIGN");
        taskBody.put("assigneeId", "u_student_2");
        taskBody.put("requiredForClose", true);
        taskBody.put("requestId", "controller-task-1");
        JsonNode task = ok(post("/api/tasks/projects/{projectId}/tasks", projectId), lead, taskBody);
        String taskId = task.path("id").asText();
        assertEquals("TODO", task.path("status").asText());
        assertEquals("u_student_2", task.path("assignee").path("id").asText());

        JsonNode missingVersion = call(post("/api/tasks/{taskId}/start", taskId), member, Map.of(), 400);
        assertEquals("缺少版本号，请刷新后重试", missingVersion.path("message").asText());
        JsonNode started = ok(post("/api/tasks/{taskId}/start", taskId), member,
                Map.of("expectedVersion", task.path("version").asInt()));
        assertEquals("IN_PROGRESS", started.path("status").asText());
        assertTrue(started.path("allowedActions").toString().contains("SUBMIT"));

        JsonNode noEvidence = call(post("/api/tasks/{taskId}/submit", taskId), member,
                Map.of("expectedVersion", started.path("version").asInt()), 400);
        assertTrue(noEvidence.path("message").asText().contains("成果"));

        Map<String, Object> submitBody = new LinkedHashMap<>();
        submitBody.put("summary", "已逐项完成接口联调，记录异常码与验证结果。");
        submitBody.put("link", "https://example.invalid/reports/task-1");
        submitBody.put("expectedVersion", started.path("version").asInt());
        JsonNode submitted = ok(post("/api/tasks/{taskId}/submit", taskId), member, submitBody);
        assertEquals("REVIEW", submitted.path("status").asText());
        assertEquals("PENDING", submitted.path("latestSubmission").path("status").asText());
        assertEquals(1, submitted.path("latestSubmission").path("roundNo").asInt());

        JsonNode stale = call(post("/api/tasks/{taskId}/review", taskId), lead,
                Map.of("decision", "APPROVE", "expectedVersion", started.path("version").asInt()), 409);
        assertEquals(409, stale.path("code").asInt());

        Map<String, Object> reviewBody = new LinkedHashMap<>();
        reviewBody.put("decision", "APPROVE");
        reviewBody.put("comment", "成果清晰，验收通过");
        reviewBody.put("expectedVersion", submitted.path("version").asInt());
        JsonNode done = ok(post("/api/tasks/{taskId}/review", taskId), lead, reviewBody);
        assertEquals("DONE", done.path("status").asText());
        assertFalse(done.path("completedAt").isNull());
        assertEquals("APPROVED", done.path("latestSubmission").path("status").asText());

        JsonNode projectBeforeClose = ok(get("/api/tasks/projects/{projectId}", projectId), lead);
        assertTrue(projectBeforeClose.path("canClose").asBoolean());
        assertEquals(1, projectBeforeClose.path("progress").path("validCount").asInt());
        assertEquals(1, projectBeforeClose.path("progress").path("doneCount").asInt());
        assertEquals(1.0, projectBeforeClose.path("progress").path("rate").asDouble());
        JsonNode closed = ok(post("/api/tasks/projects/{projectId}/close", projectId), lead,
                Map.of("expectedVersion", projectBeforeClose.path("version").asInt()));
        assertTrue(closed.path("closed").asBoolean());
        assertEquals("CLOSED", closed.path("status").asText());
        assertFalse(closed.path("closedAt").isNull());

        LocalDate today = now.toLocalDate();
        JsonNode stats = callGet("/api/tasks/statistics", lead,
                Map.of("department", "WeRun", "taskFilter", "PROJECT", "projectId", projectId,
                        "from", today.minusDays(1) + "T00:00", "to", today.plusDays(3) + "T00:00"), 200);
        assertEquals(1, stats.path("validCount").asInt());
        assertEquals(1, stats.path("doneCount").asInt());
        assertEquals(0, stats.path("currentOverdueCount").asInt());
        assertEquals(0, stats.path("overdueDoneCount").asInt());
        assertEquals(1.0, stats.path("completionRate").asDouble());
        assertEquals(taskId, stats.path("items").get(0).path("id").asText());
    }

    @Test
    void statisticsEnforcesManagementScopeAndZeroDenominatorContract() throws Exception {
        mockMvc.perform(get("/api/tasks/statistics").param("department", "WeRun"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(401));

        String member = login("13800000002");
        mockMvc.perform(get("/api/tasks/statistics").header("Authorization", "Bearer " + member)
                        .param("department", "WeRun"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(403))
                .andExpect(jsonPath("$.message").value("仅管理员/教师或部门负责人可查看任务统计"));

        String lead = login("13800000001");
        mockMvc.perform(get("/api/tasks/statistics").header("Authorization", "Bearer " + lead)
                        .param("department", "IcePhone"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(403))
                .andExpect(jsonPath("$.message").value("部门负责人只能查看本部门任务统计"));

        mockMvc.perform(get("/api/tasks/statistics").header("Authorization", "Bearer " + lead))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.department").value("WeRun"))
                .andExpect(jsonPath("$.data.taskFilter").value("ALL"));

        String teacher = login("13900000001");
        mockMvc.perform(get("/api/tasks/statistics").header("Authorization", "Bearer " + teacher))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(400))
                .andExpect(jsonPath("$.message").value("请选择要统计的部门"));

        JsonNode empty = callGet("/api/tasks/statistics", teacher,
                Map.of("department", "WeRun", "taskFilter", "ALL",
                        "from", "2000-01-01T00:00", "to", "2000-02-01T00:00"), 200);
        assertEquals(0, empty.path("validCount").asInt());
        assertTrue(empty.path("completionRate").isNull());
        assertEquals(0, empty.path("items").size());

        JsonNode badFilter = callGet("/api/tasks/statistics", lead,
                Map.of("department", "WeRun", "taskFilter", "PROJECT"), 400);
        assertEquals("按项目统计时必须选择项目", badFilter.path("message").asText());
        JsonNode badRange = callGet("/api/tasks/statistics", lead,
                Map.of("department", "WeRun", "from", "2026-12-20T00:00", "to", "2026-12-19T00:00"), 400);
        assertTrue(badRange.path("message").asText().contains("早于结束时间"));
    }

    private String login(String phone) throws Exception {
        MvcResult result = mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("phone", phone, "password", "123456"))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andReturn();
        return json(result).path("data").path("token").asText();
    }

    private JsonNode ok(MockHttpServletRequestBuilder request, String token) throws Exception {
        return ok(request, token, null);
    }

    private JsonNode ok(MockHttpServletRequestBuilder request, String token, Object body) throws Exception {
        return call(request, token, body, 200);
    }

    private JsonNode call(MockHttpServletRequestBuilder request, String token, Object body, int expectedCode)
            throws Exception {
        request.header("Authorization", "Bearer " + token);
        if (body != null) {
            request.contentType(MediaType.APPLICATION_JSON).content(objectMapper.writeValueAsBytes(body));
        }
        MvcResult result = mockMvc.perform(request).andExpect(status().isOk()).andReturn();
        JsonNode root = json(result);
        assertEquals(expectedCode, root.path("code").asInt(), root.toString());
        return expectedCode == 200 ? root.path("data") : root;
    }

    private JsonNode callGet(String path, String token, Map<String, String> params, int expectedCode)
            throws Exception {
        MockHttpServletRequestBuilder request = get(path).header("Authorization", "Bearer " + token);
        params.forEach(request::param);
        MvcResult result = mockMvc.perform(request).andExpect(status().isOk()).andReturn();
        JsonNode root = json(result);
        assertEquals(expectedCode, root.path("code").asInt(), root.toString());
        return expectedCode == 200 ? root.path("data") : root;
    }

    private JsonNode json(MvcResult result) throws Exception {
        return objectMapper.readTree(result.getResponse().getContentAsString(StandardCharsets.UTF_8));
    }
}
