-- ========================================================
-- IcePhone / WeRun Studio 组织成员管理系统
-- Flyway V1 全量基线脚本 (建表结构 + 初始脱敏演示数据)
-- 严禁修改已提交的 V1 基线脚本；后续所有改库需求请新建 V2__xxx.sql 等增量脚本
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

-- ========================================================
-- 初始演示成员数据 (全部为虚构脱敏数据，初始统一密码: 123456)
-- ========================================================
INSERT INTO sys_user (id, phone, password, name, gender, role, organization, sub_department, student_or_teacher_id, email, bio)
VALUES
('u_student_1', '13800000001', '$2a$10$sRjV2Y2bIJt0t5F3K8qtfOc5Cq/EF0LDq3Ejxm2zzSawyjCuIkdOS', '李云泽', 1, 'STUDENT', 'WeRun', '前端', '20230101', 'liyunze@hit.edu.cn', 'WeRun Studio 前端负责人 | 沉迷 Flutter 架构设计'),
('u_student_2', '13800000002', '$2a$10$sRjV2Y2bIJt0t5F3K8qtfOc5Cq/EF0LDq3Ejxm2zzSawyjCuIkdOS', '苏晓月', 2, 'STUDENT', 'WeRun', '后端', '20230102', 'suxiaoyue@hit.edu.cn', '专注于高并发与分布式微服务架构设计'),
('u_student_3', '13800000003', '$2a$10$sRjV2Y2bIJt0t5F3K8qtfOc5Cq/EF0LDq3Ejxm2zzSawyjCuIkdOS', '陈皓宇', 1, 'STUDENT', 'IcePhone', '移动端', '20230205', 'chenhaoyu@hit.edu.cn', 'IcePhone 移动端负责人 | iOS & Android 极客'),
('u_student_4', '13800000004', '$2a$10$sRjV2Y2bIJt0t5F3K8qtfOc5Cq/EF0LDq3Ejxm2zzSawyjCuIkdOS', '林嘉怡', 2, 'STUDENT', 'IcePhone', '小程序端', '20230312', 'linjiayi@hit.edu.cn', '跨端小程序探索者 | 全栈代码设计爱好者'),
('u_teacher_1', '13900000001', '$2a$10$sRjV2Y2bIJt0t5F3K8qtfOc5Cq/EF0LDq3Ejxm2zzSawyjCuIkdOS', '周明辉', 1, 'TEACHER', NULL, '教师', 'T10086', 'zhoumh@hit.edu.cn', 'WeRun Studio 指导教师 | 负责产学研项目管理与学术评定'),
('u_teacher_2', '13900000002', '$2a$10$sRjV2Y2bIJt0t5F3K8qtfOc5Cq/EF0LDq3Ejxm2zzSawyjCuIkdOS', '王振', 1, 'TEACHER', NULL, '教师', 'T10087', 'wangzhen@hit.edu.cn', 'IcePhone 指导教师 | 负责移动互联实验室及工程实训');

-- 初始演示聊天消息
INSERT INTO im_message (id, client_msg_id, sender_id, receiver_id, msg_type, content, file_name, file_size, is_read, create_time)
VALUES
('msg_1', 'c_1', 'u_student_1', 'u_teacher_1', 'TEXT', '周老师您好，移动端 MVVM 架构方案已经升级完成，支持实时消息流与分类联系人。', NULL, NULL, 1, '2026-10-13 17:15:00'),
('msg_2', 'c_2', 'u_teacher_1', 'u_student_1', 'TEXT', '很好！云泽，消息页面的最近会话与联系人置顶分栏一定要清晰解耦。', NULL, NULL, 1, '2026-10-13 17:22:00'),
('msg_3', 'c_3', 'u_student_1', 'u_teacher_1', 'FILE', '/api/chat/files/IcePhone架构演进与需求规范.pdf', 'IcePhone架构演进与需求规范.pdf', 2450000, 1, '2026-10-13 17:40:00'),
('msg_4', 'c_4', 'u_teacher_1', 'u_student_1', 'TEXT', '收到，数据看板里的系部分类也需要同步更新为 WeRun 与 IcePhone 体系。', NULL, NULL, 0, '2026-10-13 17:55:00'),
('msg_5', 'c_5', 'u_student_2', 'u_student_1', 'TEXT', '云泽，后端微服务 API 规范已经梳理完成，包含登录注册与联系人数据接口。', NULL, NULL, 1, '2026-10-13 16:50:00'),
('msg_6', 'c_6', 'u_student_1', 'u_student_2', 'TEXT', '收到晓月，前端已完成响应式模型对接，联调测试非常顺畅！', NULL, NULL, 1, '2026-10-13 17:00:00');

