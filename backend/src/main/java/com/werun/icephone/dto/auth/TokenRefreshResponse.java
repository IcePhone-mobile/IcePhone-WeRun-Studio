package com.werun.icephone.dto.auth;

import io.swagger.v3.oas.annotations.media.Schema;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Schema(description = "Token 刷新结果")
public class TokenRefreshResponse implements Serializable {

    private static final long serialVersionUID = 1L;

    @Schema(description = "新签发的短效访问令牌 (Access Token)")
    private String accessToken;

    @Schema(description = "轮换后的刷新令牌（沿用该会话的绝对到期时间）")
    private String refreshToken;

    @Schema(description = "Access Token 有效期（秒）")
    private Long expiresIn;
}
