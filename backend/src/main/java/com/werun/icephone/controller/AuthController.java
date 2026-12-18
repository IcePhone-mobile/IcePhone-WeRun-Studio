package com.werun.icephone.controller;

import com.werun.icephone.common.api.Result;
import com.werun.icephone.dto.auth.AuthResponse;
import com.werun.icephone.dto.auth.LoginRequest;
import com.werun.icephone.dto.auth.RefreshTokenRequest;
import com.werun.icephone.dto.auth.RegisterRequest;
import com.werun.icephone.dto.auth.TokenRefreshResponse;
import com.werun.icephone.service.AuthService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@Tag(name = "身份认证模块", description = "登录、注册与 Token 鉴权")
@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class AuthController {

    private final AuthService authService;

    @ExceptionHandler(HttpMessageNotReadableException.class)
    public Result<Void> handleUnreadableRequest() {
        return Result.error(400, "认证请求格式不正确");
    }

    @Operation(summary = "手机号与密码登录")
    @PostMapping("/login")
    public Result<AuthResponse> login(@Valid @RequestBody LoginRequest request) {
        AuthResponse response = authService.login(request);
        return Result.success(response, "登录成功");
    }

    @Operation(summary = "新成员注册", description = "学生选择 IcePhone 或 WeRun；部门负责人和管理员/教师注册须提交有效的一次性邀请。")
    @PostMapping("/register")
    public Result<AuthResponse> register(@Valid @RequestBody RegisterRequest request) {
        AuthResponse response = authService.register(request);
        return Result.success(response, "注册成功");
    }

    @Operation(summary = "双 Token 静默刷新：使用 Refresh Token 换取新 Access Token")
    @PostMapping("/refresh")
    public Result<TokenRefreshResponse> refreshToken(@Valid @RequestBody RefreshTokenRequest request) {
        TokenRefreshResponse response = authService.refreshToken(request);
        return Result.success(response, "刷新成功");
    }
    @Operation(summary = "撤销当前会话（使用 Refresh Token，无需有效的 Access Token）")
    @PostMapping("/logout")
    public Result<Void> logout(@Valid @RequestBody RefreshTokenRequest request) {
        authService.logout(request);
        return Result.success(null, "退出登录成功");
    }
}
