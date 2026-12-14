package com.werun.icephone.dto.auth;

import jakarta.validation.constraints.*;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class RegisterRequest implements Serializable {

    private static final long serialVersionUID = 1L;

    @NotBlank(message = "手机号不能为空")
    @Pattern(regexp = "^1[3-9]\\d{9}$", message = "请输入有效的11位中国大陆手机号")
    private String phone;

    @NotBlank(message = "密码不能为空")
    @Size(min = 6, max = 32, message = "密码长度需在6至32位之间")
    private String password;

    @NotBlank(message = "真实姓名不能为空")
    @Size(min = 2, max = 20, message = "姓名长度需在2至20字之间")
    private String name;

    @NotNull(message = "请选择性别")
    @Min(value = 1, message = "性别选项不合法")
    @Max(value = 2, message = "性别选项不合法")
    private Integer gender;

    @NotBlank(message = "身份角色不能为空 (STUDENT / TEACHER)")
    private String role;

    /**
     * 一级组织部门 (学生必填: WeRun 或 IcePhone; 教师为 null)
     */
    private String organization;

    /**
     * 二级技术方向 (学生必填对应二级部门; 教师固定为 '教师')
     */
    @NotBlank(message = "所属部门分类不能为空")
    private String subDepartment;

    /**
     * 学号或工号 (选填)
     */
    private String studentOrTeacherId;

    /**
     * 电子邮箱 (选填)
     */
    @Email(message = "邮箱格式不正确")
    private String email;

    /**
     * 个人简介 (选填)
     */
    @Size(max = 200, message = "个人简介不得超过200字")
    private String bio;
}
