package com.werun.icephone.controller;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.werun.icephone.dto.auth.LoginRequest;
import com.werun.icephone.dto.user.UpdateProfileRequest;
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

import java.util.Map;

import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
@Transactional
class UserControllerTest {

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
    @DisplayName("通过 Token 能够成功访问 /api/user/me 获取当前登录用户信息")
    void testGetMyProfile() throws Exception {
        String token = obtainToken("13800000001", "123456");

        mockMvc.perform(get("/api/user/me")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.name").value("李云泽"))
                .andExpect(jsonPath("$.data.role").value("STUDENT"))
                .andExpect(jsonPath("$.data.organization").value("WeRun"))
                .andExpect(jsonPath("$.data.subDepartment").value("前端"));
    }

    @Test
    @DisplayName("未携带 Token 访问受保护接口返回 401 提示")
    void testGetProfileUnauthorized() throws Exception {
        mockMvc.perform(get("/api/user/me"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(401))
                .andExpect(jsonPath("$.message").value("请先登录或登录已过期"));
    }

    @Test
    @DisplayName("成功更新当前用户简介与所属部门")
    void testUpdateProfile() throws Exception {
        String token = obtainToken("13800000001", "123456");

        UpdateProfileRequest request = UpdateProfileRequest.builder()
                .name("李云泽（改）")
                .bio("更新后的个性签名")
                .email("liyunze_new@hit.edu.cn")
                .organization("WeRun")
                .subDepartment("后端")
                .build();

        mockMvc.perform(put("/api/user/profile")
                        .header("Authorization", "Bearer " + token)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(request)))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.name").value("李云泽（改）"))
                .andExpect(jsonPath("$.data.bio").value("更新后的个性签名"))
                .andExpect(jsonPath("$.data.subDepartment").value("后端"));
    }

    @Test
    @DisplayName("旧学生账号通过新版修改部门时清除历史技术方向")
    void testChangeDepartmentWithoutLegacySubDepartment() throws Exception {
        // 用普通学生苏晓月（李云泽已是部门负责人，不允许自行改部门）
        String bearer = "Bearer " + obtainToken("13800000002", "123456");

        mockMvc.perform(put("/api/user/profile").header("Authorization", bearer)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"organization\":\"IcePhone\"}"))
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.organization").value("IcePhone"));

        mockMvc.perform(get("/api/user/me").header("Authorization", bearer))
                .andExpect(jsonPath("$.data.organization").value("IcePhone"))
                .andExpect(jsonPath("$.data.subDepartment").doesNotExist())
                .andExpect(jsonPath("$.data.departmentLead").value(false));
    }

    @Test
    @DisplayName("成功获取通讯录全体成员列表且按教师/部门有序排列")
    void testGetAllContacts() throws Exception {
        String token = obtainToken("13900000001", "123456"); // 教师登录

        mockMvc.perform(get("/api/user/contacts")
                        .header("Authorization", "Bearer " + token))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data").isArray())
                .andExpect(jsonPath("$.data.length()").value(7));
    }

    @Test
    @DisplayName("安全防混淆攻击：使用 Refresh Token 调用业务端点被 JwtInterceptor 拦截拒绝")
    void testAccessBusinessEndpointWithRefreshTokenRejected() throws Exception {
        LoginRequest loginRequest = LoginRequest.builder()
                .phone("13800000001")
                .password("123456")
                .build();

        MvcResult result = mockMvc.perform(post("/api/auth/login")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content(objectMapper.writeValueAsString(loginRequest)))
                .andExpect(status().isOk())
                .andReturn();

        String responseJson = result.getResponse().getContentAsString(java.nio.charset.StandardCharsets.UTF_8);
        Map<?, ?> map = objectMapper.readValue(responseJson, Map.class);
        Map<?, ?> data = (Map<?, ?>) map.get("data");
        String refreshToken = (String) data.get("refreshToken");

        mockMvc.perform(get("/api/user/me")
                        .header("Authorization", "Bearer " + refreshToken))
                .andExpect(jsonPath("$.code").value(401));
    }
}
