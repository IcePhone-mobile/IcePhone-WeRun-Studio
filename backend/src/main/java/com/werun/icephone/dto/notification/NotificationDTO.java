package com.werun.icephone.dto.notification;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

/**
 * 系统通知：标题与正文使用固定模板，不携带会议名称、地点等业务正文
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class NotificationDTO {

    private String id;

    private String eventType;

    private String objectType;

    private String objectId;

    private Integer objectVersion;

    private String title;

    private String body;

    /** App 内点击目的地，如 meeting/u_1，参数只用于定位，不是授权凭据 */
    private String route;

    private String status;

    private LocalDateTime readAt;

    private LocalDateTime createdAt;
}
