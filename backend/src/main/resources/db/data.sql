-- ========================================================
-- IcePhone / WeRun Studio 组织成员管理系统
-- 初始演示成员数据 (与移动端 Mock 数据完全对齐)
-- 初始统一密码: 123456
-- ========================================================

INSERT INTO sys_user (id, phone, password, name, gender, role, organization, sub_department, student_or_teacher_id, email, bio)
VALUES
('u_student_1', '13800000001', '$2a$10$sRjV2Y2bIJt0t5F3K8qtfOc5Cq/EF0LDq3Ejxm2zzSawyjCuIkdOS', '李云泽', 1, 'STUDENT', 'WeRun', '前端', '20230101', 'liyunze@hit.edu.cn', 'WeRun Studio 前端负责人 | 沉迷 Flutter 架构设计'),
('u_student_2', '13800000002', '$2a$10$sRjV2Y2bIJt0t5F3K8qtfOc5Cq/EF0LDq3Ejxm2zzSawyjCuIkdOS', '苏晓月', 2, 'STUDENT', 'WeRun', '后端', '20230102', 'suxiaoyue@hit.edu.cn', '专注于高并发与分布式微服务架构设计'),
('u_student_3', '13800000003', '$2a$10$sRjV2Y2bIJt0t5F3K8qtfOc5Cq/EF0LDq3Ejxm2zzSawyjCuIkdOS', '陈皓宇', 1, 'STUDENT', 'IcePhone', '移动端', '20230205', 'chenhaoyu@hit.edu.cn', 'IcePhone 移动端负责人 | iOS & Android 极客'),
('u_student_4', '13800000004', '$2a$10$sRjV2Y2bIJt0t5F3K8qtfOc5Cq/EF0LDq3Ejxm2zzSawyjCuIkdOS', '林嘉怡', 2, 'STUDENT', 'IcePhone', '小程序端', '20230312', 'linjiayi@hit.edu.cn', '跨端小程序探索者 | 全栈代码设计爱好者'),
('u_teacher_1', '13900000001', '$2a$10$sRjV2Y2bIJt0t5F3K8qtfOc5Cq/EF0LDq3Ejxm2zzSawyjCuIkdOS', '周明辉', 1, 'TEACHER', NULL, '教师', 'T10086', 'zhoumh@hit.edu.cn', 'WeRun Studio 指导教师 | 负责产学研项目管理与学术评定'),
('u_teacher_2', '13900000002', '$2a$10$sRjV2Y2bIJt0t5F3K8qtfOc5Cq/EF0LDq3Ejxm2zzSawyjCuIkdOS', '王振', 1, 'TEACHER', NULL, '教师', 'T10087', 'wangzhen@hit.edu.cn', 'IcePhone 指导教师 | 负责移动互联实验室及工程实训')
ON DUPLICATE KEY UPDATE name=VALUES(name);

-- 初始演示聊天消息
INSERT INTO im_message (id, client_msg_id, sender_id, receiver_id, msg_type, content, file_name, file_size, is_read, create_time)
VALUES
('msg_1', 'c_1', 'u_student_1', 'u_teacher_1', 'TEXT', '周老师您好，移动端 MVVM 架构方案已经升级完成，支持实时消息流与分类联系人。', NULL, NULL, 1, '2026-10-13 17:15:00'),
('msg_2', 'c_2', 'u_teacher_1', 'u_student_1', 'TEXT', '很好！云泽，消息页面的最近会话与联系人置顶分栏一定要清晰解耦。', NULL, NULL, 1, '2026-10-13 17:22:00'),
('msg_3', 'c_3', 'u_student_1', 'u_teacher_1', 'FILE', '/api/chat/files/IcePhone架构演进与需求规范.pdf', 'IcePhone架构演进与需求规范.pdf', 2450000, 1, '2026-10-13 17:40:00'),
('msg_4', 'c_4', 'u_teacher_1', 'u_student_1', 'TEXT', '收到，数据看板里的系部分类也需要同步更新为 WeRun 与 IcePhone 体系。', NULL, NULL, 0, '2026-10-13 17:55:00'),
('msg_5', 'c_5', 'u_student_2', 'u_student_1', 'TEXT', '云泽，后端微服务 API 规范已经梳理完成，包含登录注册与联系人数据接口。', NULL, NULL, 1, '2026-10-13 16:50:00'),
('msg_6', 'c_6', 'u_student_1', 'u_student_2', 'TEXT', '收到晓月，前端已完成响应式模型对接，联调测试非常顺畅！', NULL, NULL, 1, '2026-10-13 17:00:00')
ON DUPLICATE KEY UPDATE content=VALUES(content);

