package com.werun.icephone.service.impl;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.conditions.update.LambdaUpdateWrapper;
import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.notification.NotificationDTO;
import com.werun.icephone.dto.notification.NotificationListDTO;
import com.werun.icephone.entity.NotificationEventEntity;
import com.werun.icephone.mapper.NotificationEventMapper;
import com.werun.icephone.service.NotificationService;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.util.StringUtils;

import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Collection;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

/**
 * 通知矩阵实现：固定文案 + 幂等登记 + 版本失效
 */
@Service
@RequiredArgsConstructor
public class NotificationServiceImpl implements NotificationService {

    public static final String TYPE_MEETING_INVITED = "MEETING_INVITED";
    public static final String TYPE_MEETING_RESCHEDULED = "MEETING_RESCHEDULED";
    public static final String TYPE_MEETING_CANCELED = "MEETING_CANCELED";
    public static final String TYPE_PROJECT_ASSIGNED = "PROJECT_ASSIGNED";
    public static final String TYPE_TASK_ASSIGNED = "TASK_ASSIGNED";
    public static final String TYPE_TASK_REASSIGNED = "TASK_REASSIGNED";
    public static final String TYPE_TASK_DELAYED = "TASK_DELAYED";
    public static final String TYPE_TASK_RETURNED = "TASK_RETURNED";
    public static final String TYPE_TASK_CANCELED = "TASK_CANCELED";

    public static final String OBJECT_MEETING = "MEETING";
    public static final String OBJECT_PROJECT = "PROJECT";
    public static final String OBJECT_TASK = "TASK";

    public static final String STATUS_PENDING = "pending";
    public static final String STATUS_READ = "read";
    public static final String STATUS_REVOKED = "revoked";

    private static final String TITLE_INVITED = "你收到一条会议邀请";
    private static final String BODY_INVITED = "打开 IcePhone 查看会议信息并回应。";
    private static final String TITLE_RESCHEDULED = "会议时间已更新";
    private static final String BODY_RESCHEDULED = "打开 IcePhone 查看新安排并重新确认。";
    private static final String TITLE_MEETING_CANCELED = "一场会议已取消";
    private static final String BODY_MEETING_CANCELED = "打开 IcePhone 查看会议最新状态。";
    private static final String TITLE_PROJECT_ASSIGNED = "你被加入一个项目";
    private static final String BODY_PROJECT_ASSIGNED = "打开 IcePhone 查看项目安排。";
    private static final String TITLE_TASK_ASSIGNED = "你有一项新任务";
    private static final String BODY_TASK_ASSIGNED = "打开 IcePhone 查看任务和截止时间。";
    private static final String TITLE_TASK_DELAYED = "任务截止时间已调整";
    private static final String BODY_TASK_DELAYED = "打开 IcePhone 查看任务最新截止时间。";
    private static final String TITLE_TASK_RETURNED = "任务成果已退回";
    private static final String BODY_TASK_RETURNED = "打开 IcePhone 查看退回说明并修改。";
    private static final String TITLE_TASK_CANCELED = "一项任务已取消";
    private static final String BODY_TASK_CANCELED = "打开 IcePhone 查看任务最新状态。";

    private static final Set<String> VISIBLE_STATUS = Set.of(STATUS_PENDING, STATUS_READ);

    private final NotificationEventMapper notificationEventMapper;

    @Override
    @Transactional
    public void publishMeetingInvited(String meetingId, int inviteVersion, Collection<String> recipientIds) {
        publish(TYPE_MEETING_INVITED, OBJECT_MEETING, meetingId, inviteVersion, recipientIds);
    }

    @Override
    @Transactional
    public void publishMeetingRescheduled(String meetingId, int inviteVersion,
                                          Collection<String> recipientIds,
                                          Collection<String> revokeScope) {
        // 旧安排的通知不能继续引导用户按旧时间回应：先让旧版本事件失效
        // 失效范围含本次不再收到新通知的已请假者，避免他们留下永远无法处理的待办
        if (revokeScope != null && !revokeScope.isEmpty()) {
            notificationEventMapper.update(null, new LambdaUpdateWrapper<NotificationEventEntity>()
                    .eq(NotificationEventEntity::getObjectType, OBJECT_MEETING)
                    .eq(NotificationEventEntity::getObjectId, meetingId)
                    .in(NotificationEventEntity::getEventType, TYPE_MEETING_INVITED, TYPE_MEETING_RESCHEDULED)
                    .lt(NotificationEventEntity::getObjectVersion, inviteVersion)
                    .eq(NotificationEventEntity::getStatus, STATUS_PENDING)
                    .in(NotificationEventEntity::getRecipientId, revokeScope)
                    .set(NotificationEventEntity::getStatus, STATUS_REVOKED)
                    .set(NotificationEventEntity::getUpdateTime, LocalDateTime.now()));
        }
        if (recipientIds == null || recipientIds.isEmpty()) {
            return;
        }
        publish(TYPE_MEETING_RESCHEDULED, OBJECT_MEETING, meetingId, inviteVersion, recipientIds);
    }

