-- ========================================================
-- V12: 单聊 IM 核心底座升级
-- 1. 新增 im_chat_pair 作为单聊关系主键与串行递增 seq 发号表
-- 2. im_message 补充 pair_key / seq / recalled 与双唯一索引
-- 3. im_conversation 补充水位字段与单向清空标记，消除长文本截断
-- ========================================================

CREATE TABLE IF NOT EXISTS im_chat_pair (
    pair_key VARCHAR(80) NOT NULL,
    user_a VARCHAR(36) NOT NULL,
    user_b VARCHAR(36) NOT NULL,
    last_seq BIGINT NOT NULL DEFAULT 0,
    updated_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (pair_key)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

ALTER TABLE im_message ADD COLUMN pair_key VARCHAR(80) NOT NULL DEFAULT '';
ALTER TABLE im_message ADD COLUMN seq BIGINT NOT NULL DEFAULT 0;
ALTER TABLE im_message ADD COLUMN recalled TINYINT NOT NULL DEFAULT 0;

ALTER TABLE im_conversation ADD COLUMN pair_key VARCHAR(80) NOT NULL DEFAULT '';
ALTER TABLE im_conversation ADD COLUMN last_msg_seq BIGINT NOT NULL DEFAULT 0;
ALTER TABLE im_conversation ADD COLUMN last_read_seq BIGINT NOT NULL DEFAULT 0;
ALTER TABLE im_conversation ADD COLUMN peer_read_seq BIGINT NOT NULL DEFAULT 0;
ALTER TABLE im_conversation ADD COLUMN cleared_seq BIGINT NOT NULL DEFAULT 0;
ALTER TABLE im_conversation ADD COLUMN hidden TINYINT NOT NULL DEFAULT 0;

UPDATE im_message
SET pair_key = CASE
    WHEN sender_id <= receiver_id THEN CONCAT(sender_id, ':', receiver_id)
    ELSE CONCAT(receiver_id, ':', sender_id)
END
WHERE pair_key = '';

-- 通过窗口函数回填每对单聊内严格递增的 seq（兼容 MySQL 8.4 与 H2 2.2）
UPDATE im_message m
SET seq = (
    SELECT ranked.rn
    FROM (
        SELECT id,
               ROW_NUMBER() OVER (PARTITION BY pair_key ORDER BY create_time ASC, id ASC) AS rn
        FROM im_message
    ) ranked
    WHERE ranked.id = m.id
)
WHERE seq = 0;

INSERT INTO im_chat_pair (pair_key, user_a, user_b, last_seq, updated_at)
SELECT
    pair_key,
    MIN(CASE WHEN sender_id <= receiver_id THEN sender_id ELSE receiver_id END),
    MAX(CASE WHEN sender_id <= receiver_id THEN receiver_id ELSE sender_id END),
    MAX(seq),
    MAX(create_time)
FROM im_message
WHERE pair_key <> ''
GROUP BY pair_key;

UPDATE im_conversation
SET pair_key = CASE
    WHEN user_id <= peer_id THEN CONCAT(user_id, ':', peer_id)
    ELSE CONCAT(peer_id, ':', user_id)
END
WHERE pair_key = '';

UPDATE im_conversation c
SET last_msg_seq = COALESCE(
        (SELECT p.last_seq FROM im_chat_pair p WHERE p.pair_key = c.pair_key),
        0
    ),
    last_read_seq = CASE
        WHEN COALESCE(c.unread_count, 0) = 0 THEN COALESCE(
            (SELECT p.last_seq FROM im_chat_pair p WHERE p.pair_key = c.pair_key),
            0
        )
        ELSE COALESCE(
            (SELECT MAX(m.seq)
             FROM im_message m
             WHERE m.pair_key = c.pair_key
               AND m.receiver_id = c.user_id
               AND m.is_read = 1),
            0
        )
    END,
    peer_read_seq = COALESCE(
        (SELECT MAX(m.seq)
         FROM im_message m
         WHERE m.pair_key = c.pair_key
           AND m.sender_id = c.user_id
           AND m.is_read = 1),
        0
    );

-- 若存量演示数据存在未读，保证 unread_count 与水位一致
UPDATE im_conversation
SET unread_count = CASE
    WHEN last_msg_seq > last_read_seq THEN
        COALESCE(
            (SELECT COUNT(*)
             FROM im_message m
             WHERE m.pair_key = im_conversation.pair_key
               AND m.receiver_id = im_conversation.user_id
               AND m.seq > im_conversation.last_read_seq),
            0
        )
    ELSE 0
END;

CREATE UNIQUE INDEX uk_msg_pair_seq ON im_message(pair_key, seq);
CREATE UNIQUE INDEX uk_msg_sender_client ON im_message(sender_id, client_msg_id);
CREATE INDEX idx_conv_pair_user ON im_conversation(pair_key, user_id);
