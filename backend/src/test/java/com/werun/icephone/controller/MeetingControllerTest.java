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
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.Map;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class MeetingControllerTest {

    private static final DateTimeFormatter ISO = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss");

    @Autowired
    private MockMvc mockMvc;

    @Autowired
    private ObjectMapper objectMapper;

    private String token(String phone) throws Exception {
        LoginRequest request = LoginRequest.builder().phone(phone).password("123456").build();
        MvcResult result = mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(request)))
                .andExpect(status().isOk())
                .andReturn();
        Map<?, ?> body = objectMapper.readValue(
                result.getResponse().getContentAsString(StandardCharsets.UTF_8), Map.class);
        return (String) ((Map<?, ?>) body.get("data")).get("token");
    }

    private Map<String, Object> createBody(String title, String department, List<String> inviteeIds,
                                           LocalDateTime start) {
        return Map.of(
                "title", title,
                "type", "group",
                "startAt", start.format(ISO),
                "endAt", start.plusHours(1).format(ISO),
                "venue", "实验楼 B402",
                "agenda", "接口权限校验",
                "department", department == null ? "" : department,
                "inviteeIds", inviteeIds
        );
    }

    @Test
    @DisplayName("部门负责人只看到本部门会议，教师可跨部门看到全部")
    void listMeetingsScope() throws Exception {
        // 周知远是 WeRun 部门负责人
        mockMvc.perform(get("/api/meetings").header("Authorization", "Bearer " + token("13800000005")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data[?(@.department=='IcePhone')]").isEmpty())
                .andExpect(jsonPath("$.data[?(@.department=='WeRun')]").isNotEmpty());

        mockMvc.perform(get("/api/meetings").header("Authorization", "Bearer " + token("13900000001")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.data[?(@.department=='IcePhone')]").isNotEmpty())
                .andExpect(jsonPath("$.data[?(@.department=='WeRun')]").isNotEmpty());
    }

    @Test
    @DisplayName("普通学生不能改期会议")
    void studentCannotReschedule() throws Exception {
        Map<String, Object> body = Map.of(
                "startAt", LocalDateTime.now().plusDays(3).format(ISO),
                "endAt", LocalDateTime.now().plusDays(3).plusHours(1).format(ISO),
                "reason", "越权测试"
        );
        mockMvc.perform(post("/api/meetings/mt_1/reschedule")
                        .header("Authorization", "Bearer " + token("13800000002"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(body)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(403));
    }

    @Test
    @DisplayName("教师发起会议不能邀请自己与管理员/教师")
    void createMeetingRejectsSelfAndTeacher() throws Exception {
        String lead = token("13900000001");
        LocalDateTime start = LocalDateTime.now().plusDays(2);

        mockMvc.perform(post("/api/meetings")
                        .header("Authorization", "Bearer " + lead)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(
                                createBody("邀请自己", "WeRun", List.of("u_teacher_1"), start))))
                .andExpect(jsonPath("$.code").value(400))
                .andExpect(jsonPath("$.message").value("不需要邀请自己"));

        mockMvc.perform(post("/api/meetings")
                        .header("Authorization", "Bearer " + lead)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(
                                createBody("邀请教师", "WeRun", List.of("u_teacher_2"), start))))
                .andExpect(jsonPath("$.code").value(400))
                .andExpect(jsonPath("$.message").value("不需要邀请管理员/教师"));
    }

    @Test
    @DisplayName("负责人只能管理本部门会议，教师可跨部门审批补签")
    void makeupDecisionPermission() throws Exception {
        // 林嘉怡先对已结束的 IcePhone 会议申请补签
        mockMvc.perform(post("/api/meetings/mt_3/makeup")
                        .header("Authorization", "Bearer " + token("13800000004"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(Map.of("reason", "课程冲突"))))
                .andExpect(jsonPath("$.code").value(200));

        Map<String, Object> decision = Map.of("approved", true, "reason", "核实通过");

        // 普通学生没有管理权
        mockMvc.perform(post("/api/meetings/mt_3/makeup/u_student_4/decide")
                        .header("Authorization", "Bearer " + token("13800000001"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(decision)))
                .andExpect(jsonPath("$.code").value(403))
                .andExpect(jsonPath("$.message").value("只有部门负责人或管理员/教师可以管理会议"));

        // 负责人不能审批外部门会议的补签
        mockMvc.perform(post("/api/meetings/mt_3/makeup/u_student_4/decide")
                        .header("Authorization", "Bearer " + token("13800000005"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(decision)))
                .andExpect(jsonPath("$.code").value(403))
                .andExpect(jsonPath("$.message").value("只能管理本部门的会议"));

        // 教师可跨部门审批
        mockMvc.perform(post("/api/meetings/mt_3/makeup/u_student_4/decide")
                        .header("Authorization", "Bearer " + token("13900000001"))
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(decision)))
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.invitees[?(@.userId=='u_student_4')].makeup.state")
                        .value("approved"));
    }

    @Test
    @DisplayName("产出归档后不可覆盖")
    void outputCannotBeOverwritten() throws Exception {
        String teacher = token("13900000001");
        Map<String, Object> output = Map.of("content", "交流成果已定稿", "minutes", "", "actions", "");

        mockMvc.perform(post("/api/meetings/mt_3/output")
                        .header("Authorization", "Bearer " + teacher)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(output)))
                .andExpect(jsonPath("$.code").value(200));

        mockMvc.perform(post("/api/meetings/mt_3/output")
                        .header("Authorization", "Bearer " + teacher)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(output)))
                .andExpect(jsonPath("$.code").value(400))
                .andExpect(jsonPath("$.message").value("产出已归档，不可覆盖"));
    }
}
