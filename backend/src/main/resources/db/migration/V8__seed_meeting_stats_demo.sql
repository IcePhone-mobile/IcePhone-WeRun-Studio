-- ========================================================
-- 会议统计演示数据：让 WeRun 有可下钻的已结束会议与一场已取消会议
-- 口径验证点：已归档产出计入、请假不计应到、取消不计场次
-- ========================================================

INSERT INTO meeting
(id, title, type, start_at, end_at, venue, agenda, department, organizer_id, organizer_name,
 revision, canceled, cancel_reason, output_content, output_minutes, output_actions,
 output_submitted_by, output_submitted_at)
VALUES
('mt_4', '研发部第 11 次组会', 'group',
 TIMESTAMPADD(DAY, -7, CURRENT_TIMESTAMP), TIMESTAMPADD(HOUR, -167, CURRENT_TIMESTAMP),
 '实验楼 B402', '同步各模块进度，确认联调与上线节奏。', 'WeRun', 'u_student_1', '李云泽',
 1, FALSE, NULL,
 '本周完成登录双 Token 改造与会议列表接口联调，下周进入签到与补签流程验收。',
 '1. 双 Token 刷新已合并；2. 会议域接口对齐完成。',
 '会后补齐统计口径文档。', 'u_student_1', TIMESTAMPADD(HOUR, -167, CURRENT_TIMESTAMP)),
('mt_5', '临时安全培训', 'internal',
 TIMESTAMPADD(DAY, -3, CURRENT_TIMESTAMP), TIMESTAMPADD(HOUR, -71, CURRENT_TIMESTAMP),
 '实验楼 A101', '实验室安全操作培训。', 'WeRun', 'u_student_1', '李云泽',
 1, TRUE, '与课程时间冲突，改由线上材料自学。',
 NULL, NULL, NULL, NULL, NULL);

INSERT INTO meeting_invitee
(id, meeting_id, user_id, name, department, response, invite_version, signed_at)
VALUES
('mi_7', 'mt_4', 'u_student_1', '李云泽', 'WeRun', 'accepted', 1, TIMESTAMPADD(DAY, -7, CURRENT_TIMESTAMP)),
('mi_8', 'mt_4', 'u_student_2', '苏晓月', 'WeRun', 'accepted', 1, TIMESTAMPADD(DAY, -7, CURRENT_TIMESTAMP)),
('mi_9', 'mt_4', 'u_student_3', '陈皓宇', 'WeRun', 'leave', 1, NULL),
('mi_10', 'mt_5', 'u_student_2', '苏晓月', 'WeRun', 'invited', 1, NULL);

INSERT INTO meeting_log (id, meeting_id, label, detail, actor_id, actor_name, create_time)
VALUES
('ml_5', 'mt_4', '发出会议邀请', '3 位受邀成员', 'u_student_1', '李云泽', TIMESTAMPADD(DAY, -9, CURRENT_TIMESTAMP)),
('ml_6', 'mt_4', '提交周报', '研发部第 11 次组会', 'u_student_1', '李云泽', TIMESTAMPADD(HOUR, -167, CURRENT_TIMESTAMP)),
('ml_7', 'mt_5', '发出会议邀请', '1 位受邀成员', 'u_student_1', '李云泽', TIMESTAMPADD(DAY, -4, CURRENT_TIMESTAMP)),
('ml_8', 'mt_5', '取消会议', '与课程时间冲突，改由线上材料自学。', 'u_student_1', '李云泽', TIMESTAMPADD(DAY, -4, CURRENT_TIMESTAMP));

INSERT INTO notification_event
(id, event_type, object_type, object_id, object_version, recipient_id, template_key, status, create_time)
VALUES
('ne_mi_7', 'MEETING_INVITED', 'MEETING', 'mt_4', 1, 'u_student_1', 'MEETING_INVITED', 'read', TIMESTAMPADD(DAY, -9, CURRENT_TIMESTAMP)),
('ne_mi_8', 'MEETING_INVITED', 'MEETING', 'mt_4', 1, 'u_student_2', 'MEETING_INVITED', 'read', TIMESTAMPADD(DAY, -9, CURRENT_TIMESTAMP)),
('ne_mi_9', 'MEETING_INVITED', 'MEETING', 'mt_4', 1, 'u_student_3', 'MEETING_INVITED', 'read', TIMESTAMPADD(DAY, -9, CURRENT_TIMESTAMP));
