package com.werun.icephone.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.chat.ConversationDTO;
import com.werun.icephone.dto.chat.MessageDTO;
import com.werun.icephone.dto.chat.SendMessageRequest;
import com.werun.icephone.dto.chat.WsChatPacket;
import com.werun.icephone.dto.user.UserDTO;
import com.werun.icephone.entity.ConversationEntity;
import com.werun.icephone.entity.MessageEntity;
import com.werun.icephone.entity.UserEntity;
import com.werun.icephone.mapper.ConversationMapper;
import com.werun.icephone.mapper.MessageMapper;
import com.werun.icephone.mapper.UserMapper;
import com.werun.icephone.service.ChatService;
import com.werun.icephone.websocket.WebSocketSessionManager;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.LocalDateTime;
import java.util.*;
import java.util.function.Function;
import java.util.stream.Collectors;

@Slf4j
@Service
@RequiredArgsConstructor
public class ChatServiceImpl implements ChatService {

    private final MessageMapper messageMapper;
    private final ConversationMapper conversationMapper;
    private final UserMapper userMapper;
    private final WebSocketSessionManager sessionManager;

    @Override
    @Transactional(rollbackFor = Exception.class)
    public MessageDTO sendMessage(String senderId, SendMessageRequest request) {
        // 1. 客户端消息防重校验 (幂等性)
        if (StringUtils.hasText(request.getClientMsgId())) {
            MessageEntity existing = messageMapper.selectOne(
                    new LambdaQueryWrapper<MessageEntity>()
                            .eq(MessageEntity::getClientMsgId, request.getClientMsgId())
            );
            if (existing != null) {
                log.info("消息已存在 (幂等返回): clientMsgId={}, msgId={}", request.getClientMsgId(), existing.getId());
                return MessageDTO.fromEntity(existing);
            }
        }

        // 2. 校验接收方是否存在
        UserEntity receiver = userMapper.selectById(request.getReceiverId());
        if (receiver == null) {
            throw new BusinessException(404, "接收方用户不存在");
        }

        // 3. 构建并持久化消息实体
        LocalDateTime now = LocalDateTime.now();
        String msgId = UUID.randomUUID().toString().replace("-", "");
        MessageEntity message = MessageEntity.builder()
                .id(msgId)
                .clientMsgId(request.getClientMsgId())
                .senderId(senderId)
                .receiverId(request.getReceiverId())
                .msgType(StringUtils.hasText(request.getMsgType()) ? request.getMsgType().toUpperCase() : "TEXT")
                .content(request.getContent())
                .fileName(request.getFileName())
                .fileSize(request.getFileSize())
                .isRead(0)
                .createTime(now)
                .build();
        messageMapper.insert(message);

        // 4. 维护发送方的会话记录 (不增加未读数)
        updateConversation(senderId, request.getReceiverId(), message, false);

        // 5. 维护接收方的会话记录 (未读数 +1)
        updateConversation(request.getReceiverId(), senderId, message, true);

        MessageDTO messageDTO = MessageDTO.fromEntity(message);

        // 6. 若接收方在线，通过 WebSocket 实时推达
        if (sessionManager.isUserOnline(request.getReceiverId())) {
            WsChatPacket pushPacket = WsChatPacket.builder()
                    .event("MESSAGE")
                    .id(message.getId())
                    .clientMsgId(message.getClientMsgId())
                    .receiverId(message.getReceiverId())
                    .content(message.getContent())
                    .msgType(message.getMsgType())
                    .fileName(message.getFileName())
                    .fileSize(message.getFileSize())
                    .timestamp(now.toString())
                    .data(messageDTO)
                    .build();
            sessionManager.sendPacketToUser(request.getReceiverId(), pushPacket);
            log.info("新消息已推送到在线用户: receiverId={}, msgId={}", request.getReceiverId(), msgId);
        }

        return messageDTO;
    }

    private void updateConversation(String userId, String peerId, MessageEntity message, boolean incrementUnread) {
        String convId = "conv_" + userId + "_" + peerId;
        ConversationEntity conv = conversationMapper.selectById(convId);
        if (conv == null) {
            conv = ConversationEntity.builder()
                    .id(convId)
                    .userId(userId)
                    .peerId(peerId)
                    .lastMsgId(message.getId())
                    .lastMsgContent(message.getContent())
                    .lastMsgType(message.getMsgType())
                    .lastMsgTime(message.getCreateTime())
                    .unreadCount(incrementUnread ? 1 : 0)
                    .updateTime(message.getCreateTime())
                    .build();
            conversationMapper.insert(conv);
        } else {
            conv.setLastMsgId(message.getId());
            conv.setLastMsgContent(message.getContent());
            conv.setLastMsgType(message.getMsgType());
            conv.setLastMsgTime(message.getCreateTime());
            conv.setUpdateTime(message.getCreateTime());
            if (incrementUnread) {
                conv.setUnreadCount(conv.getUnreadCount() == null ? 1 : conv.getUnreadCount() + 1);
            }
            conversationMapper.updateById(conv);
        }
    }

