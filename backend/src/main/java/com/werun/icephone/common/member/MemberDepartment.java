package com.werun.icephone.common.member;

import com.werun.icephone.common.exception.BusinessException;
import org.springframework.util.StringUtils;

public final class MemberDepartment {

    public static final String STAFF_LABEL = "管理员/教师";

    private MemberDepartment() {
    }

    public static String requireStudentDepartment(String input) {
        String department = StringUtils.hasText(input) ? input.trim() : "";
        if ("IcePhone".equalsIgnoreCase(department)) {
            return "IcePhone";
        }
        if ("WeRun".equalsIgnoreCase(department)) {
            return "WeRun";
        }
        throw new BusinessException(400, "学生所属部门仅支持 IcePhone 或 WeRun");
    }

    public static String legacyDirection(String department, String input) {
        if (!StringUtils.hasText(input)) {
            return null;
        }
        String direction = input.trim();
        boolean valid = switch (department) {
            case "WeRun" -> "前端".equals(direction) || "后端".equals(direction);
            case "IcePhone" -> "移动端".equals(direction) || "小程序端".equals(direction);
            default -> false;
        };
        if (!valid) {
            throw new BusinessException(400, "原技术方向与所选部门不匹配");
        }
        return direction;
    }

    public static String display(String role, String organization) {
        if ("TEACHER".equalsIgnoreCase(role)) {
            return STAFF_LABEL;
        }
        return StringUtils.hasText(organization) ? organization : "未知部门";
    }
}
