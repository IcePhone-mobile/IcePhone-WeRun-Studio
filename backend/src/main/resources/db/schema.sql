-- ========================================================
-- IcePhone / WeRun Studio 组织成员管理系统
-- 核心数据库模式定义 (DDL)
-- ========================================================

CREATE TABLE IF NOT EXISTS sys_user (
    id VARCHAR(36) NOT NULL COMMENT '用户唯一标识 (UUID)',
    phone VARCHAR(20) NOT NULL COMMENT '11位手机号 (登录主账号)',
    password VARCHAR(100) NOT NULL COMMENT 'BCrypt 加密密码',
    name VARCHAR(50) NOT NULL COMMENT '真实姓名',
    gender TINYINT NOT NULL COMMENT '性别: 1=男, 2=女',
    role VARCHAR(20) NOT NULL COMMENT '角色: STUDENT=学生, TEACHER=教师',
    organization VARCHAR(30) NULL COMMENT '一级组织部门: WeRun / IcePhone (教师为 NULL)',
    sub_department VARCHAR(30) NOT NULL COMMENT '二级技术方向: 前端 / 后端 / 移动端 / 小程序端 / 教师',
    student_or_teacher_id VARCHAR(30) NULL COMMENT '学号或工号',
    email VARCHAR(100) NULL COMMENT '选填联系邮箱',
    bio VARCHAR(500) NULL COMMENT '个性签名与个人简介',
    create_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
    update_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    PRIMARY KEY (id),
    UNIQUE KEY uk_sys_user_phone (phone)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='系统用户表';

CREATE TABLE IF NOT EXISTS im_message (
    id VARCHAR(36) NOT NULL COMMENT '消息唯一ID (UUID)',
    client_msg_id VARCHAR(64) NOT NULL COMMENT '客户端防重ID',
    sender_id VARCHAR(36) NOT NULL COMMENT '发送方用户ID',
    receiver_id VARCHAR(36) NOT NULL COMMENT '接收方用户ID',
    msg_type VARCHAR(20) NOT NULL DEFAULT 'TEXT' COMMENT '类型: TEXT, IMAGE, FILE',
    content TEXT NOT NULL COMMENT '文本内容或文件URL',
    file_name VARCHAR(255) NULL COMMENT '文件名称 (FILE类型)',
    file_size BIGINT NULL COMMENT '文件字节大小',
    is_read TINYINT NOT NULL DEFAULT 0 COMMENT '是否已读: 0=未读, 1=已读',
    create_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发送时间',
    PRIMARY KEY (id),
    KEY idx_msg_sender_recv (sender_id, receiver_id),
    KEY idx_msg_recv_read (receiver_id, is_read),
    KEY idx_msg_client (client_msg_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='IM聊天消息明细表';

CREATE TABLE IF NOT EXISTS im_conversation (
    id VARCHAR(75) NOT NULL COMMENT '会话ID: conv_{userId}_{peerId}',
    user_id VARCHAR(36) NOT NULL COMMENT '归属用户ID',
    peer_id VARCHAR(36) NOT NULL COMMENT '聊天对象用户ID',
    last_msg_id VARCHAR(36) NULL COMMENT '最新消息ID',
    last_msg_content VARCHAR(500) NULL COMMENT '最新消息摘要',
    last_msg_type VARCHAR(20) NULL COMMENT '最新消息类型',
    last_msg_time DATETIME NULL COMMENT '最新消息时间',
    unread_count INT NOT NULL DEFAULT 0 COMMENT '未读消息计数',
    update_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    PRIMARY KEY (id),
    KEY idx_conv_user_update (user_id, update_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='IM单聊会话汇总表';

CREATE TABLE IF NOT EXISTS feed_post (
    id VARCHAR(36) NOT NULL COMMENT '动态唯一ID (UUID)',
    author_id VARCHAR(36) NOT NULL COMMENT '发布者用户ID',
    content TEXT NOT NULL COMMENT '动态文字内容',
    images_json TEXT NULL COMMENT '图片URL列表 (JSON 数组格式)',
    like_count INT NOT NULL DEFAULT 0 COMMENT '点赞数统计',
    comment_count INT NOT NULL DEFAULT 0 COMMENT '评论数统计',
    create_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '发布时间',
    update_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
    PRIMARY KEY (id),
    KEY idx_feed_post_author (author_id),
    KEY idx_feed_post_create (create_time)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='组织动态表';

CREATE TABLE IF NOT EXISTS feed_post_like (
    id VARCHAR(36) NOT NULL COMMENT '点赞主键ID (UUID)',
    post_id VARCHAR(36) NOT NULL COMMENT '动态ID',
    user_id VARCHAR(36) NOT NULL COMMENT '点赞用户ID',
    create_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '点赞时间',
    PRIMARY KEY (id),
    UNIQUE KEY uk_feed_like (post_id, user_id),
    KEY idx_feed_like_user (user_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='动态点赞明细表';

CREATE TABLE IF NOT EXISTS feed_comment (
    id VARCHAR(36) NOT NULL COMMENT '评论主键ID (UUID)',
    post_id VARCHAR(36) NOT NULL COMMENT '动态ID',
    author_id VARCHAR(36) NOT NULL COMMENT '评论者用户ID',
    content VARCHAR(1000) NOT NULL COMMENT '评论文本内容',
    parent_id VARCHAR(36) NULL COMMENT '父级评论ID (多级回复)',
    create_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '评论时间',
    PRIMARY KEY (id),
    KEY idx_feed_comment_post (post_id, create_time),
    KEY idx_feed_comment_author (author_id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci COMMENT='动态评论表';

