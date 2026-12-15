package com.werun.icephone.service;

import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.auth.AuthResponse;
import com.werun.icephone.dto.auth.LoginRequest;
import com.werun.icephone.dto.auth.RegisterRequest;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class AuthServiceTest {

    @Autowired
    private AuthService authService;

    @Autowired
    private com.werun.icephone.common.security.JwtUtils jwtUtils;

    @Test
    @DisplayName("现有初始成员能够成功登录并签发有效 Token")
    void testLoginSuccess() {
        LoginRequest request = LoginRequest.builder()
                .phone("13800000001")
                .password("123456")
                .build();

        AuthResponse response = authService.login(request);
        assertNotNull(response);
        assertNotNull(response.getToken());
        assertNotNull(response.getAccessToken());
        assertNotNull(response.getRefreshToken());
        assertEquals(response.getToken(), response.getAccessToken());
        assertNotNull(response.getExpiresIn());
        assertNotNull(response.getUser());
        assertEquals("李云泽", response.getUser().getName());
        assertEquals("WeRun", response.getUser().getOrganization());
        assertEquals("前端", response.getUser().getSubDepartment());
        assertEquals("泽", response.getUser().getAvatarChar());
    }

    @Test
    @DisplayName("错误密码登录抛出业务异常")
    void testLoginWrongPassword() {
        LoginRequest request = LoginRequest.builder()
                .phone("13800000001")
                .password("wrongpassword")
                .build();

        BusinessException exception = assertThrows(BusinessException.class, () -> authService.login(request));
        assertTrue(exception.getMessage().contains("密码错误"));
    }

    @Test
    @DisplayName("注册学生成员严格遵循组织架构两级分类规则 (WeRun 前端)")
    void testRegisterStudentSuccess() {
        RegisterRequest request = RegisterRequest.builder()
                .phone("13711112222")
                .password("Abc123456")
                .name("张晓东")
                .gender(1)
                .role("STUDENT")
                .organization("WeRun")
                .subDepartment("前端")
                .studentOrTeacherId("20230999")
                .email("zhangxd@hit.edu.cn")
                .bio("热爱技术与极客开发")
                .build();

        AuthResponse response = authService.register(request);
        assertNotNull(response);
        assertNotNull(response.getToken());
        assertEquals("张晓东", response.getUser().getName());
        assertEquals("WeRun", response.getUser().getOrganization());
        assertEquals("前端", response.getUser().getSubDepartment());
        assertEquals("东", response.getUser().getAvatarChar());
    }

    @Test
    @DisplayName("学生若选择违规跨部门分类应被拦截拒绝 (WeRun 选移动端)")
    void testRegisterInvalidDepartment() {
        RegisterRequest request = RegisterRequest.builder()
                .phone("13733334444")
                .password("Abc123456")
                .name("李跨界")
                .gender(1)
                .role("STUDENT")
                .organization("WeRun")
                .subDepartment("移动端") // WeRun 只有前端/后端，移动端属于 IcePhone
                .build();

        BusinessException exception = assertThrows(BusinessException.class, () -> authService.register(request));
        assertTrue(exception.getMessage().contains("WeRun 部门方向只能选择: 前端 或 后端"));
    }

    @Test
    @DisplayName("重复手机号注册被拦截拒绝")
    void testRegisterDuplicatePhone() {
        RegisterRequest request = RegisterRequest.builder()
                .phone("13800000001") // 已经存在的手机号
                .password("Abc123456")
                .name("李二号")
                .gender(1)
                .role("STUDENT")
                .organization("WeRun")
                .subDepartment("后端")
                .build();

        BusinessException exception = assertThrows(BusinessException.class, () -> authService.register(request));
        assertTrue(exception.getMessage().contains("已被注册"));
    }

    @Test
    @DisplayName("教师注册自动归类为教师且 organization 为空")
    void testRegisterTeacherSuccess() {
        RegisterRequest request = RegisterRequest.builder()
                .phone("13988889999")
                .password("Abc123456")
                .name("陈教授")
                .gender(1)
                .role("TEACHER")
                .subDepartment("教师")
                .studentOrTeacherId("T88888")
                .build();

        AuthResponse response = authService.register(request);
        assertNotNull(response);
        assertEquals("TEACHER", response.getUser().getRole());
        assertNull(response.getUser().getOrganization());
        assertEquals("教师", response.getUser().getSubDepartment());
        assertEquals("授", response.getUser().getAvatarChar());
    }

    @Test
    @DisplayName("双 Token 刷新：使用合法 Refresh Token 成功换取新 Access Token")
    void testRefreshTokenSuccess() {
        LoginRequest loginRequest = LoginRequest.builder()
                .phone("13800000001")
                .password("123456")
                .build();
        AuthResponse loginResponse = authService.login(loginRequest);
        assertNotNull(loginResponse.getRefreshToken());

        com.werun.icephone.dto.auth.RefreshTokenRequest refreshRequest = com.werun.icephone.dto.auth.RefreshTokenRequest.builder()
                .refreshToken(loginResponse.getRefreshToken())
                .build();

        com.werun.icephone.dto.auth.TokenRefreshResponse refreshResponse = authService.refreshToken(refreshRequest);
        assertNotNull(refreshResponse);
        assertNotNull(refreshResponse.getAccessToken());
        assertNotNull(refreshResponse.getRefreshToken());
        assertNotNull(refreshResponse.getExpiresIn());
    }

    @Test
    @DisplayName("安全防混淆攻击：禁止使用 Access Token 调用 Refresh 接口换取新令牌")
    void testRefreshTokenWithAccessTokenRejected() {
        LoginRequest loginRequest = LoginRequest.builder()
                .phone("13800000001")
                .password("123456")
                .build();
        AuthResponse loginResponse = authService.login(loginRequest);

        // 拿 Access Token 冒充 Refresh Token 请求刷新
        com.werun.icephone.dto.auth.RefreshTokenRequest refreshRequest = com.werun.icephone.dto.auth.RefreshTokenRequest.builder()
                .refreshToken(loginResponse.getAccessToken())
                .build();

        BusinessException exception = assertThrows(BusinessException.class, () -> authService.refreshToken(refreshRequest));
        assertEquals(401, exception.getCode());
    }

    @Test
    @DisplayName("篡改或伪造的 Refresh Token 刷新被拦截拒绝")
    void testRefreshTokenInvalid() {
        com.werun.icephone.dto.auth.RefreshTokenRequest refreshRequest = com.werun.icephone.dto.auth.RefreshTokenRequest.builder()
                .refreshToken("invalid.jwt.token.string")
                .build();

        BusinessException exception = assertThrows(BusinessException.class, () -> authService.refreshToken(refreshRequest));
        assertEquals(401, exception.getCode());
    }

    @Test
    @DisplayName("失效用户防刷新：已注销或已删除的僵尸账号即便携带有效 Refresh Token 也被拒绝")
    void testRefreshTokenWithDeletedUserRejected() {
        // 签发一个对不存在用户（ID: non_existent_user_999）的合法 Refresh Token
        String validRefreshTokenForZombieUser = jwtUtils.generateRefreshToken("non_existent_user_999", java.util.UUID.randomUUID().toString(), java.time.Instant.now().plusSeconds(60).getEpochSecond());

        com.werun.icephone.dto.auth.RefreshTokenRequest refreshRequest = com.werun.icephone.dto.auth.RefreshTokenRequest.builder()
                .refreshToken(validRefreshTokenForZombieUser)
                .build();

        BusinessException exception = assertThrows(BusinessException.class, () -> authService.refreshToken(refreshRequest));
        assertEquals(401, exception.getCode());
    }
}
