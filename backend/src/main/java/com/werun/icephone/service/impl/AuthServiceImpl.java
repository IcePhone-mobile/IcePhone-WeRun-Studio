package com.werun.icephone.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.common.security.JwtUtils;
import com.werun.icephone.dto.auth.AuthResponse;
import com.werun.icephone.dto.auth.LoginRequest;
import com.werun.icephone.dto.auth.RefreshTokenRequest;
import com.werun.icephone.dto.auth.RegisterRequest;
import com.werun.icephone.dto.auth.TokenRefreshResponse;
import com.werun.icephone.dto.user.UserDTO;
import com.werun.icephone.entity.UserEntity;
import com.werun.icephone.mapper.UserMapper;
import com.werun.icephone.service.AuthService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.util.Arrays;
import java.util.List;
import java.util.UUID;

@Slf4j
@Service
@RequiredArgsConstructor
public class AuthServiceImpl implements AuthService {

    private final UserMapper userMapper;
    private final PasswordEncoder passwordEncoder;
    private final JwtUtils jwtUtils;

    private static final List<String> WERUN_DEPTS = Arrays.asList("前端", "后端");
    private static final List<String> ICEPHONE_DEPTS = Arrays.asList("移动端", "小程序端");

    @Override
    public AuthResponse login(LoginRequest request) {
        String phone = request.getPhone().trim();
        UserEntity user = userMapper.selectOne(new LambdaQueryWrapper<UserEntity>()
                .eq(UserEntity::getPhone, phone));

        if (user == null) {
            throw new BusinessException("该手机号尚未注册，请先注册");
        }

        if (!passwordEncoder.matches(request.getPassword(), user.getPassword())) {
            throw new BusinessException("密码错误，请重新输入");
        }

        String accessToken = jwtUtils.generateAccessToken(user.getId(), user.getPhone(), user.getRole());
        String refreshToken = jwtUtils.generateRefreshToken(user.getId(), user.getPhone(), user.getRole());
        return AuthResponse.builder()
                .token(accessToken)
                .accessToken(accessToken)
                .refreshToken(refreshToken)
                .expiresIn(jwtUtils.getAccessTokenExpireSeconds())
                .user(UserDTO.fromEntity(user))
                .build();
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public AuthResponse register(RegisterRequest request) {
        String phone = request.getPhone().trim();

        // 1. 查重手机号
        Long count = userMapper.selectCount(new LambdaQueryWrapper<UserEntity>()
                .eq(UserEntity::getPhone, phone));
        if (count > 0) {
            throw new BusinessException("该手机号已被注册，请直接登录");
        }

        // 2. 角色与部门规范校验
        String role = request.getRole().trim().toUpperCase();
        String org = request.getOrganization() != null ? request.getOrganization().trim() : null;
        String subDept = request.getSubDepartment().trim();

        if ("STUDENT".equals(role)) {
            if (!StringUtils.hasText(org)) {
                throw new BusinessException("学生成员必须选择所属部门 (WeRun / IcePhone)");
            }
            if ("WeRun".equalsIgnoreCase(org)) {
                org = "WeRun";
                if (!WERUN_DEPTS.contains(subDept)) {
                    throw new BusinessException("WeRun 部门方向只能选择: 前端 或 后端");
                }
            } else if ("IcePhone".equalsIgnoreCase(org)) {
                org = "IcePhone";
                if (!ICEPHONE_DEPTS.contains(subDept)) {
                    throw new BusinessException("IcePhone 部门方向只能选择: 移动端 或 小程序端");
                }
            } else {
                throw new BusinessException("无效的部门体系，仅支持 WeRun 或 IcePhone");
            }
        } else if ("TEACHER".equals(role)) {
            org = null;
            subDept = "教师";
        } else {
            throw new BusinessException("身份角色仅支持 STUDENT 或 TEACHER");
        }

        // 3. 构造并入库
        UserEntity user = UserEntity.builder()
                .id(UUID.randomUUID().toString().replace("-", ""))
                .phone(phone)
                .password(passwordEncoder.encode(request.getPassword()))
                .name(request.getName().trim())
                .gender(request.getGender())
                .role(role)
                .organization(org)
                .subDepartment(subDept)
                .studentOrTeacherId(StringUtils.hasText(request.getStudentOrTeacherId()) ? request.getStudentOrTeacherId().trim() : null)
                .email(StringUtils.hasText(request.getEmail()) ? request.getEmail().trim() : null)
                .bio(StringUtils.hasText(request.getBio()) ? request.getBio().trim() : null)
                .createTime(java.time.LocalDateTime.now())
                .updateTime(java.time.LocalDateTime.now())
                .build();

        userMapper.insert(user);
        log.info("新成员注册成功: name={}, phone={}, role={}, org={}, subDept={}",
                user.getName(), user.getPhone(), user.getRole(), user.getOrganization(), user.getSubDepartment());

        String accessToken = jwtUtils.generateAccessToken(user.getId(), user.getPhone(), user.getRole());
        String refreshToken = jwtUtils.generateRefreshToken(user.getId(), user.getPhone(), user.getRole());
        return AuthResponse.builder()
                .token(accessToken)
                .accessToken(accessToken)
                .refreshToken(refreshToken)
                .expiresIn(jwtUtils.getAccessTokenExpireSeconds())
                .user(UserDTO.fromEntity(user))
                .build();
    }

    @Override
    public TokenRefreshResponse refreshToken(RefreshTokenRequest request) {
        String tokenStr = request.getRefreshToken();
        if (!StringUtils.hasText(tokenStr)) {
            throw new BusinessException(401, "Refresh Token 不能为空");
        }

        com.auth0.jwt.interfaces.DecodedJWT jwt = jwtUtils.verifyAndDecode(tokenStr.trim());
        if (jwt == null) {
            throw new BusinessException(401, "Refresh Token 已过期或签名无效，请重新登录");
        }

        if (!jwtUtils.isRefreshToken(jwt)) {
            throw new BusinessException(401, "令牌类型错误，禁止使用非 Refresh Token 进行刷新操作");
        }

        String userId = jwt.getSubject();
        UserEntity user = userMapper.selectById(userId);
        if (user == null) {
            throw new BusinessException(401, "用户不存在或已被注销，请重新登录");
        }

        // 签发全新的短效访问令牌 (Access Token)
        String newAccessToken = jwtUtils.generateAccessToken(user.getId(), user.getPhone(), user.getRole());

        // 滑动续期机制 (Sliding Window Expiration):
        // 若 Refresh Token 剩余时间已不足总有效期的一半，换发新 Refresh Token，保持活跃会话
        String resultRefreshToken = tokenStr.trim();
        java.util.Date expiresAt = jwt.getExpiresAt();
        if (expiresAt != null) {
            long remainingMillis = expiresAt.getTime() - System.currentTimeMillis();
            long halfDurationMillis = (jwtUtils.getRefreshTokenExpireSeconds() * 1000) / 2;
            if (remainingMillis < halfDurationMillis) {
                resultRefreshToken = jwtUtils.generateRefreshToken(user.getId(), user.getPhone(), user.getRole());
                log.info("用户 [{}] Refresh Token 剩余时间不足一半，触发滑动续期签发新长效令牌", user.getId());
            }
        }

        return TokenRefreshResponse.builder()
                .accessToken(newAccessToken)
                .refreshToken(resultRefreshToken)
                .expiresIn(jwtUtils.getAccessTokenExpireSeconds())
                .build();
    }
}
