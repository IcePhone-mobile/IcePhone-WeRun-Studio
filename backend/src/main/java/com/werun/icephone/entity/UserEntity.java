package com.werun.icephone.entity;

import com.baomidou.mybatisplus.annotation.FieldStrategy;
import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableField;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;
import java.time.LocalDateTime;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@TableName("sys_user")
public class UserEntity implements Serializable {

    private static final long serialVersionUID = 1L;

    @TableId(type = IdType.ASSIGN_UUID)
    private String id;

    private String phone;

    private String password;

    private String name;

    /**
     * 性别: 1=男, 2=女
     */
    private Integer gender;

    /**
     * 角色: STUDENT / TEACHER
     */
    private String role;

    /**
     * 一级组织: WeRun / IcePhone (教师为 null)
     */
    private String organization;

    @TableField("is_department_lead")
    private Boolean departmentLead;

    /** 历史技术方向，仅用于兼容旧客户端。 */
    @TableField(updateStrategy = FieldStrategy.ALWAYS)
    private String subDepartment;

    /**
     * 学号或工号
     */
    private String studentOrTeacherId;

    private String email;

    private String bio;

    @TableField(fill = com.baomidou.mybatisplus.annotation.FieldFill.INSERT)
    private LocalDateTime createTime;

    @TableField(fill = com.baomidou.mybatisplus.annotation.FieldFill.INSERT_UPDATE)
    private LocalDateTime updateTime;
}
