package com.werun.icephone.controller;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.auth.RegisterRequest;
import com.werun.icephone.service.AuthService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.AutoConfigureMockMvc;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.ResultActions;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.util.Base64;
import java.util.HexFormat;
import java.util.HashMap;
import java.util.Map;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@SpringBootTest(properties = "spring.datasource.url=jdbc:h2:mem:icephone_invite_test;MODE=MySQL;DATABASE_TO_LOWER=TRUE;DB_CLOSE_DELAY=-1")
@AutoConfigureMockMvc
@ActiveProfiles("test")
class RegistrationInviteControllerTest {

    @Autowired private MockMvc mvc;
    @Autowired private ObjectMapper json;
    @Autowired private JdbcTemplate jdbc;
    @Autowired private AuthService auth;

    @Test
    void ordinaryStudentRegistersWithoutLegacyDirectionOrInvite() throws Exception {
        JsonNode created = successful(register(student("13609940001", "icephone", false)));
        assertEquals("IcePhone", created.at("/user/organization").asText());
        assertFalse(created.at("/user/departmentLead").asBoolean());
        assertTrue(created.at("/user/subDepartment").isNull());

        String bearer = "Bearer " + created.get("accessToken").asText();
        mvc.perform(put("/api/user/profile").header("Authorization", bearer)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"organization\":\"WeRun\",\"departmentLead\":true,\"role\":\"TEACHER\"}"))
                .andExpect(jsonPath("$.code").value(200))
                .andExpect(jsonPath("$.data.organization").value("WeRun"))
                .andExpect(jsonPath("$.data.departmentLead").value(false))
                .andExpect(jsonPath("$.data.role").value("STUDENT"));
    }

    @Test
    void invitationIsRequiredAndBoundToRoleDepartmentAndExpiry() throws Exception {
        Map<String, Object> lead = student("13609940002", "IcePhone", true);
        Map<String, Object> staff = staff("13609940003");
        register(lead).andExpect(jsonPath("$.code").value(403));
        register(staff).andExpect(jsonPath("$.code").value(403));

        String code = invite("DEPARTMENT_LEAD", "WeRun", 60_000);
        lead.put("inviteCode", code);
        staff.put("inviteCode", code);
        register(lead).andExpect(jsonPath("$.code").value(403));
        register(staff).andExpect(jsonPath("$.code").value(403));

        lead.put("organization", "WeRun");
        JsonNode created = successful(register(lead));
        assertTrue(created.at("/user/departmentLead").asBoolean());
        assertEquals("STUDENT", created.at("/user/role").asText());
        assertFalse(created.has("inviteCode"));
        assertFalse(created.get("user").has("inviteCode"));
        assertEquals(created.at("/user/id").asText(), jdbc.queryForObject(
                "SELECT redeemed_by FROM registration_invite WHERE token_hash = ?", String.class, digest(code)));

        lead.put("phone", "13609940004");
        register(lead).andExpect(jsonPath("$.code").value(403));
        staff.put("inviteCode", invite("TEACHER", null, -1));
        register(staff).andExpect(jsonPath("$.code").value(403));
        staff.put("inviteCode", invite("TEACHER", null, 60_000));
        lead.put("inviteCode", staff.get("inviteCode"));
        register(lead).andExpect(jsonPath("$.code").value(403));
        JsonNode staffUser = successful(register(staff));
        assertEquals("TEACHER", staffUser.at("/user/role").asText());
        assertFalse(staffUser.at("/user/departmentLead").asBoolean());
        assertTrue(staffUser.at("/user/organization").isNull());
        mvc.perform(get("/api/stats/monthly").header("Authorization", "Bearer " + staffUser.get("accessToken").asText()))
                .andExpect(jsonPath("$.code").value(200));
    }

    @Test
    void leaderIdentityIsConsistentButDoesNotElevateOtherPermissions() throws Exception {
        Map<String, Object> student = student("13609940005", "WeRun", true);
        student.put("inviteCode", invite("DEPARTMENT_LEAD", "WeRun", 60_000));
        JsonNode user = successful(register(student)).get("user");
        String id = user.get("id").asText();
        JsonNode login = successful(mvc.perform(post("/api/auth/login").contentType(MediaType.APPLICATION_JSON)
                .content(json.writeValueAsBytes(Map.of("phone", student.get("phone"), "password", student.get("password"))))));
        assertTrue(login.at("/user/departmentLead").asBoolean());
        String bearer = "Bearer " + login.get("accessToken").asText();
        for (String path : new String[]{"/api/user/me", "/api/user/" + id}) {
            mvc.perform(get(path).header("Authorization", bearer))
                    .andExpect(jsonPath("$.data.organization").value("WeRun"))
                    .andExpect(jsonPath("$.data.departmentLead").value(true));
        }
        String peerBearer = "Bearer " + successful(mvc.perform(post("/api/auth/login")
                .contentType(MediaType.APPLICATION_JSON).content("{\"phone\":\"13800000001\",\"password\":\"123456\"}")))
                .get("accessToken").asText();
        JsonNode contacts = successful(mvc.perform(get("/api/user/contacts").header("Authorization", peerBearer)));
        mvc.perform(get("/api/user/" + id).header("Authorization", peerBearer))
                .andExpect(jsonPath("$.data.role").value("STUDENT"))
                .andExpect(jsonPath("$.data.departmentLead").value(true));
        boolean inContacts = false;
        for (JsonNode contact : contacts) {
            if (id.equals(contact.get("id").asText())) {
                inContacts = true;
                assertTrue(contact.get("departmentLead").asBoolean());
                assertEquals("WeRun", contact.get("organization").asText());
            }
        }
        assertTrue(inContacts);
        mvc.perform(put("/api/user/profile").header("Authorization", bearer)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"organization\":\"IcePhone\"}"))
                .andExpect(jsonPath("$.code").value(403));
        for (String path : new String[]{"/monthly", "/overview", "/students/u_student_1/posts", "/export"}) {
            mvc.perform(get("/api/stats" + path).header("Authorization", bearer))
                    .andExpect(jsonPath("$.code").value(403));
        }
        mvc.perform(post("/api/feed/posts/post_1/pin").header("Authorization", bearer))
                .andExpect(jsonPath("$.code").value(403));
        mvc.perform(delete("/api/feed/posts/post_1").header("Authorization", bearer))
                .andExpect(jsonPath("$.code").value(403));
    }

    @Test
    void registeringConcurrentlyWithSameInviteAllowsExactlyOneAccount() throws Exception {
        String code = invite("DEPARTMENT_LEAD", "IcePhone", 60_000);
        var gate = new CountDownLatch(1);
        var executor = Executors.newFixedThreadPool(2);
        try {
            var a = executor.submit(() -> registerInRace(gate, "13609940006", code));
            var b = executor.submit(() -> registerInRace(gate, "13609940007", code));
            gate.countDown();
            int first = a.get(10, TimeUnit.SECONDS), second = b.get(10, TimeUnit.SECONDS);
            assertTrue((first == 200 && second == 403) || (first == 403 && second == 200));
            assertEquals(1, jdbc.queryForObject("SELECT COUNT(*) FROM sys_user WHERE phone IN (?, ?)", Integer.class,
                    "13609940006", "13609940007"));
        } finally {
            executor.shutdownNow();
        }
    }

    @Test
    void databaseFailureRollsBackInviteRedemption() throws Exception {
        String code = invite("DEPARTMENT_LEAD", "IcePhone", 60_000);
        RegisterRequest request = leadRequest("13609940008", code);
        request.setName("超".repeat(51));
        assertThrows(DataIntegrityViolationException.class, () -> auth.register(request));
        assertNull(jdbc.queryForObject("SELECT redeemed_at FROM registration_invite WHERE token_hash = ?", Long.class, digest(code)));
        request.setName("回滚验证");
        assertTrue(auth.register(request).getUser().isDepartmentLead());
    }

    private int registerInRace(CountDownLatch gate, String phone, String code) throws InterruptedException {
        if (!gate.await(5, TimeUnit.SECONDS)) throw new IllegalStateException("registration test gate did not open");
        try {
            auth.register(leadRequest(phone, code));
            return 200;
        } catch (BusinessException e) {
            return e.getCode();
        }
    }

    private RegisterRequest leadRequest(String phone, String code) {
        return RegisterRequest.builder().phone(phone).password("Test12345678").name("注册验证")
                .gender(1).role("STUDENT").organization("IcePhone").departmentLead(true).inviteCode(code).build();
    }

    private ResultActions register(Map<String, Object> fields) throws Exception {
        return mvc.perform(post("/api/auth/register").contentType(MediaType.APPLICATION_JSON).content(json.writeValueAsBytes(fields)))
                .andExpect(status().isOk());
    }

    private JsonNode successful(ResultActions result) throws Exception {
        String body = result.andExpect(jsonPath("$.code").value(200)).andReturn().getResponse().getContentAsString(StandardCharsets.UTF_8);
        return json.readTree(body).get("data");
    }

    private Map<String, Object> student(String phone, String department, boolean lead) {
        Map<String, Object> fields = staff(phone);
        fields.put("role", "STUDENT");
        fields.put("organization", department);
        fields.put("departmentLead", lead);
        return fields;
    }

    private Map<String, Object> staff(String phone) {
        return new HashMap<>(Map.of("phone", phone, "password", "Test12345678", "name", "注册验证", "gender", 1, "role", "TEACHER"));
    }

    private String invite(String grant, String department, long ttlMillis) throws Exception {
        byte[] random = new byte[32];
        new SecureRandom().nextBytes(random);
        String code = Base64.getUrlEncoder().withoutPadding().encodeToString(random);
        jdbc.update("INSERT INTO registration_invite (token_hash, grant_type, organization, expires_at) VALUES (?, ?, ?, ?)",
                digest(code), grant, department, System.currentTimeMillis() + ttlMillis);
        return code;
    }

    private String digest(String code) throws Exception {
        return HexFormat.of().formatHex(MessageDigest.getInstance("SHA-256").digest(code.getBytes(StandardCharsets.US_ASCII)));
    }
}
