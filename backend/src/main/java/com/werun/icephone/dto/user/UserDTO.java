package com.werun.icephone.dto.user;

import com.werun.icephone.entity.UserEntity;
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
public class UserDTO implements Serializable {

    private static final long serialVersionUID = 1L;

    private String id;
    private String phone;
    private String name;
    private Integer gender;
    private String role;
    private String organization;
    private boolean departmentLead;
    private String subDepartment;
    private String studentOrTeacherId;
    private String email;
    private String bio;
    private LocalDateTime createTime;

    /**
     * 头像字符：取真实姓名的最后一个字符（与移动端规范严格一致）
     */
    public String getAvatarChar() {
        if (name == null || name.trim().isEmpty()) {
            return "某";
        }
        return name.trim().substring(name.trim().length() - 1);
    }

    public static UserDTO fromEntity(UserEntity entity) {
        if (entity == null) {
            return null;
        }
        return UserDTO.builder()
                .id(entity.getId())
                .phone(entity.getPhone())
                .name(entity.getName())
                .gender(entity.getGender())
                .role(entity.getRole())
                .organization(entity.getOrganization())
                .departmentLead(Boolean.TRUE.equals(entity.getDepartmentLead()))
                .subDepartment(entity.getSubDepartment())
                .studentOrTeacherId(entity.getStudentOrTeacherId())
                .email(entity.getEmail())
                .bio(entity.getBio())
                .createTime(entity.getCreateTime())
                .build();
    }
}
