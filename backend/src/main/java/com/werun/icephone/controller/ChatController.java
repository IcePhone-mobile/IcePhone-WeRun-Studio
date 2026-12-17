package com.werun.icephone.controller;

import com.werun.icephone.common.api.Result;
import com.werun.icephone.common.security.UserContext;
import com.werun.icephone.dto.chat.ConversationDTO;
import com.werun.icephone.dto.chat.MessageDTO;
import com.werun.icephone.dto.chat.SendMessageRequest;
import com.werun.icephone.service.ChatService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@Tag(name = "IM 即时通讯接口", description = "单聊会话、历史消息、已读标记与消息发送")
@RestController
@RequestMapping("/api/chat")
@RequiredArgsConstructor
public class ChatController {

    private final ChatService chatService;

    @Operation(summary = "获取当前用户的最近会话列表")
    @GetMapping("/conversations")
    public Result<List<ConversationDTO>> getRecentConversations() {
        String currentUserId = UserContext.getUserId();
        return Result.success(chatService.getRecentConversations(currentUserId));
    }

    @Operation(summary = "分页拉取与指定联系人的历史聊天记录")
    @GetMapping("/messages/{peerUserId}")
    public Result<List<MessageDTO>> getMessages(
            @PathVariable("peerUserId") String peerUserId,
            @RequestParam(value = "page", defaultValue = "1") Integer page,
            @RequestParam(value = "size", defaultValue = "50") Integer size) {
        String currentUserId = UserContext.getUserId();
        return Result.success(chatService.getMessages(currentUserId, peerUserId, page, size));
    }

    @Operation(summary = "发送单聊消息 (HTTP 方式)")
    @PostMapping("/send")
    public Result<MessageDTO> sendMessage(@Valid @RequestBody SendMessageRequest request) {
        String currentUserId = UserContext.getUserId();
        return Result.success(chatService.sendMessage(currentUserId, request));
    }

    @Operation(summary = "标记与指定联系人的消息为已读")
    @PostMapping("/read/{peerUserId}")
    public Result<Void> markAsRead(@PathVariable("peerUserId") String peerUserId) {
        String currentUserId = UserContext.getUserId();
        chatService.markAsRead(currentUserId, peerUserId);
        return Result.success();
    }

    @Operation(summary = "获取当前用户的未读消息总数")
    @GetMapping("/unread")
    public Result<Integer> getTotalUnreadCount() {
        String currentUserId = UserContext.getUserId();
        return Result.success(chatService.getTotalUnreadCount(currentUserId));
    }

    @Operation(summary = "清空与指定联系人的聊天记录 (本地+数据库)")
    @DeleteMapping("/conversation/{peerUserId}")
    public Result<Void> clearChatHistory(@PathVariable("peerUserId") String peerUserId) {
        String currentUserId = UserContext.getUserId();
        chatService.clearChatHistory(currentUserId, peerUserId);
        return Result.success(null, "聊天记录已清空");
    }
}
