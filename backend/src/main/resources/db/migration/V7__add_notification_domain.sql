-- ========================================================
-- 通知域：系统通知事件表（通知矩阵落地）
-- 只在五个事件上产生：PROJECT_ASSIGNED / TASK_ASSIGNED / TASK_REASSIGNED /
-- MEETING_INVITED / MEETING_RESCHEDULED，本期实现会议两项
-- 幂等键：事件类型 + 对象类型 + 对象ID + 对象版本 + 接收人
-- 只存模板键与投递状态，不存会议名称、地点等业务正文，避免锁屏泄露
-- ========================================================

CREATE TABLE IF NOT EXISTS notification_event (
    id VARCHAR(36) NOT NULL COMMENT '事件ID',
    event_type VARCHAR(40) NOT NULL COMMENT '事件类型: MEETING_INVITED / MEETING_RESCHEDULED 等',
    object_type VARCHAR(20) NOT NULL COMMENT '对象类型: MEETING',
    object_id VARCHAR(36) NOT NULL COMMENT '对象ID',
    object_version INT NOT NULL DEFAULT 1 COMMENT '对象版本（会议的邀请版本）',
    recipient_id VARCHAR(36) NOT NULL COMMENT '接收人用户ID',
    template_key VARCHAR(40) NOT NULL COMMENT '固定文案模板键',
    status VARCHAR(20) NOT NULL DEFAULT 'pending' COMMENT '状态: pending=待读 / read=已读 / revoked=已失效',
    read_at DATETIME NULL COMMENT '已读时间',
    create_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发生时间',
    update_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '更新时间',
    PRIMARY KEY (id),
    UNIQUE KEY uk_notification_event (event_type, object_type, object_id, object_version, recipient_id),
    KEY idx_notification_recipient (recipient_id, status, create_time),
    KEY idx_notification_object (object_type, object_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='系统通知事件表';

-- 演示数据：为已有三场会议的受邀成员补一条会议邀请通知（与受邀记录一一对应）
INSERT INTO notification_event
    (id, event_type, object_type, object_id, object_version, recipient_id, template_key, status, create_time)
SELECT CONCAT('ne_', mi.id), 'MEETING_INVITED', 'MEETING', mi.meeting_id, mi.invite_version,
       mi.user_id, 'MEETING_INVITED', 'pending',
       COALESCE(mi.create_time, CURRENT_TIMESTAMP)
FROM meeting_invitee mi;
