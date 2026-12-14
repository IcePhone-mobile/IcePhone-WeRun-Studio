package com.werun.icephone.dto.auth;

import com.werun.icephone.dto.user.UserDTO;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class AuthResponse implements Serializable {

    private static final long serialVersionUID = 1L;

    /**
     * 兼容字段：等于 accessToken
     */
    private String token;

    /**
     * 短效访问令牌 (Access Token)
     */
    private String accessToken;

    /**
     * 长效刷新令牌 (Refresh Token)
     */
    private String refreshToken;

    /**
     * Access Token 有效期（秒）
     */
    private Long expiresIn;

    private UserDTO user;
}
