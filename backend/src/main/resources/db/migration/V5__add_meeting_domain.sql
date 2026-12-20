-- ========================================================
-- 会议域：会议主表 + 受邀表 + 变更记录表
-- 权限口径：部门负责人管理本部门会议；管理员/教师可跨部门管理；普通学生仅参与本人受邀的会议
-- ========================================================

CREATE TABLE IF NOT EXISTS meeting (
    id VARCHAR(36) NOT NULL COMMENT '会议唯一ID',
    title VARCHAR(100) NOT NULL COMMENT '会议名称',
    type VARCHAR(20) NOT NULL COMMENT '类型: group=组会, internal=内部集会, exchange=交流预约',
    start_at DATETIME NOT NULL COMMENT '开始时间',
    end_at DATETIME NOT NULL COMMENT '结束时间',
    venue VARCHAR(200) NOT NULL COMMENT '地点或线上链接',
    agenda TEXT NOT NULL COMMENT '议题',
    department VARCHAR(30) NOT NULL COMMENT '归属部门: WeRun / IcePhone',
    organizer_id VARCHAR(36) NOT NULL COMMENT '组织者用户ID',
    organizer_name VARCHAR(50) NOT NULL COMMENT '组织者姓名快照',
    revision INT NOT NULL DEFAULT 1 COMMENT '改期次数+1，>1 表示已改期',
    canceled BOOLEAN NOT NULL DEFAULT FALSE COMMENT '是否已取消',
    cancel_reason VARCHAR(500) NULL COMMENT '取消原因',
    output_content TEXT NULL COMMENT '会后产出正文',
    output_minutes TEXT NULL COMMENT '纪要',
    output_actions TEXT NULL COMMENT '行动项',
    output_submitted_by VARCHAR(36) NULL COMMENT '产出提交人',
    output_submitted_at DATETIME NULL COMMENT '产出归档时间',
    create_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    update_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '更新时间',
    PRIMARY KEY (id),
    KEY idx_meeting_department (department, start_at),
    KEY idx_meeting_organizer (organizer_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='会议主表';

CREATE TABLE IF NOT EXISTS meeting_invitee (
    id VARCHAR(36) NOT NULL COMMENT '受邀记录ID',
    meeting_id VARCHAR(36) NOT NULL COMMENT '会议ID',
    user_id VARCHAR(36) NOT NULL COMMENT '受邀用户ID',
    name VARCHAR(50) NOT NULL COMMENT '姓名快照',
    department VARCHAR(30) NOT NULL COMMENT '部门快照',
    response VARCHAR(20) NOT NULL DEFAULT 'invited' COMMENT '响应: invited=待回应, accepted=已接受, leave=已请假',
    leave_reason VARCHAR(500) NULL COMMENT '请假原因',
    invite_version INT NOT NULL DEFAULT 1 COMMENT '邀请版本，改期后 +1 需重新确认',
    signed_at DATETIME NULL COMMENT '签到时间',
    makeup_reason VARCHAR(500) NULL COMMENT '补签申请原因',
    makeup_state VARCHAR(20) NULL COMMENT '补签状态: pending / approved / rejected',
    makeup_requested_at DATETIME NULL COMMENT '补签申请时间',
    makeup_decided_by VARCHAR(36) NULL COMMENT '补签审批人',
    makeup_decision_reason VARCHAR(500) NULL COMMENT '补签审批意见',
    makeup_decided_at DATETIME NULL COMMENT '补签审批时间',
    create_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    update_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '更新时间',
    PRIMARY KEY (id),
    UNIQUE KEY uk_meeting_invitee (meeting_id, user_id),
    KEY idx_meeting_invitee_user (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='会议受邀明细表';

CREATE TABLE IF NOT EXISTS meeting_log (
    id VARCHAR(36) NOT NULL COMMENT '记录ID',
    meeting_id VARCHAR(36) NOT NULL COMMENT '会议ID',
    label VARCHAR(50) NOT NULL COMMENT '动作名称，如 发出会议邀请 / 会议签到',
    detail VARCHAR(500) NULL COMMENT '补充说明',
    actor_id VARCHAR(36) NULL COMMENT '操作人用户ID',
    actor_name VARCHAR(50) NULL COMMENT '操作人姓名快照',
    create_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发生时间',
    PRIMARY KEY (id),
    KEY idx_meeting_log_meeting (meeting_id, create_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='会议变更记录表';

-- ========================================================
-- 演示数据：三场会议（进行中 / 未开始 / 已结束），时间相对当前时刻生成
-- ========================================================
INSERT INTO meeting (id, title, type, start_at, end_at, venue, agenda, department, organizer_id, organizer_name, revision, canceled)
VALUES
('mt_1', '移动端接口对齐会', 'internal',
 TIMESTAMPADD(MINUTE, -30, CURRENT_TIMESTAMP), TIMESTAMPADD(MINUTE, 30, CURRENT_TIMESTAMP),
 '实验楼 B402', '对齐 App 列表、详情与接口字段的命名和空值处理。', 'WeRun', 'u_student_1', '李云泽', 1, FALSE),
('mt_2', '研发部第 12 次组会', 'group',
 TIMESTAMPADD(DAY, 1, CURRENT_TIMESTAMP), TIMESTAMPADD(HOUR, 25, CURRENT_TIMESTAMP),
 '实验楼 B402', '各成员同步联调进度，确认本周阻塞和会后行动项。', 'WeRun', 'u_student_1', '李云泽', 1, FALSE),
('mt_3', '实验台校准交流', 'exchange',
 TIMESTAMPADD(MINUTE, -1380, CURRENT_TIMESTAMP), TIMESTAMPADD(MINUTE, -1320, CURRENT_TIMESTAMP),
 '实验楼 A207', '交流台面校准流程与记录模板。', 'IcePhone', 'u_student_3', '陈皓宇', 1, FALSE);

INSERT INTO meeting_invitee (id, meeting_id, user_id, name, department, response, invite_version, signed_at)
VALUES
('mi_1', 'mt_1', 'u_student_1', '李云泽', 'WeRun', 'accepted', 1, TIMESTAMPADD(MINUTE, -20, CURRENT_TIMESTAMP)),
('mi_2', 'mt_1', 'u_student_2', '苏晓月', 'WeRun', 'accepted', 1, NULL),
('mi_3', 'mt_1', 'u_student_3', '陈皓宇', 'IcePhone', 'accepted', 1, NULL),
('mi_4', 'mt_2', 'u_student_2', '苏晓月', 'WeRun', 'invited', 1, NULL),
('mi_5', 'mt_2', 'u_student_3', '陈皓宇', 'IcePhone', 'invited', 1, NULL),
('mi_6', 'mt_3', 'u_student_4', '林嘉怡', 'IcePhone', 'accepted', 1, NULL);

INSERT INTO meeting_log (id, meeting_id, label, detail, actor_id, actor_name, create_time)
VALUES
('ml_1', 'mt_1', '发出会议邀请', '3 位受邀成员', 'u_student_1', '李云泽', TIMESTAMPADD(MINUTE, -45, CURRENT_TIMESTAMP)),
('ml_2', 'mt_1', '会议签到', NULL, 'u_student_1', '李云泽', TIMESTAMPADD(MINUTE, -20, CURRENT_TIMESTAMP)),
('ml_3', 'mt_2', '发出会议邀请', '2 位受邀成员', 'u_student_1', '李云泽', TIMESTAMPADD(MINUTE, -120, CURRENT_TIMESTAMP)),
('ml_4', 'mt_3', '发出会议邀请', '1 位受邀成员', 'u_student_3', '陈皓宇', TIMESTAMPADD(DAY, -2, CURRENT_TIMESTAMP));
