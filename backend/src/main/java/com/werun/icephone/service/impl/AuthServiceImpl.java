package com.werun.icephone.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.common.member.MemberDepartment;
import com.werun.icephone.dto.auth.AuthResponse;
import com.werun.icephone.dto.auth.LoginRequest;
import com.werun.icephone.dto.auth.RefreshTokenRequest;
import com.werun.icephone.dto.auth.RegisterRequest;
import com.werun.icephone.dto.auth.TokenRefreshResponse;
import com.werun.icephone.dto.user.UserDTO;
import com.werun.icephone.entity.UserEntity;
import com.werun.icephone.mapper.UserMapper;
import com.werun.icephone.service.AuthService;
import com.werun.icephone.service.AuthSessionService;
import com.werun.icephone.service.RegistrationInviteService;
import com.werun.icephone.service.RegistrationInviteService.Grant;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.nio.charset.StandardCharsets;
import java.util.Locale;
import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class AuthServiceImpl implements AuthService {

    private final UserMapper userMapper;
    private final PasswordEncoder passwordEncoder;
    private final AuthSessionService sessions;
    private final RegistrationInviteService registrationInvites;

    /**
     * Valid BCrypt hash used only to equalize timing for unknown phone numbers.
     */
    private static final String DUMMY_PASSWORD_HASH =
            "$2a$10$N9qo8uLOickgx2ZMRZoMyeIjZAgcfl7p92ldGxad68LJZdL17lhWy";

    @Override
    @Transactional
    public AuthResponse login(LoginRequest request) {
        String phone = request.getPhone().trim();
        UserEntity user = userMapper.selectOne(new LambdaQueryWrapper<UserEntity>()
                .eq(UserEntity::getPhone, phone));

        if (user == null) {
            // Keep the same work and response as a wrong password to avoid phone enumeration.
            passwordEncoder.matches(request.getPassword(), DUMMY_PASSWORD_HASH);
            throw new BusinessException("手机号或密码错误，请重新输入");
        }

        if (!passwordEncoder.matches(request.getPassword(), user.getPassword())) {
            throw new BusinessException("手机号或密码错误，请重新输入");
        }

        // Recheck under the same row lock used by password changes before opening a session.
        UserEntity latest = userMapper.lockById(user.getId());
        if (latest == null || !phone.equals(latest.getPhone()) || !user.getPassword().equals(latest.getPassword())) {
            throw new BusinessException("账号登录信息已更新，请重试");
        }
        return openSession(latest);
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public AuthResponse register(RegisterRequest request) {
        String phone = request.getPhone().trim();
        if (request.getPassword().getBytes(StandardCharsets.UTF_8).length > 72) {
            throw new BusinessException("密码长度不能超过 72 个 UTF-8 字节");
        }

        // 1. 查重手机号
        Long count = userMapper.selectCount(new LambdaQueryWrapper<UserEntity>()
                .eq(UserEntity::getPhone, phone));
        if (count > 0) {
            throw new BusinessException("该手机号已被注册，请直接登录");
        }

        String role = request.getRole().trim().toUpperCase(Locale.ROOT);
        boolean departmentLead = Boolean.TRUE.equals(request.getDepartmentLead());
        String organization = null;
        String legacyDirection = null;
        Grant grant = null;

        switch (role) {
            case "STUDENT" -> {
                organization = MemberDepartment.requireStudentDepartment(request.getOrganization());
                legacyDirection = MemberDepartment.legacyDirection(organization, request.getSubDepartment());
                if (departmentLead) {
                    grant = Grant.DEPARTMENT_LEAD;
                }
            }
            case "TEACHER" -> {
                if (departmentLead) {
                    throw new BusinessException(400, "管理员/教师不适用学生部门负责人选项");
                }
                grant = Grant.TEACHER;
                if ("教师".equals(request.getSubDepartment())) {
                    legacyDirection = "教师";
                }
            }
            default -> throw new BusinessException(400, "身份角色仅支持 STUDENT 或 TEACHER");
        }

        String userId = UUID.randomUUID().toString().replace("-", "");
        if (grant != null) {
            registrationInvites.redeem(request.getInviteCode(), grant, organization, userId);
        } else if (StringUtils.hasText(request.getInviteCode())) {
            throw new BusinessException(400, "普通学生注册不使用邀请");
        }

        UserEntity user = UserEntity.builder()
                .id(userId)
                .phone(phone)
                .password(passwordEncoder.encode(request.getPassword()))
                .name(request.getName().trim())
                .gender(request.getGender())
                .role(role)
                .organization(organization)
                .departmentLead(departmentLead)
                .subDepartment(legacyDirection)
                .studentOrTeacherId(StringUtils.hasText(request.getStudentOrTeacherId()) ? request.getStudentOrTeacherId().trim() : null)
                .email(StringUtils.hasText(request.getEmail()) ? request.getEmail().trim() : null)
                .bio(StringUtils.hasText(request.getBio()) ? request.getBio().trim() : null)
                .createTime(java.time.LocalDateTime.now())
                .updateTime(java.time.LocalDateTime.now())
                .build();

        try {
            userMapper.insert(user);
        } catch (DuplicateKeyException e) {
            throw new BusinessException("该手机号已被注册，请直接登录");
        }
        log.info("新成员注册成功: userId={}, role={}, departmentLead={}", userId, role, departmentLead);

        return openSession(user);
    }

    private AuthResponse openSession(UserEntity user) {
        TokenRefreshResponse tokens = sessions.open(user);
        return AuthResponse.builder()
                .token(tokens.getAccessToken())
                .accessToken(tokens.getAccessToken())
                .refreshToken(tokens.getRefreshToken())
                .expiresIn(tokens.getExpiresIn())
                .user(UserDTO.fromEntity(user))
                .build();
    }

    @Override
    public TokenRefreshResponse refreshToken(RefreshTokenRequest request) {
        TokenRefreshResponse tokens = sessions.rotate(request.getRefreshToken().trim());
        if (tokens == null) {
            throw new BusinessException(401, "登录会话已失效，请重新登录");
        }
        return tokens;
    }

    @Override
    public void logout(RefreshTokenRequest request) {
        sessions.logout(request.getRefreshToken().trim());
    }
}