    @Override
    @Transactional
    public void revokeMeetingEvents(String meetingId, Collection<String> recipientIds) {
        LambdaUpdateWrapper<NotificationEventEntity> wrapper = new LambdaUpdateWrapper<NotificationEventEntity>()
                .eq(NotificationEventEntity::getObjectType, OBJECT_MEETING)
                .eq(NotificationEventEntity::getObjectId, meetingId)
                .eq(NotificationEventEntity::getStatus, STATUS_PENDING)
                .set(NotificationEventEntity::getStatus, STATUS_REVOKED)
                .set(NotificationEventEntity::getUpdateTime, LocalDateTime.now());
        if (recipientIds != null && !recipientIds.isEmpty()) {
            wrapper.in(NotificationEventEntity::getRecipientId, recipientIds);
        }
        notificationEventMapper.update(null, wrapper);
    }

    @Override
    @Transactional
    public void publishMeetingCanceled(String meetingId, int revision, Collection<String> recipientIds) {
        revokeMeetingEvents(meetingId, recipientIds);
        publish(TYPE_MEETING_CANCELED, OBJECT_MEETING, meetingId, revision, recipientIds);
    }

    @Override
    @Transactional
    public void publishProjectAssigned(String projectId, int version, Collection<String> recipientIds) {
        publish(TYPE_PROJECT_ASSIGNED, OBJECT_PROJECT, projectId, version, recipientIds);
    }

    @Override
    @Transactional
    public void publishTaskEvent(String eventType, String taskId, int version, Collection<String> recipientIds) {
        if (!Set.of(TYPE_TASK_ASSIGNED, TYPE_TASK_REASSIGNED, TYPE_TASK_DELAYED,
                TYPE_TASK_RETURNED, TYPE_TASK_CANCELED).contains(eventType)) {
            return;
        }
        publish(eventType, OBJECT_TASK, taskId, version, recipientIds);
    }

    @Override
    public NotificationListDTO list(String userId, boolean unreadOnly) {
        if (!StringUtils.hasText(userId)) {
            throw new BusinessException(401, "请先登录");
        }
        LambdaQueryWrapper<NotificationEventEntity> wrapper = new LambdaQueryWrapper<NotificationEventEntity>()
                .eq(NotificationEventEntity::getRecipientId, userId)
                .orderByDesc(NotificationEventEntity::getCreateTime);
        if (unreadOnly) {
            wrapper.eq(NotificationEventEntity::getStatus, STATUS_PENDING);
        } else {
            wrapper.in(NotificationEventEntity::getStatus, VISIBLE_STATUS);
        }

        List<NotificationDTO> items = new ArrayList<>();
        for (NotificationEventEntity event : notificationEventMapper.selectList(wrapper)) {
            NotificationDTO dto = toDTO(event);
            if (dto != null) {
                items.add(dto);
            }
        }
        long unread = notificationEventMapper.selectCount(new LambdaQueryWrapper<NotificationEventEntity>()
                .eq(NotificationEventEntity::getRecipientId, userId)
                .eq(NotificationEventEntity::getStatus, STATUS_PENDING));
        return NotificationListDTO.builder().items(items).unreadCount(unread).build();
    }

    @Override
    @Transactional
    public void markRead(String notificationId, String userId) {
        NotificationEventEntity event = notificationEventMapper.selectById(notificationId);
        // 不泄露他人通知是否存在
        if (event == null || !userId.equals(event.getRecipientId())) {
            throw new BusinessException(403, "无权操作该通知");
        }
        if (STATUS_READ.equals(event.getStatus())) {
            return;
        }
        if (STATUS_REVOKED.equals(event.getStatus())) {
            throw new BusinessException(400, "这条提醒已失效，请以 App 中的最新安排为准");
        }
        event.setStatus(STATUS_READ);
        event.setReadAt(LocalDateTime.now());
        notificationEventMapper.updateById(event);
    }