    @Override
    public List<ConversationDTO> getRecentConversations(String currentUserId) {
        // 查询当前用户的所有单聊会话，按最近更新时间倒序
        List<ConversationEntity> conversations = conversationMapper.selectList(
                new LambdaQueryWrapper<ConversationEntity>()
                        .eq(ConversationEntity::getUserId, currentUserId)
                        .orderByDesc(ConversationEntity::getUpdateTime)
        );

        if (conversations.isEmpty()) {
            return Collections.emptyList();
        }

        // 批量查询聊天对端用户信息
        List<String> peerIds = conversations.stream()
                .map(ConversationEntity::getPeerId)
                .distinct()
                .collect(Collectors.toList());
        List<UserEntity> peers = userMapper.selectBatchIds(peerIds);
        Map<String, UserEntity> peerMap = peers.stream()
                .collect(Collectors.toMap(UserEntity::getId, Function.identity(), (a, b) -> a));

        // 批量查询最后一条消息明细
        List<String> lastMsgIds = conversations.stream()
                .map(ConversationEntity::getLastMsgId)
                .filter(StringUtils::hasText)
                .distinct()
                .collect(Collectors.toList());
        Map<String, MessageEntity> msgMap = Collections.emptyMap();
        if (!lastMsgIds.isEmpty()) {
            List<MessageEntity> messages = messageMapper.selectBatchIds(lastMsgIds);
            msgMap = messages.stream()
                    .collect(Collectors.toMap(MessageEntity::getId, Function.identity(), (a, b) -> a));
        }

        List<ConversationDTO> dtos = new ArrayList<>();
        for (ConversationEntity conv : conversations) {
            UserEntity peerUser = peerMap.get(conv.getPeerId());
            if (peerUser == null) {
                continue;
            }

            MessageEntity lastMsgEntity = msgMap.get(conv.getLastMsgId());
            MessageDTO lastMsgDTO = lastMsgEntity != null
                    ? MessageDTO.fromEntity(lastMsgEntity)
                    : MessageDTO.builder()
                    .id(conv.getLastMsgId())
                    .content(conv.getLastMsgContent())
                    .msgType(conv.getLastMsgType())
                    .timestamp(conv.getLastMsgTime())
                    .build();

            dtos.add(ConversationDTO.builder()
                    .id(conv.getId())
                    .partner(UserDTO.fromEntity(peerUser))
                    .lastMessage(lastMsgDTO)
                    .unreadCount(conv.getUnreadCount() != null ? conv.getUnreadCount() : 0)
                    .updatedAt(conv.getUpdateTime())
                    .build());
        }

        return dtos;
    }

    @Override
    public List<MessageDTO> getMessages(String currentUserId, String partnerId, Integer page, Integer size) {
        int pageNum = (page == null || page < 1) ? 1 : page;
        int pageSize = (size == null || size < 1) ? 50 : Math.min(size, 200);

        Page<MessageEntity> pageParam = new Page<>(pageNum, pageSize);
        Page<MessageEntity> resultPage = messageMapper.selectPage(
                pageParam,
                new LambdaQueryWrapper<MessageEntity>()
                        .and(qw -> qw
                                .nested(n -> n.eq(MessageEntity::getSenderId, currentUserId).eq(MessageEntity::getReceiverId, partnerId))
                                .or(n -> n.eq(MessageEntity::getSenderId, partnerId).eq(MessageEntity::getReceiverId, currentUserId))
                        )
                        .orderByAsc(MessageEntity::getCreateTime)
        );

        return resultPage.getRecords().stream()
                .map(MessageDTO::fromEntity)
                .collect(Collectors.toList());
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void markAsRead(String currentUserId, String partnerId) {
        // 1. 批量更新对方发给当前用户的消息为已读
        messageMapper.update(
                null,
                new LambdaUpdateWrapper<MessageEntity>()
                        .eq(MessageEntity::getSenderId, partnerId)
                        .eq(MessageEntity::getReceiverId, currentUserId)
                        .eq(MessageEntity::getIsRead, 0)
                        .set(MessageEntity::getIsRead, 1)
        );

        // 2. 清零当前用户与对方的会话未读计数
        String convId = "conv_" + currentUserId + "_" + partnerId;
        conversationMapper.update(
                null,
                new LambdaUpdateWrapper<ConversationEntity>()
                        .eq(ConversationEntity::getId, convId)
                        .set(ConversationEntity::getUnreadCount, 0)
        );

        // 3. 向发送方 (partnerId) 推送已读回执
        if (sessionManager.isUserOnline(partnerId)) {
            sessionManager.sendPacketToUser(partnerId, WsChatPacket.builder()
                    .event("READ_RECEIPT")
                    .peerId(currentUserId)
                    .timestamp(LocalDateTime.now().toString())
                    .build());
        }
    }

    @Override
    public int getTotalUnreadCount(String currentUserId) {
        Long count = messageMapper.selectCount(
                new LambdaQueryWrapper<MessageEntity>()
                        .eq(MessageEntity::getReceiverId, currentUserId)
                        .eq(MessageEntity::getIsRead, 0)
        );
        return count != null ? count.intValue() : 0;
    }

    @Override
    @Transactional(rollbackFor = Exception.class)
    public void clearChatHistory(String currentUserId, String partnerId) {
        // 1. 删除双方之间的全部消息明细 (双向)
        messageMapper.delete(
                new LambdaQueryWrapper<MessageEntity>()
                        .and(qw -> qw
                                .nested(n -> n.eq(MessageEntity::getSenderId, currentUserId)
                                        .eq(MessageEntity::getReceiverId, partnerId))
                                .or(n -> n.eq(MessageEntity::getSenderId, partnerId)
                                        .eq(MessageEntity::getReceiverId, currentUserId))
                        )
        );

        // 2. 删除双方各自的会话索引记录，避免聊天记录清空后仍残留在“最近会话”中
        conversationMapper.deleteBatchIds(Arrays.asList(
                "conv_" + currentUserId + "_" + partnerId,
                "conv_" + partnerId + "_" + currentUserId
        ));

        log.info("聊天记录已清空: userId={}, peerId={}", currentUserId, partnerId);
    }
}
