-- 扩展会议域原因/日志说明列长度，对齐 V0.4 TXT-02（1500 个 UTF-16 单元）
ALTER TABLE meeting MODIFY COLUMN cancel_reason TEXT NULL;
ALTER TABLE meeting_invitee MODIFY COLUMN leave_reason TEXT NULL;
ALTER TABLE meeting_invitee MODIFY COLUMN makeup_reason TEXT NULL;
ALTER TABLE meeting_invitee MODIFY COLUMN makeup_decision_reason TEXT NULL;
ALTER TABLE meeting_log MODIFY COLUMN detail TEXT NULL;