    @Override
    @Transactional
    public int markAllRead(String userId) {
        if (!StringUtils.hasText(userId)) {
            throw new BusinessException(401, "请先登录");
        }
        LocalDateTime now = LocalDateTime.now();
        return notificationEventMapper.update(null, new LambdaUpdateWrapper<NotificationEventEntity>()
                .eq(NotificationEventEntity::getRecipientId, userId)
                .eq(NotificationEventEntity::getStatus, STATUS_PENDING)
                .set(NotificationEventEntity::getStatus, STATUS_READ)
                .set(NotificationEventEntity::getReadAt, now)
                .set(NotificationEventEntity::getUpdateTime, now));
    }

    private void publish(String eventType, String objectType, String objectId, int objectVersion,
                         Collection<String> recipientIds) {
        if (recipientIds == null || recipientIds.isEmpty()) {
            return;
        }
        for (String recipientId : new LinkedHashSet<>(recipientIds)) {
            if (!StringUtils.hasText(recipientId)) {
                continue;
            }
            Long exists = notificationEventMapper.selectCount(new LambdaQueryWrapper<NotificationEventEntity>()
                    .eq(NotificationEventEntity::getEventType, eventType)
                    .eq(NotificationEventEntity::getObjectType, objectType)
                    .eq(NotificationEventEntity::getObjectId, objectId)
                    .eq(NotificationEventEntity::getObjectVersion, objectVersion)
                    .eq(NotificationEventEntity::getRecipientId, recipientId));
            if (exists != null && exists > 0) {
                continue;
            }
            try {
                notificationEventMapper.insert(NotificationEventEntity.builder()
                        .eventType(eventType)
                        .objectType(objectType)
                        .objectId(objectId)
                        .objectVersion(objectVersion)
                        .recipientId(recipientId)
                        .templateKey(eventType)
                        .status(STATUS_PENDING)
                        .build());
            } catch (DuplicateKeyException ignored) {
                // 并发重复提交由唯一键兜底，不产生第二条事件
            }
        }
    }

    private NotificationDTO toDTO(NotificationEventEntity event) {
        String title;
        String body;
        switch (event.getEventType()) {
            case TYPE_MEETING_INVITED -> {
                title = TITLE_INVITED;
                body = BODY_INVITED;
            }
            case TYPE_MEETING_RESCHEDULED -> {
                title = TITLE_RESCHEDULED;
                body = BODY_RESCHEDULED;
            }
            case TYPE_MEETING_CANCELED -> {
                title = TITLE_MEETING_CANCELED;
                body = BODY_MEETING_CANCELED;
            }
            case TYPE_PROJECT_ASSIGNED -> {
                title = TITLE_PROJECT_ASSIGNED;
                body = BODY_PROJECT_ASSIGNED;
            }
            case TYPE_TASK_ASSIGNED, TYPE_TASK_REASSIGNED -> {
                title = TITLE_TASK_ASSIGNED;
                body = BODY_TASK_ASSIGNED;
            }
            case TYPE_TASK_DELAYED -> {
                title = TITLE_TASK_DELAYED;
                body = BODY_TASK_DELAYED;
            }
            case TYPE_TASK_RETURNED -> {
                title = TITLE_TASK_RETURNED;
                body = BODY_TASK_RETURNED;
            }
            case TYPE_TASK_CANCELED -> {
                title = TITLE_TASK_CANCELED;
                body = BODY_TASK_CANCELED;
            }
            default -> {
                return null;
            }
        }
        String route = switch (event.getObjectType() == null ? "" : event.getObjectType()) {
            case OBJECT_MEETING -> "meeting/" + event.getObjectId();
            case OBJECT_PROJECT -> "project/" + event.getObjectId();
            case OBJECT_TASK -> "task/" + event.getObjectId();
            default -> null;
        };
        return NotificationDTO.builder()
                .id(event.getId())
                .eventType(event.getEventType())
                .objectType(event.getObjectType())
                .objectId(event.getObjectId())
                .objectVersion(event.getObjectVersion())
                .title(title)
                .body(body)
                .route(route)
                .status(event.getStatus())
                .readAt(event.getReadAt())
                .createdAt(event.getCreateTime())
                .build();
    }
}
