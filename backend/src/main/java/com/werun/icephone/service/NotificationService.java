package com.werun.icephone.service;

import com.werun.icephone.dto.notification.NotificationListDTO;

import java.util.Collection;

/**
 * 通知矩阵：只在业务提交成功后登记事件，幂等键为
 * 事件类型 + 对象类型 + 对象ID + 对象版本 + 接收人
 */
public interface NotificationService {

    /** 会议邀请：每名受邀成员一条 */
    void publishMeetingInvited(String meetingId, int inviteVersion, Collection<String> recipientIds);

    /** 需要重新确认的改期：只发给未请假的受邀人，旧版本事件同时失效（含已请假者） */
    void publishMeetingRescheduled(String meetingId, int inviteVersion,
                                   Collection<String> recipientIds,
                                   Collection<String> revokeScope);

    /** 取消会议：撤回该会议尚未读的事件，不新增系统通知 */
    void revokeMeetingEvents(String meetingId, Collection<String> recipientIds);

    NotificationListDTO list(String userId, boolean unreadOnly);

    void markRead(String notificationId, String userId);
}
