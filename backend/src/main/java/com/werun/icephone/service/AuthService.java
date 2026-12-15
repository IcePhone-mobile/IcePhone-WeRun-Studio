package com.werun.icephone.service;

import com.werun.icephone.dto.auth.AuthResponse;
import com.werun.icephone.dto.auth.LoginRequest;
import com.werun.icephone.dto.auth.RegisterRequest;
import com.werun.icephone.dto.auth.RefreshTokenRequest;
import com.werun.icephone.dto.auth.TokenRefreshResponse;

public interface AuthService {

    /**
     * 手机号与密码登录
     */
    AuthResponse login(LoginRequest request);

    /**
     * 新成员注册 (严格执行两级组织与角色规范)
     */
    AuthResponse register(RegisterRequest request);

    /**
     * 双 Token 刷新：使用长效 Refresh Token 换取新短效 Access Token
     */
    TokenRefreshResponse refreshToken(RefreshTokenRequest request);

    void logout(RefreshTokenRequest request);
}