-- 初始演示会话汇总 (u_student_1 <-> u_teacher_1, u_student_1 <-> u_student_2)
INSERT INTO im_conversation (id, user_id, peer_id, last_msg_id, last_msg_content, last_msg_type, last_msg_time, unread_count, update_time)
VALUES
('conv_u_student_1_u_teacher_1', 'u_student_1', 'u_teacher_1', 'msg_4', '收到，数据看板里的系部分类也需要同步更新为 WeRun 与 IcePhone 体系。', 'TEXT', '2026-10-13 17:55:00', 1, '2026-10-13 17:55:00'),
('conv_u_teacher_1_u_student_1', 'u_teacher_1', 'u_student_1', 'msg_4', '收到，数据看板里的系部分类也需要同步更新为 WeRun 与 IcePhone 体系。', 'TEXT', '2026-10-13 17:55:00', 0, '2026-10-13 17:55:00'),
('conv_u_student_1_u_student_2', 'u_student_1', 'u_student_2', 'msg_6', '收到晓月，前端已完成响应式模型对接，联调测试非常顺畅！', 'TEXT', '2026-10-13 17:00:00', 0, '2026-10-13 17:00:00'),
('conv_u_student_2_u_student_1', 'u_student_2', 'u_student_1', 'msg_6', '收到晓月，前端已完成响应式模型对接，联调测试非常顺畅！', 'TEXT', '2026-10-13 17:00:00', 0, '2026-10-13 17:00:00')
ON DUPLICATE KEY UPDATE last_msg_content=VALUES(last_msg_content);

-- 初始组织动态数据 (对齐移动端 MockData.initialPosts)
INSERT INTO feed_post (id, author_id, content, images_json, like_count, comment_count, create_time)
VALUES
('post_1', 'u_student_1', '【WeRun Studio 进展】全新登录注册与即时通讯模块上线，严格遵守头像规范与双栏联系人架构！🚀', '["https://images.unsplash.com/photo-1555066931-4365d14bab8c?auto=format&fit=crop&w=600&q=80","https://images.unsplash.com/photo-1551288049-bebda4e38f71?auto=format&fit=crop&w=600&q=80"]', 16, 2, '2026-10-18 14:00:00'),
('post_2', 'u_student_2', '【WeRun 后端组】高并发 WebSocket 网关压测结果出炉，单节点稳定支撑 10k 并发长连接，无内存抖动。💪', '["https://images.unsplash.com/photo-1517694712202-14dd9538aa97?auto=format&fit=crop&w=600&q=80"]', 28, 1, '2026-10-18 11:00:00'),
('post_3', 'u_student_3', '【IcePhone 移动端】原生端与跨端引擎混编调优完毕，启动首屏时间从 820ms 降低至 340ms！', '[]', 9, 0, '2026-10-17 13:00:00'),
('post_4', 'u_student_4', '【IcePhone 小程序端】多端代码同构框架方案落地，微信/支付宝双端样式与能力保持 100% 一致。', '[]', 14, 0, '2026-10-16 10:00:00')
ON DUPLICATE KEY UPDATE content=VALUES(content);

-- 初始点赞数据
INSERT INTO feed_post_like (id, post_id, user_id, create_time)
VALUES
('like_1', 'post_1', 'u_student_1', '2026-10-18 14:10:00'),
('like_2', 'post_4', 'u_student_1', '2026-10-16 11:00:00')
ON DUPLICATE KEY UPDATE create_time=VALUES(create_time);

-- 初始动态评论数据
INSERT INTO feed_comment (id, post_id, author_id, content, parent_id, create_time)
VALUES
('cmt_1', 'post_1', 'u_teacher_1', '架构解耦清晰，没有冗余的花哨动画，符合学术组织质感，继续保持！', NULL, '2026-10-18 14:20:00'),
('cmt_2', 'post_1', 'u_student_2', '界面很清爽，即时通讯模块反应灵敏！', NULL, '2026-10-18 14:40:00')
ON DUPLICATE KEY UPDATE content=VALUES(content);

