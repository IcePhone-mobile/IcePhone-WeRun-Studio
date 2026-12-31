package com.werun.icephone.service;

import com.werun.icephone.dto.notification.NotificationListDTO;

import java.util.Collection;

/**
 * 协作通知中心：只在业务提交成功后登记提醒，幂等键为
 * 事件类型 + 对象类型 + 对象ID + 对象版本 + 接收人
 */
public interface NotificationService {

    /** 会议邀请：每名受邀成员一条 */
    void publishMeetingInvited(String meetingId, int inviteVersion, Collection<String> recipientIds);

    /** 需要重新确认的改期：只发给未请假的受邀人，旧版本事件同时失效（含已请假者） */
    void publishMeetingRescheduled(String meetingId, int inviteVersion,
                                   Collection<String> recipientIds,
                                   Collection<String> revokeScope);

    /** 取消会议：撤回旧提醒并向受邀人发送取消提醒 */
    void revokeMeetingEvents(String meetingId, Collection<String> recipientIds);

    void publishMeetingCanceled(String meetingId, int revision, Collection<String> recipientIds);

    /** 任务域关键变动提醒（加入项目、分派、转派、延期、退回、取消） */
    void publishProjectAssigned(String projectId, int version, Collection<String> recipientIds);

    void publishTaskEvent(String eventType, String taskId, int version, Collection<String> recipientIds);

    NotificationListDTO list(String userId, boolean unreadOnly);

    void markRead(String notificationId, String userId);

    int markAllRead(String userId);
}