-- 初始演示会话汇总
INSERT INTO im_conversation (id, user_id, peer_id, last_msg_id, last_msg_content, last_msg_type, last_msg_time, unread_count, update_time)
VALUES
('conv_u_student_1_u_teacher_1', 'u_student_1', 'u_teacher_1', 'msg_4', '收到，数据看板里的系部分类也需要同步更新为 WeRun 与 IcePhone 体系。', 'TEXT', '2026-10-13 17:55:00', 1, '2026-10-13 17:55:00'),
('conv_u_teacher_1_u_student_1', 'u_teacher_1', 'u_student_1', 'msg_4', '收到，数据看板里的系部分类也需要同步更新为 WeRun 与 IcePhone 体系。', 'TEXT', '2026-10-13 17:55:00', 0, '2026-10-13 17:55:00'),
('conv_u_student_1_u_student_2', 'u_student_1', 'u_student_2', 'msg_6', '收到晓月，前端已完成响应式模型对接，联调测试非常顺畅！', 'TEXT', '2026-10-13 17:00:00', 0, '2026-10-13 17:00:00'),
('conv_u_student_2_u_student_1', 'u_student_2', 'u_student_1', 'msg_6', '收到晓月，前端已完成响应式模型对接，联调测试非常顺畅！', 'TEXT', '2026-10-13 17:00:00', 0, '2026-10-13 17:00:00');

-- 初始组织动态数据
INSERT INTO feed_post (id, author_id, content, images_json, like_count, comment_count, create_time)
VALUES
('post_1', 'u_student_1', '【WeRun Studio 进展】全新登录注册与即时通讯模块上线，严格遵守头像规范与双栏联系人架构！🚀', '["https://images.unsplash.com/photo-1555066931-4365d14bab8c?auto=format&fit=crop&w=600&q=80","https://images.unsplash.com/photo-1551288049-bebda4e38f71?auto=format&fit=crop&w=600&q=80"]', 16, 2, '2026-10-18 14:00:00'),
('post_2', 'u_student_2', '【WeRun 后端组】高并发 WebSocket 网关压测结果出炉，单节点稳定支撑 10k 并发长连接，无内存抖动。💪', '["https://images.unsplash.com/photo-1517694712202-14dd9538aa97?auto=format&fit=crop&w=600&q=80"]', 28, 1, '2026-10-18 11:00:00'),
('post_3', 'u_student_3', '【IcePhone 移动端】原生端与跨端引擎混编调优完毕，启动首屏时间从 820ms 降低至 340ms！', '[]', 9, 0, '2026-10-17 13:00:00'),
('post_4', 'u_student_4', '【IcePhone 小程序端】多端代码同构框架方案落地，微信/支付宝双端样式与能力保持 100% 一致。', '[]', 14, 0, '2026-10-16 10:00:00');

-- 初始点赞数据
INSERT INTO feed_post_like (id, post_id, user_id, create_time)
VALUES
('like_1', 'post_1', 'u_student_1', '2026-10-18 14:10:00'),
('like_2', 'post_4', 'u_student_1', '2026-10-16 11:00:00');

-- 初始动态评论数据
INSERT INTO feed_comment (id, post_id, author_id, content, parent_id, create_time)
VALUES
('cmt_1', 'post_1', 'u_teacher_1', '架构解耦清晰，没有冗余的花哨动画，符合学术组织质感，继续保持！', NULL, '2026-10-18 14:20:00'),
('cmt_2', 'post_1', 'u_student_2', '界面很清爽，即时通讯模块反应灵敏！', NULL, '2026-10-18 14:40:00');
