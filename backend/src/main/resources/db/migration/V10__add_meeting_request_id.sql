-- 会议创建幂等键：同一组织者用同一 requestId 重复提交只落一场会议
ALTER TABLE meeting ADD COLUMN request_id VARCHAR(64);

CREATE UNIQUE INDEX uk_meeting_request ON meeting (organizer_id, request_id);
