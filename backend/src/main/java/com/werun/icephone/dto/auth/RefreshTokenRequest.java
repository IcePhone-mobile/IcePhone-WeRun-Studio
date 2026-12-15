package com.werun.icephone.dto.auth;

import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@Schema(description = "Token 刷新请求")
public class RefreshTokenRequest implements Serializable {

    private static final long serialVersionUID = 1L;

    @Schema(description = "长效刷新令牌 (Refresh Token)", requiredMode = Schema.RequiredMode.REQUIRED)
    @NotBlank(message = "refreshToken 不能为空")
    @Size(max = 4096, message = "refreshToken 格式无效")
    private String refreshToken;
}
