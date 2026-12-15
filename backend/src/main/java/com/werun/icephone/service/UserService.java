package com.werun.icephone.service;

import com.werun.icephone.dto.user.ChangePasswordRequest;
import com.werun.icephone.dto.user.UpdateProfileRequest;
import com.werun.icephone.dto.user.UserDTO;

import java.util.List;

public interface UserService {

    /**
     * 根据用户 ID 获取当前用户信息
     */
    UserDTO getUserById(String userId);

    /**
     * 更新当前用户资料
     */
    UserDTO updateProfile(String userId, UpdateProfileRequest request);

    /**
     * 获取组织全体通讯录成员列表 (按角色与部门分组排序)
     */
    List<UserDTO> getAllContacts();

    void changePassword(String userId, String sessionId, ChangePasswordRequest request);
}
