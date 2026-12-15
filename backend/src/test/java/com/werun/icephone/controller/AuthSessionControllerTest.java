package com.werun.icephone.controller;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.MediaType;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.context.jdbc.Sql;
import org.springframework.test.web.servlet.MockMvc;

import java.util.Map;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest
@AutoConfigureMockMvc
@ActiveProfiles("test")
class AuthSessionControllerTest {
    @Autowired private MockMvc mvc;
    @Autowired private ObjectMapper json;

    @Test
    void logoutRevokesBothTokensAndDoesNotRevokeOtherDevice() throws Exception {
        JsonNode device = login();
        JsonNode other = login();
        String refresh = token(device, "refreshToken");
        assertEquals(200, postAuth("logout", Map.of("refreshToken", refresh)).path("code").asInt());
        assertEquals(200, postAuth("logout", Map.of("refreshToken", refresh)).path("code").asInt());
        assertEquals(401, postAuth("refresh", Map.of("refreshToken", refresh)).path("code").asInt());
        assertAccess(device, 401);
        assertAccess(other, 200);
    }

    @Test
    void refreshRotatesAndReuseRevokesTheSession() throws Exception {
        JsonNode device = login();
        String original = token(device, "refreshToken");
        JsonNode result = postAuth("refresh", Map.of("refreshToken", original));
        assertEquals(200, result.path("code").asInt());
        JsonNode rotated = result.path("data");
        assertNotEquals(original, token(rotated, "refreshToken"));
        assertAccess(rotated, 200);
        assertEquals(401, postAuth("refresh", Map.of("refreshToken", original)).path("code").asInt());
        assertAccess(rotated, 401);
        assertEquals(401, postAuth("refresh", Map.of("refreshToken", token(rotated, "refreshToken"))).path("code").asInt());
    }

    @Test
    void concurrentRefreshOnlySucceedsOnceAndRevokesSessionOnReuse() throws Exception {
        JsonNode device = login();
        Map<String, String> body = Map.of("refreshToken", token(device, "refreshToken"));
        var executor = Executors.newFixedThreadPool(2);
        try {
            var first = executor.submit(() -> postAuth("refresh", body));
            var second = executor.submit(() -> postAuth("refresh", body));
            var a = first.get(10, TimeUnit.SECONDS);
            var b = second.get(10, TimeUnit.SECONDS);
            assertEquals(601, a.path("code").asInt() + b.path("code").asInt());
            assertAccess((a.path("code").asInt() == 200 ? a : b).path("data"), 401);
        } finally {
            executor.shutdownNow();
        }
    }

    @Test
    @Sql(statements = "DELETE FROM sys_user WHERE phone = '13800000091'", executionPhase = Sql.ExecutionPhase.AFTER_TEST_METHOD)
    void passwordChangeRequiresCurrentPasswordAndRevokesEveryDevice() throws Exception {
        String phone = "13800000091";
        String original = "Test-original-91";
        String replacement = "Test-replacement-91";
        JsonNode register = postAuth("register", Map.of("phone", phone, "password", original,
                "name", "测试成员", "gender", 1, "role", "STUDENT", "organization", "WeRun", "subDepartment", "前端"));
        assertEquals(200, register.path("code").asInt());
        JsonNode device = register.path("data");
        JsonNode anotherDevice = login(phone, original).path("data");
        JsonNode otherAccount = login();
        assertAccess(anotherDevice, 200);

        changePassword(null, original, replacement, 401);
        changePassword(token(device, "accessToken"), "Incorrect-password", replacement, 400);
        changePassword(token(device, "accessToken"), original, original, 400);
        changePassword(token(device, "accessToken"), original, "测".repeat(25), 400);
        assertAccess(device, 200);
        assertAccess(anotherDevice, 200);

        changePassword(token(device, "accessToken"), original, replacement, 200);
        assertAccess(device, 401);
        assertAccess(anotherDevice, 401);
        assertAccess(otherAccount, 200);
        for (JsonNode old : new JsonNode[]{device, anotherDevice}) {
            assertEquals(401, postAuth("refresh", Map.of("refreshToken", token(old, "refreshToken"))).path("code").asInt());
        }
        assertEquals(400, login(phone, original).path("code").asInt());
        JsonNode newLogin = login(phone, replacement);
        assertEquals(200, newLogin.path("code").asInt());
        assertAccess(newLogin.path("data"), 200);
    }

    private void changePassword(String accessToken, String current, String next, int expectedCode) throws Exception {
        var request = put("/api/user/password").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(Map.of("currentPassword", current, "newPassword", next)));
        if (accessToken != null) request.header("Authorization", "Bearer " + accessToken);
        mvc.perform(request).andExpect(jsonPath("$.code").value(expectedCode));
    }

    private JsonNode login(String phone, String password) throws Exception {
        return postAuth("login", Map.of("phone", phone, "password", password));
    }

    private JsonNode login() throws Exception {
        var result = postAuth("login", Map.of("phone", "13800000001", "password", "123456"));
        assertEquals(200, result.path("code").asInt());
        return result.path("data");
    }

    private JsonNode postAuth(String path, Map<String, ?> body) throws Exception {
        return json.readTree(mvc.perform(post("/api/auth/" + path).contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(body))).andExpect(status().isOk())
                .andReturn().getResponse().getContentAsByteArray());
    }

    private void assertAccess(JsonNode data, int code) throws Exception {
        mvc.perform(get("/api/user/me").header("Authorization", "Bearer " + token(data, "accessToken")))
                .andExpect(jsonPath("$.code").value(code));
    }

    private static String token(JsonNode data, String field) {
        return data.path(field).asText();
    }
}
