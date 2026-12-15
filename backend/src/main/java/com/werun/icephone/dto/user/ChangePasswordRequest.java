package com.werun.icephone.dto.user;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.Getter;
import lombok.Setter;

@Getter
@Setter
public class ChangePasswordRequest {
    @NotBlank(message = "请输入当前密码")
    @Size(max = 128, message = "当前密码长度无效")
    private String currentPassword;

    @NotBlank(message = "请输入新密码")
    @Size(max = 72, message = "新密码不能超过 72 个 UTF-8 字节")
    private String newPassword;
}
