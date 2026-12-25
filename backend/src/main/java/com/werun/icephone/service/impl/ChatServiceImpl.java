package com.werun.icephone.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.chat.ChatWorkspaceSyncDTO;
import com.werun.icephone.dto.chat.ConversationDTO;
import com.werun.icephone.dto.chat.MessageDTO;
import com.werun.icephone.dto.chat.MessageSyncDTO;
import com.werun.icephone.dto.chat.SendMessageRequest;
import com.werun.icephone.dto.chat.WsChatPacket;
import com.werun.icephone.dto.user.UserDTO;
import com.werun.icephone.entity.ChatPairEntity;
import com.werun.icephone.entity.ConversationEntity;
import com.werun.icephone.entity.MessageEntity;
import com.werun.icephone.entity.UserEntity;
import com.werun.icephone.mapper.ChatPairMapper;
import com.werun.icephone.mapper.ConversationMapper;
import com.werun.icephone.mapper.MessageMapper;
import com.werun.icephone.mapper.UserMapper;
import com.werun.icephone.service.ChatService;
import com.werun.icephone.service.chat.ChatPairKeys;
import com.werun.icephone.websocket.ChatEventDispatcher;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;
import org.springframework.util.StringUtils;

import java.time.LocalDateTime;
import java.util.*;
import java.util.function.Function;
import java.util.stream.Collectors;

@Slf4j
@Service
@RequiredArgsConstructor
public class ChatServiceImpl implements ChatService {

    private static final Set<String> ALLOWED_MSG_TYPES = Set.of("TEXT", "IMAGE", "FILE");
    private static final int MAX_CLIENT_MSG_ID_LENGTH = 64;
    private static final int MAX_TEXT_LENGTH = 4000;
    private static final int MAX_MEDIA_URL_LENGTH = 1500;

    private final MessageMapper messageMapper;
    private final ConversationMapper conversationMapper;
    private final ChatPairMapper chatPairMapper;
    private final UserMapper userMapper;
    private final ChatEventDispatcher eventDispatcher;

