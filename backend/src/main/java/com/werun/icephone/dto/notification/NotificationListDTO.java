package com.werun.icephone.dto.notification;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;

/**
 * 通知中心列表：未读数与知悉消息、待办角标相互独立
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class NotificationListDTO {

    private List<NotificationDTO> items;

    private long unreadCount;
}
