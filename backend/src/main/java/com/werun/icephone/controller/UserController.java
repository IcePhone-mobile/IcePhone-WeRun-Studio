package com.werun.icephone.controller;

import com.werun.icephone.common.api.Result;
import com.werun.icephone.common.security.UserContext;
import com.werun.icephone.dto.user.ChangePasswordRequest;
import com.werun.icephone.dto.user.UpdateProfileRequest;
import com.werun.icephone.dto.user.UserDTO;
import com.werun.icephone.service.UserService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@Tag(name = "用户与通讯录模块", description = "个人资料维护与组织通讯录查询")
@RestController
@RequestMapping("/api/user")
@RequiredArgsConstructor
public class UserController {

    private final UserService userService;

    @Operation(summary = "获取当前登录用户的资料")
    @GetMapping("/me")
    public Result<UserDTO> getMyProfile() {
        String userId = UserContext.getUserId();
        UserDTO user = userService.getUserById(userId);
        return Result.success(user);
    }

    @Operation(summary = "更新当前登录用户资料", description = "普通学生可修改一级部门；不能修改角色或负责人资格，负责人不能自行换部门。")
    @PutMapping("/profile")
    public Result<UserDTO> updateMyProfile(@Valid @RequestBody UpdateProfileRequest request) {
        String userId = UserContext.getUserId();
        UserDTO user = userService.updateProfile(userId, request);
        return Result.success(user, "个人资料更新成功");
    }

    @Operation(summary = "校验当前密码并修改本人密码（撤销全部设备会话）")
    @PutMapping("/password")
    public Result<Void> changePassword(@Valid @RequestBody ChangePasswordRequest request) {
        UserContext.CurrentUser user = UserContext.get();
        userService.changePassword(user.getUserId(), user.getSessionId(), request);
        return Result.success(null, "密码已重置，请重新登录");
    }

    @Operation(summary = "获取组织全体通讯录列表（按角色与一级部门排序）")
    @GetMapping("/contacts")
    public Result<List<UserDTO>> getContacts() {
        List<UserDTO> contacts = userService.getAllContacts();
        return Result.success(contacts);
    }

    @Operation(summary = "根据用户 ID 查询指定成员资料")
    @GetMapping("/{id}")
    public Result<UserDTO> getUserById(@PathVariable("id") String id) {
        UserDTO user = userService.getUserById(id);
        return Result.success(user);
    }
}
