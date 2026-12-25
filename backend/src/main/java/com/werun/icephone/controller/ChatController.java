package com.werun.icephone.controller;

import com.werun.icephone.common.api.Result;
import com.werun.icephone.common.security.UserContext;
import com.werun.icephone.dto.chat.ChatWorkspaceSyncDTO;
import com.werun.icephone.dto.chat.ConversationDTO;
import com.werun.icephone.dto.chat.MarkReadRequest;
import com.werun.icephone.dto.chat.MessageDTO;
import com.werun.icephone.dto.chat.MessageSyncDTO;
import com.werun.icephone.dto.chat.SendMessageRequest;
import com.werun.icephone.service.ChatService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.Parameter;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDateTime;
import java.util.List;

@Tag(name = "IM 即时通讯接口", description = "单聊会话、游标历史、增量同步、水位已读与消息发送")
@RestController
@RequestMapping("/api/chat")
@RequiredArgsConstructor
public class ChatController {

    private final ChatService chatService;

    @Operation(summary = "获取当前用户的最近会话列表", description = "支持可选 updatedAfter（ISO-8601）按更新时间增量拉取，仅返回未隐藏且包含清空水位之后消息的会话。")
    @GetMapping("/conversations")
    public Result<List<ConversationDTO>> getRecentConversations(
            @Parameter(description = "可选增量时间游标（ISO-8601 本地时间）")
            @RequestParam(value = "updatedAfter", required = false)
            @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) LocalDateTime updatedAfter) {
        String currentUserId = UserContext.getUserId();
        return Result.success(chatService.getRecentConversations(currentUserId, updatedAfter));
    }

    @Operation(summary = "重连/回前台全局会话补偿", description = "一次请求返回变更的会话汇总、最新服务端时间与总未读数，替代客户端周期性轮询。")
    @GetMapping("/sync")
    public Result<ChatWorkspaceSyncDTO> syncWorkspace(
            @Parameter(description = "可选增量时间游标（ISO-8601 本地时间）")
            @RequestParam(value = "updatedAfter", required = false)
            @DateTimeFormat(iso = DateTimeFormat.ISO.DATE_TIME) LocalDateTime updatedAfter) {
        String currentUserId = UserContext.getUserId();
        return Result.success(chatService.syncWorkspace(currentUserId, updatedAfter));
    }

    @Operation(summary = "查询历史聊天记录", description = "推荐使用游标参数 beforeSeq 与 limit（按 seq 倒序取页后再按升序返回；不传 beforeSeq 返回最新一页）。未传 beforeSeq 且显式传 page 时保留旧版分页兼容。")
    @GetMapping("/messages/{peerUserId}")
    public Result<List<MessageDTO>> getMessages(
            @PathVariable("peerUserId") String peerUserId,
            @Parameter(description = "游标：查询 seq 小于该值的更早消息，留空则返回最新一页")
            @RequestParam(value = "beforeSeq", required = false) Long beforeSeq,
            @Parameter(description = "游标模式每页条数（1~100，默认 30）")
            @RequestParam(value = "limit", required = false) Integer limit,
            @Parameter(description = "旧版页码（已弃用，请改用 beforeSeq）")
            @RequestParam(value = "page", required = false) Integer page,
            @Parameter(description = "旧版页大小（已弃用，请改用 limit）")
            @RequestParam(value = "size", required = false) Integer size) {
        String currentUserId = UserContext.getUserId();
        if (beforeSeq == null && limit == null && page != null) {
            return Result.success(chatService.getMessages(currentUserId, peerUserId, page, size));
        }
        int effectiveLimit = limit != null ? limit : (size != null ? Math.min(size, 100) : 30);
        return Result.success(chatService.getMessagesByCursor(currentUserId, peerUserId, beforeSeq, effectiveLimit));
    }

    @Operation(summary = "按 seq 增量补齐单聊消息", description = "用于断线重连和发现 seq 空洞时精准拉取 afterSeq 之后的新消息，返回 hasMore 与 nextAfterSeq。")
    @GetMapping("/messages/{peerUserId}/sync")
    public Result<MessageSyncDTO> syncMessages(
            @PathVariable("peerUserId") String peerUserId,
            @Parameter(description = "本地已有最大序列号（默认 0）")
            @RequestParam(value = "afterSeq", defaultValue = "0") Long afterSeq,
            @Parameter(description = "每次补齐条数上限（1~200，默认 100）")
            @RequestParam(value = "limit", defaultValue = "100") Integer limit) {
        String currentUserId = UserContext.getUserId();
        return Result.success(chatService.syncMessages(currentUserId, peerUserId, afterSeq, limit));
    }

    @Operation(summary = "发送单聊消息 (HTTP 方式)", description = "按 (senderId, clientMsgId) 幂等防重；禁止给自己发送消息；返回权威 id、pairKey 与 seq。")
    @PostMapping("/send")
    public Result<MessageDTO> sendMessage(@Valid @RequestBody SendMessageRequest request) {
        String currentUserId = UserContext.getUserId();
        return Result.success(chatService.sendMessage(currentUserId, request));
    }

    @Operation(summary = "按水位标记单聊消息已读", description = "可选在请求体传入 upToSeq 水位，仅标记 seq <= upToSeq 的对方来信并推进对端 peerReadSeq；省略则推进至最新消息。")
    @PostMapping("/read/{peerUserId}")
    public Result<Void> markAsRead(
            @PathVariable("peerUserId") String peerUserId,
            @RequestBody(required = false) MarkReadRequest request) {
        String currentUserId = UserContext.getUserId();
        chatService.markAsRead(currentUserId, peerUserId, request == null ? null : request.getUpToSeq());
        return Result.success();
    }

    @Operation(summary = "获取当前用户的未读消息总数")
    @GetMapping("/unread")
    public Result<Integer> getTotalUnreadCount() {
        String currentUserId = UserContext.getUserId();
        return Result.success(chatService.getTotalUnreadCount(currentUserId));
    }

    @Operation(summary = "清空当前用户视角的单聊记录", description = "仅推进当前用户的 clearedSeq 水位并隐藏会话，不物理删除消息也不影响对端历史。")
    @DeleteMapping("/conversation/{peerUserId}")
    public Result<Void> clearChatHistory(@PathVariable("peerUserId") String peerUserId) {
        String currentUserId = UserContext.getUserId();
        chatService.clearChatHistory(currentUserId, peerUserId);
        return Result.success(null, "聊天记录已清空");
    }
}
