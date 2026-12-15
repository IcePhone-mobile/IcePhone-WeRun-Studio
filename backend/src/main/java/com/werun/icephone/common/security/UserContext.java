package com.werun.icephone.common.security;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

public class UserContext {

    private static final ThreadLocal<CurrentUser> CURRENT_USER = new ThreadLocal<>();

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class CurrentUser {
        private String userId;
        private String sessionId;
        private String phone;
        private String role;
    }

    public static void set(CurrentUser user) {
        CURRENT_USER.set(user);
    }

    public static CurrentUser get() {
        return CURRENT_USER.get();
    }

    public static String getUserId() {
        CurrentUser user = CURRENT_USER.get();
        return user != null ? user.getUserId() : null;
    }

    public static String getRole() {
        CurrentUser user = CURRENT_USER.get();
        return user != null ? user.getRole() : null;
    }

    public static boolean isTeacher() {
        return "TEACHER".equalsIgnoreCase(getRole());
    }

    public static void clear() {
        CURRENT_USER.remove();
    }
}
