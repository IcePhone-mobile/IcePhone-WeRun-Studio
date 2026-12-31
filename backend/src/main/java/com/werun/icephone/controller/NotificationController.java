package com.werun.icephone.controller;

import com.werun.icephone.common.api.Result;
import com.werun.icephone.common.security.UserContext;
import com.werun.icephone.dto.notification.NotificationListDTO;
import com.werun.icephone.service.NotificationService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@Tag(name = "通知中心", description = "系统通知事件：固定文案、按接收人幂等、旧版本自动失效")
@RestController
@RequestMapping("/api/notifications")
@RequiredArgsConstructor
public class NotificationController {

    private final NotificationService notificationService;

    @Operation(summary = "获取我的系统通知 (含未读数)")
    @GetMapping
    public Result<NotificationListDTO> list(
            @RequestParam(value = "unreadOnly", required = false, defaultValue = "false") boolean unreadOnly) {
        return Result.success(notificationService.list(UserContext.getUserId(), unreadOnly));
    }

    @Operation(summary = "标记单条通知已读 (已读不代表已处理)")
    @PostMapping("/{id}/read")
    public Result<Void> markRead(@PathVariable("id") String id) {
        notificationService.markRead(id, UserContext.getUserId());
        return Result.success();
    }

    @Operation(summary = "批量标记我的未读通知为已读 (不影响已失效记录)")
    @PostMapping("/read-all")
    public Result<Integer> markAllRead() {
        return Result.success(notificationService.markAllRead(UserContext.getUserId()));
    }
}
