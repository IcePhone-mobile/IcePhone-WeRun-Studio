package com.werun.icephone.dto.user;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Pattern;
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
public class UpdateProfileRequest implements Serializable {

    private static final long serialVersionUID = 1L;

    @Size(min = 2, max = 20, message = "姓名长度需在2至20字之间")
    private String name;

    @Size(max = 200, message = "个人简介不能超过200字")
    private String bio;

    @Email(message = "邮箱格式不正确")
    private String email;

    @Pattern(regexp = "^(1[3-9]\\d{9})?$", message = "请输入有效的11位中国大陆手机号")
    private String phone;

    private String organization;

    /** 旧客户端兼容字段，新版不传。 */
    private String subDepartment;
}
