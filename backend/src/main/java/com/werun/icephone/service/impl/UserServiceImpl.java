package com.werun.icephone.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.user.UpdateProfileRequest;
import com.werun.icephone.dto.user.UserDTO;
import com.werun.icephone.entity.UserEntity;
import com.werun.icephone.mapper.UserMapper;
import com.werun.icephone.service.UserService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.util.Arrays;
import java.util.List;
import java.util.stream.Collectors;

@Slf4j
@Service
@RequiredArgsConstructor
public class UserServiceImpl implements UserService {

    private final UserMapper userMapper;

    private static final List<String> WERUN_DEPTS = Arrays.asList("前端", "后端");
    private static final List<String> ICEPHONE_DEPTS = Arrays.asList("移动端", "小程序端");

    @Override
    public UserDTO getUserById(String userId) {
        UserEntity user = userMapper.selectById(userId);
        if (user == null) {
            throw new BusinessException(404, "用户不存在");
        }
        return UserDTO.fromEntity(user);
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public UserDTO updateProfile(String userId, UpdateProfileRequest request) {
        UserEntity user = userMapper.selectById(userId);
        if (user == null) {
            throw new BusinessException(404, "用户不存在");
        }

        // 1. 如果修改姓名
        if (StringUtils.hasText(request.getName())) {
            user.setName(request.getName().trim());
        }

        // 2. 如果修改手机号 (需查重)
        if (StringUtils.hasText(request.getPhone())) {
            String newPhone = request.getPhone().trim();
            if (!newPhone.equals(user.getPhone())) {
                Long count = userMapper.selectCount(new LambdaQueryWrapper<UserEntity>()
                        .eq(UserEntity::getPhone, newPhone)
                        .ne(UserEntity::getId, userId));
                if (count > 0) {
                    throw new BusinessException("该手机号已被其他成员占用");
                }
                user.setPhone(newPhone);
            }
        }

        // 3. 简介与邮箱（支持设置或清空）
        user.setBio(request.getBio() != null ? request.getBio().trim() : null);
        user.setEmail(request.getEmail() != null ? request.getEmail().trim() : null);

        // 4. 如果修改部门 (学生才允许)
        if ("STUDENT".equalsIgnoreCase(user.getRole())) {
            if (StringUtils.hasText(request.getOrganization()) && StringUtils.hasText(request.getSubDepartment())) {
                String org = request.getOrganization().trim();
                String subDept = request.getSubDepartment().trim();

                if ("WeRun".equalsIgnoreCase(org)) {
                    if (!WERUN_DEPTS.contains(subDept)) {
                        throw new BusinessException("WeRun 部门方向只能选择: 前端 或 后端");
                    }
                    user.setOrganization("WeRun");
                    user.setSubDepartment(subDept);
                } else if ("IcePhone".equalsIgnoreCase(org)) {
                    if (!ICEPHONE_DEPTS.contains(subDept)) {
                        throw new BusinessException("IcePhone 部门方向只能选择: 移动端 或 小程序端");
                    }
                    user.setOrganization("IcePhone");
                    user.setSubDepartment(subDept);
                }
            }
        }

        userMapper.updateById(user);
        log.info("用户资料更新成功: userId={}, name={}", user.getId(), user.getName());
        return UserDTO.fromEntity(user);
    }

    @Override
    public List<UserDTO> getAllContacts() {
        List<UserEntity> list = userMapper.selectList(new LambdaQueryWrapper<UserEntity>()
                .orderByDesc(UserEntity::getRole) // TEACHER 排在前面
                .orderByAsc(UserEntity::getOrganization)
                .orderByAsc(UserEntity::getSubDepartment)
                .orderByAsc(UserEntity::getName));

        return list.stream().map(UserDTO::fromEntity).collect(Collectors.toList());
    }
}
