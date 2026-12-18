ALTER TABLE sys_user ADD COLUMN is_department_lead BOOLEAN NOT NULL DEFAULT FALSE;
ALTER TABLE sys_user MODIFY COLUMN sub_department VARCHAR(30) NULL COMMENT '历史二级方向，仅用于旧客户端兼容';

ALTER TABLE sys_user ADD CONSTRAINT chk_sys_user_department_lead CHECK (
    is_department_lead = FALSE OR (role = 'STUDENT' AND organization IS NOT NULL AND organization IN ('IcePhone', 'WeRun'))
);

CREATE TABLE registration_invite (
    token_hash CHAR(64) NOT NULL PRIMARY KEY,
    grant_type VARCHAR(20) NOT NULL,
    organization VARCHAR(30) NULL,
    expires_at BIGINT NOT NULL,
    redeemed_at BIGINT NULL,
    redeemed_by VARCHAR(36) NULL,
    CONSTRAINT chk_registration_invite_scope CHECK (
        (grant_type = 'DEPARTMENT_LEAD' AND organization IS NOT NULL AND organization IN ('IcePhone', 'WeRun'))
        OR (grant_type = 'TEACHER' AND organization IS NULL)
    )
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;