    @Override
    @Transactional(rollbackFor = Exception.class)
    public MessageDTO sendMessage(String senderId, SendMessageRequest request) {
        return sendMessage(senderId, request, null);
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public MessageDTO sendMessage(String senderId, SendMessageRequest request, String originSessionId) {
        if (!StringUtils.hasText(senderId)) {
            throw new BusinessException(401, "请先登录");
        }
        String clientMsgId = normalizeClientMsgId(request.getClientMsgId());
        String receiverId = request.getReceiverId() == null ? "" : request.getReceiverId().trim();
        if (!StringUtils.hasText(receiverId)) {
            throw new BusinessException(400, "接收方 ID 不能为空");
        }
        if (senderId.equals(receiverId)) {
            throw new BusinessException(400, "不能给自己发送消息");
        }

        String msgType = normalizeMsgType(request.getMsgType());
        String content = normalizeContent(msgType, request.getContent());

        // 1. 按 (sender_id, client_msg_id) 做发送端隔离的幂等校验
        MessageEntity existing = findBySenderAndClientMsgId(senderId, clientMsgId);
        if (existing != null) {
            return MessageDTO.fromEntity(existing);
        }

        // 2. 校验接收方存在
        UserEntity receiver = userMapper.selectById(receiverId);
        if (receiver == null) {
            throw new BusinessException(404, "接收方用户不存在");
        }

        // 3. 锁定单聊关系行，串行分配严格递增的会话级 seq
        LocalDateTime now = LocalDateTime.now();
        String pairKey = ChatPairKeys.pairKey(senderId, receiverId);
        ChatPairEntity pair = lockOrCreatePair(pairKey, senderId, receiverId, now);
        long nextSeq = (pair.getLastSeq() == null ? 0L : pair.getLastSeq()) + 1L;

        MessageEntity message = MessageEntity.builder()
                .id(UUID.randomUUID().toString().replace("-", ""))
                .clientMsgId(clientMsgId)
                .pairKey(pairKey)
                .seq(nextSeq)
                .senderId(senderId)
                .receiverId(receiverId)
                .msgType(msgType)
                .content(content)
                .fileName(request.getFileName())
                .fileSize(request.getFileSize())
                .isRead(0)
                .recalled(0)
                .createTime(now)
                .build();

        try {
            messageMapper.insert(message);
        } catch (DuplicateKeyException e) {
            MessageEntity raced = findBySenderAndClientMsgId(senderId, clientMsgId);
            if (raced != null) {
                return MessageDTO.fromEntity(raced);
            }
            throw e;
        }

        // 4. 更新发号器水位与双方会话汇总（摘要安全截断，未读数由原子水位驱动）
        pair.setLastSeq(nextSeq);
        pair.setUpdatedAt(now);
        chatPairMapper.updateById(pair);

        String summary = ChatPairKeys.summarize(msgType, content, request.getFileName());
        upsertSenderConversation(senderId, receiverId, pairKey, message, summary, now);
        upsertReceiverConversation(receiverId, senderId, pairKey, message, summary, now);

        MessageDTO messageDTO = MessageDTO.fromEntity(message);
        WsChatPacket pushPacket = WsChatPacket.builder()
                .event("MESSAGE")
                .id(message.getId())
                .clientMsgId(message.getClientMsgId())
                .pairKey(pairKey)
                .seq(nextSeq)
                .receiverId(receiverId)
                .content(message.getContent())
                .msgType(message.getMsgType())
                .fileName(message.getFileName())
                .fileSize(message.getFileSize())
                .timestamp(now.toString())
                .data(messageDTO)
                .build();

        // 5. 事务提交后再推送，避免回滚产生幽灵消息；同步发送方其余在线设备
        runAfterCommit(() -> {
            eventDispatcher.sendToUser(receiverId, pushPacket);
            eventDispatcher.sendToUserExceptSession(senderId, originSessionId, pushPacket);
        });

        return messageDTO;
    }

    @Override
    @Transactional(readOnly = true)
    public List<ConversationDTO> getRecentConversations(String currentUserId) {
        return getRecentConversations(currentUserId, null);
    }

    @Override
    @Transactional(readOnly = true)
    public List<ConversationDTO> getRecentConversations(String currentUserId, LocalDateTime updatedAfter) {
        LambdaQueryWrapper<ConversationEntity> wrapper = new LambdaQueryWrapper<ConversationEntity>()
                .eq(ConversationEntity::getUserId, currentUserId)
                .eq(ConversationEntity::getHidden, 0)
                .orderByDesc(ConversationEntity::getUpdateTime);
        if (updatedAfter != null) {
            wrapper.ge(ConversationEntity::getUpdateTime, updatedAfter);
        }
        List<ConversationEntity> conversations = conversationMapper.selectList(wrapper);
        if (conversations.isEmpty()) {
            return Collections.emptyList();
        }

        List<String> peerIds = conversations.stream()
                .map(ConversationEntity::getPeerId)
                .distinct()
                .collect(Collectors.toList());
        Map<String, UserEntity> peerMap = userMapper.selectBatchIds(peerIds).stream()
                .collect(Collectors.toMap(UserEntity::getId, Function.identity(), (a, b) -> a));

        List<String> lastMsgIds = conversations.stream()
                .map(ConversationEntity::getLastMsgId)
                .filter(StringUtils::hasText)
                .distinct()
                .collect(Collectors.toList());
        Map<String, MessageEntity> msgMap = lastMsgIds.isEmpty()
                ? Collections.emptyMap()
                : messageMapper.selectBatchIds(lastMsgIds).stream()
                        .collect(Collectors.toMap(MessageEntity::getId, Function.identity(), (a, b) -> a));

        List<ConversationDTO> dtos = new ArrayList<>();
        for (ConversationEntity conv : conversations) {
            long lastMsgSeq = safeLong(conv.getLastMsgSeq());
            long clearedSeq = safeLong(conv.getClearedSeq());
            if (lastMsgSeq > 0 && lastMsgSeq <= clearedSeq) {
                continue;
            }
            UserEntity peerUser = peerMap.get(conv.getPeerId());
            if (peerUser == null) {
                continue;
            }
            MessageEntity lastMsgEntity = msgMap.get(conv.getLastMsgId());
            MessageDTO lastMsgDTO = lastMsgEntity != null
                    ? MessageDTO.fromEntity(lastMsgEntity)
                    : MessageDTO.builder()
                    .id(conv.getLastMsgId())
                    .pairKey(conv.getPairKey())
                    .seq(conv.getLastMsgSeq())
                    .content(conv.getLastMsgContent())
                    .msgType(conv.getLastMsgType())
                    .timestamp(conv.getLastMsgTime())
                    .build();

            dtos.add(ConversationDTO.builder()
                    .id(conv.getId())
                    .pairKey(conv.getPairKey())
                    .lastMsgSeq(lastMsgSeq)
                    .lastReadSeq(safeLong(conv.getLastReadSeq()))
                    .peerReadSeq(safeLong(conv.getPeerReadSeq()))
                    .clearedSeq(clearedSeq)
                    .partner(UserDTO.fromEntity(peerUser))
                    .lastMessage(lastMsgDTO)
                    .unreadCount(conv.getUnreadCount() != null ? Math.max(0, conv.getUnreadCount()) : 0)
                    .updatedAt(conv.getUpdateTime())
                    .build());
        }
        return dtos;
    }

    @Override
    @Transactional(readOnly = true)
    public ChatWorkspaceSyncDTO syncWorkspace(String currentUserId, LocalDateTime updatedAfter) {
        LocalDateTime serverTime = LocalDateTime.now();
        List<ConversationDTO> changed = getRecentConversations(currentUserId, updatedAfter);
        int totalUnread = getTotalUnreadCount(currentUserId);
        return ChatWorkspaceSyncDTO.builder()
                .serverTime(serverTime)
                .conversations(changed)
                .totalUnreadCount(totalUnread)
                .build();
    }

    @Override
    @Transactional(readOnly = true)
    public List<MessageDTO> getMessages(String currentUserId, String partnerId, Integer page, Integer size) {
        int pageNum = (page == null || page < 1) ? 1 : page;
        int pageSize = (size == null || size < 1) ? 50 : Math.min(size, 200);
        String pairKey = ChatPairKeys.pairKey(currentUserId, partnerId);
        ConversationEntity myConv = conversationMapper.selectById(ChatPairKeys.conversationId(currentUserId, partnerId));
        long clearedSeq = myConv == null ? 0L : safeLong(myConv.getClearedSeq());

        Page<MessageEntity> pageParam = new Page<>(pageNum, pageSize);
        Page<MessageEntity> resultPage = messageMapper.selectPage(
                pageParam,
                new LambdaQueryWrapper<MessageEntity>()
                        .eq(MessageEntity::getPairKey, pairKey)
                        .gt(MessageEntity::getSeq, clearedSeq)
                        .orderByAsc(MessageEntity::getSeq)
        );

        return resultPage.getRecords().stream()
                .map(MessageDTO::fromEntity)
                .collect(Collectors.toList());
    }

    @Override
    @Transactional(readOnly = true)
    public List<MessageDTO> getMessagesByCursor(String currentUserId, String partnerId, Long beforeSeq, Integer limit) {
        int pageSize = (limit == null || limit < 1) ? 30 : Math.min(limit, 100);
        String pairKey = ChatPairKeys.pairKey(currentUserId, partnerId);
        ConversationEntity myConv = conversationMapper.selectById(ChatPairKeys.conversationId(currentUserId, partnerId));
        long clearedSeq = myConv == null ? 0L : safeLong(myConv.getClearedSeq());

        LambdaQueryWrapper<MessageEntity> wrapper = new LambdaQueryWrapper<MessageEntity>()
                .eq(MessageEntity::getPairKey, pairKey)
                .gt(MessageEntity::getSeq, clearedSeq)
                .orderByDesc(MessageEntity::getSeq)
                .last("LIMIT " + pageSize);
        if (beforeSeq != null && beforeSeq > 0) {
            wrapper.lt(MessageEntity::getSeq, beforeSeq);
        }

        List<MessageEntity> records = messageMapper.selectList(wrapper);
        Collections.reverse(records);
        return records.stream()
                .map(MessageDTO::fromEntity)
                .collect(Collectors.toList());
    }

    @Override
    @Transactional(readOnly = true)
    public MessageSyncDTO syncMessages(String currentUserId, String partnerId, Long afterSeq, Integer limit) {
        int pageSize = (limit == null || limit < 1) ? 100 : Math.min(limit, 200);
        String pairKey = ChatPairKeys.pairKey(currentUserId, partnerId);
        ConversationEntity myConv = conversationMapper.selectById(ChatPairKeys.conversationId(currentUserId, partnerId));
        ChatPairEntity pair = chatPairMapper.selectById(pairKey);

        long clearedSeq = myConv == null ? 0L : safeLong(myConv.getClearedSeq());
        long latestSeq = pair == null ? 0L : safeLong(pair.getLastSeq());
        long requestedAfter = afterSeq == null ? 0L : Math.max(0L, afterSeq);
        long effectiveAfter = Math.max(requestedAfter, clearedSeq);

        // 多查 1 条以准确判断是否还有后续增量页
        List<MessageEntity> fetched = messageMapper.selectList(
                new LambdaQueryWrapper<MessageEntity>()
                        .eq(MessageEntity::getPairKey, pairKey)
                        .gt(MessageEntity::getSeq, effectiveAfter)
                        .orderByAsc(MessageEntity::getSeq)
                        .last("LIMIT " + (pageSize + 1))
        );
        boolean hasMore = fetched.size() > pageSize;
        List<MessageEntity> pageRecords = hasMore ? fetched.subList(0, pageSize) : fetched;
        long nextAfterSeq = pageRecords.isEmpty()
                ? effectiveAfter
                : safeLong(pageRecords.get(pageRecords.size() - 1).getSeq());

        return MessageSyncDTO.builder()
                .pairKey(pairKey)
                .messages(pageRecords.stream().map(MessageDTO::fromEntity).collect(Collectors.toList()))
                .hasMore(hasMore)
                .nextAfterSeq(nextAfterSeq)
                .latestSeq(latestSeq)
                .clearedSeq(clearedSeq)
                .build();
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void markAsRead(String currentUserId, String partnerId) {
        markAsRead(currentUserId, partnerId, null);
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void markAsRead(String currentUserId, String partnerId, Long upToSeq) {
        if (!StringUtils.hasText(currentUserId) || !StringUtils.hasText(partnerId) || currentUserId.equals(partnerId)) {
            return;
        }
        String pairKey = ChatPairKeys.pairKey(currentUserId, partnerId);
        ChatPairEntity pair = chatPairMapper.lockByPairKey(pairKey);
        if (pair == null) {
            return;
        }
        String myConvId = ChatPairKeys.conversationId(currentUserId, partnerId);
        ConversationEntity myConv = conversationMapper.selectById(myConvId);
        if (myConv == null) {
            return;
        }
        long maxSeq = safeLong(pair.getLastSeq());
        long currentReadSeq = safeLong(myConv.getLastReadSeq());
        long requestedSeq = upToSeq == null ? maxSeq : upToSeq;
        long targetSeq = Math.max(0L, Math.min(requestedSeq, maxSeq));
        if (targetSeq <= currentReadSeq) {
            return;
        }

        // 1. 仅标记 <= targetSeq 的对方来信为已读，避免误标在途新消息
        messageMapper.update(
                null,
                new LambdaUpdateWrapper<MessageEntity>()
                        .eq(MessageEntity::getPairKey, pairKey)
                        .eq(MessageEntity::getSenderId, partnerId)
                        .eq(MessageEntity::getReceiverId, currentUserId)
                        .le(MessageEntity::getSeq, targetSeq)
                        .eq(MessageEntity::getIsRead, 0)
                        .set(MessageEntity::getIsRead, 1)
        );

        // 2. 按真实剩余未读消息数重算本人未读计数（避免把己方发送的消息计入未读）
        Long remaining = messageMapper.selectCount(
                new LambdaQueryWrapper<MessageEntity>()
                        .eq(MessageEntity::getPairKey, pairKey)
                        .eq(MessageEntity::getReceiverId, currentUserId)
                        .gt(MessageEntity::getSeq, targetSeq)
                        .eq(MessageEntity::getIsRead, 0)
        );
        int unreadCount = remaining == null ? 0 : remaining.intValue();
        conversationMapper.update(
                null,
                new LambdaUpdateWrapper<ConversationEntity>()
                        .eq(ConversationEntity::getId, myConvId)
                        .set(ConversationEntity::getLastReadSeq, targetSeq)
                        .set(ConversationEntity::getUnreadCount, unreadCount)
        );

        // 3. 单调推进对端的 peer_read_seq
        String peerConvId = ChatPairKeys.conversationId(partnerId, currentUserId);
        conversationMapper.update(
                null,
                new LambdaUpdateWrapper<ConversationEntity>()
                        .eq(ConversationEntity::getId, peerConvId)
                        .lt(ConversationEntity::getPeerReadSeq, targetSeq)
                        .set(ConversationEntity::getPeerReadSeq, targetSeq)
        );

        WsChatPacket receipt = WsChatPacket.builder()
                .event("READ_RECEIPT")
                .pairKey(pairKey)
                .peerId(currentUserId)
                .upToSeq(targetSeq)
                .timestamp(LocalDateTime.now().toString())
                .build();
        runAfterCommit(() -> {
            eventDispatcher.sendToUser(partnerId, receipt);
            eventDispatcher.sendToUserExceptSession(currentUserId, null, WsChatPacket.builder()
                    .event("READ_RECEIPT")
                    .pairKey(pairKey)
                    .peerId(partnerId)
                    .upToSeq(targetSeq)
                    .timestamp(LocalDateTime.now().toString())
                    .build());
        });
    }

    @Override
    @Transactional(readOnly = true)
    public int getTotalUnreadCount(String currentUserId) {
        List<ConversationEntity> conversations = conversationMapper.selectList(
                new LambdaQueryWrapper<ConversationEntity>()
                        .select(ConversationEntity::getUnreadCount)
                        .eq(ConversationEntity::getUserId, currentUserId)
                        .eq(ConversationEntity::getHidden, 0)
        );
        return conversations.stream()
                .mapToInt(c -> c.getUnreadCount() == null ? 0 : Math.max(0, c.getUnreadCount()))
                .sum();
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void clearChatHistory(String currentUserId, String partnerId) {
        String pairKey = ChatPairKeys.pairKey(currentUserId, partnerId);
        ChatPairEntity pair = chatPairMapper.lockByPairKey(pairKey);
        long maxSeq = pair == null ? 0L : safeLong(pair.getLastSeq());

        String myConvId = ChatPairKeys.conversationId(currentUserId, partnerId);
        ConversationEntity myConv = conversationMapper.selectById(myConvId);
        if (myConv != null) {
            long newClearedSeq = Math.max(safeLong(myConv.getClearedSeq()), maxSeq);
            long newReadSeq = Math.max(safeLong(myConv.getLastReadSeq()), maxSeq);
            conversationMapper.update(
                    null,
                    new LambdaUpdateWrapper<ConversationEntity>()
                            .eq(ConversationEntity::getId, myConvId)
                            .set(ConversationEntity::getClearedSeq, newClearedSeq)
                            .set(ConversationEntity::getLastReadSeq, newReadSeq)
                            .set(ConversationEntity::getUnreadCount, 0)
                            .set(ConversationEntity::getHidden, 1)
            );
        }
        // 同步清空本人视角下对方未读消息状态，但不物理删除消息也不影响对方会话
        if (maxSeq > 0) {
            messageMapper.update(
                    null,
                    new LambdaUpdateWrapper<MessageEntity>()
                            .eq(MessageEntity::getPairKey, pairKey)
                            .eq(MessageEntity::getReceiverId, currentUserId)
                            .le(MessageEntity::getSeq, maxSeq)
                            .eq(MessageEntity::getIsRead, 0)
                            .set(MessageEntity::getIsRead, 1)
            );
        }
        log.info("已按单向水位清空会话: userId={}, peerId={}, clearedSeq={}", currentUserId, partnerId, maxSeq);
    }

    // ------------------------------------------------------------------ 内部辅助

    private ChatPairEntity lockOrCreatePair(String pairKey, String firstUserId, String secondUserId, LocalDateTime now) {
        ChatPairEntity existing = chatPairMapper.lockByPairKey(pairKey);
        if (existing != null) {
            return existing;
        }
        ChatPairEntity created = ChatPairEntity.builder()
                .pairKey(pairKey)
                .userA(ChatPairKeys.userA(firstUserId, secondUserId))
                .userB(ChatPairKeys.userB(firstUserId, secondUserId))
                .lastSeq(0L)
                .updatedAt(now)
                .build();
        try {
            chatPairMapper.insert(created);
        } catch (DuplicateKeyException ignored) {
            // 并发首次建会话：回落重新加行锁
        }
        return chatPairMapper.lockByPairKey(pairKey);
    }

    private void upsertSenderConversation(String userId, String peerId, String pairKey,
                                          MessageEntity message, String summary, LocalDateTime now) {
        String convId = ChatPairKeys.conversationId(userId, peerId);
        ConversationEntity conv = conversationMapper.selectById(convId);
        if (conv == null) {
            conversationMapper.insert(ConversationEntity.builder()
                    .id(convId)
                    .userId(userId)
                    .peerId(peerId)
                    .pairKey(pairKey)
                    .lastMsgId(message.getId())
                    .lastMsgSeq(message.getSeq())
                    .lastReadSeq(message.getSeq())
                    .peerReadSeq(0L)
                    .clearedSeq(0L)
                    .hidden(0)
                    .lastMsgContent(summary)
                    .lastMsgType(message.getMsgType())
                    .lastMsgTime(now)
                    .unreadCount(0)
                    .updateTime(now)
                    .build());
            return;
        }
        conversationMapper.update(
                null,
                new LambdaUpdateWrapper<ConversationEntity>()
                        .eq(ConversationEntity::getId, convId)
                        .set(ConversationEntity::getPairKey, pairKey)
                        .set(ConversationEntity::getLastMsgId, message.getId())
                        .set(ConversationEntity::getLastMsgSeq, message.getSeq())
                        .set(ConversationEntity::getLastReadSeq, Math.max(safeLong(conv.getLastReadSeq()), message.getSeq()))
                        .set(ConversationEntity::getLastMsgContent, summary)
                        .set(ConversationEntity::getLastMsgType, message.getMsgType())
                        .set(ConversationEntity::getLastMsgTime, now)
                        .set(ConversationEntity::getUnreadCount, 0)
                        .set(ConversationEntity::getHidden, 0)
                        .set(ConversationEntity::getUpdateTime, now)
        );
    }

    private void upsertReceiverConversation(String userId, String peerId, String pairKey,
                                            MessageEntity message, String summary, LocalDateTime now) {
        String convId = ChatPairKeys.conversationId(userId, peerId);
        ConversationEntity conv = conversationMapper.selectById(convId);
        if (conv == null) {
            conversationMapper.insert(ConversationEntity.builder()
                    .id(convId)
                    .userId(userId)
                    .peerId(peerId)
                    .pairKey(pairKey)
                    .lastMsgId(message.getId())
                    .lastMsgSeq(message.getSeq())
                    .lastReadSeq(0L)
                    .peerReadSeq(0L)
                    .clearedSeq(0L)
                    .hidden(0)
                    .lastMsgContent(summary)
                    .lastMsgType(message.getMsgType())
                    .lastMsgTime(now)
                    .unreadCount(1)
                    .updateTime(now)
                    .build());
            return;
        }
        // 使用 SQL 原子自增避免并发丢未读数（同对用户已持有 im_chat_pair 行锁，双保险）
        conversationMapper.update(
                null,
                new LambdaUpdateWrapper<ConversationEntity>()
                        .eq(ConversationEntity::getId, convId)
                        .set(ConversationEntity::getPairKey, pairKey)
                        .set(ConversationEntity::getLastMsgId, message.getId())
                        .set(ConversationEntity::getLastMsgSeq, message.getSeq())
                        .set(ConversationEntity::getLastMsgContent, summary)
                        .set(ConversationEntity::getLastMsgType, message.getMsgType())
                        .set(ConversationEntity::getLastMsgTime, now)
                        .setSql("unread_count = COALESCE(unread_count, 0) + 1")
                        .set(ConversationEntity::getHidden, 0)
                        .set(ConversationEntity::getUpdateTime, now)
        );
    }

    private MessageEntity findBySenderAndClientMsgId(String senderId, String clientMsgId) {
        return messageMapper.selectOne(new LambdaQueryWrapper<MessageEntity>()
                .eq(MessageEntity::getSenderId, senderId)
                .eq(MessageEntity::getClientMsgId, clientMsgId));
    }

    private String normalizeClientMsgId(String raw) {
        if (!StringUtils.hasText(raw)) {
            throw new BusinessException(400, "clientMsgId 不能为空");
        }
        String value = raw.trim();
        if (value.length() > MAX_CLIENT_MSG_ID_LENGTH) {
            throw new BusinessException(400, "clientMsgId 不能超过 " + MAX_CLIENT_MSG_ID_LENGTH + " 个字符");
        }
        return value;
    }

    private String normalizeMsgType(String raw) {
        String value = StringUtils.hasText(raw) ? raw.trim().toUpperCase(Locale.ROOT) : "TEXT";
        if (!ALLOWED_MSG_TYPES.contains(value)) {
            throw new BusinessException(400, "不支持的消息类型: " + value);
        }
        return value;
    }

    private String normalizeContent(String msgType, String raw) {
        if (!StringUtils.hasText(raw)) {
            throw new BusinessException(400, "消息内容不能为空");
        }
        String value = raw.trim();
        int maxLen = "TEXT".equals(msgType) ? MAX_TEXT_LENGTH : MAX_MEDIA_URL_LENGTH;
        if (value.length() > maxLen) {
            throw new BusinessException(400, "消息内容超出长度限制（最多 " + maxLen + " 字符）");
        }
        return value;
    }

    private void runAfterCommit(Runnable task) {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    task.run();
                }
            });
        } else {
            task.run();
        }
    }

    private long safeLong(Long value) {
        return value == null ? 0L : value;
    }
}
