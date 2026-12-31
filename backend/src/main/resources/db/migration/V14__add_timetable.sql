-- ========================================================
-- 个人课表与成员空闲时间表（学生及部门负责人可维护个人课表，全员可查看空闲人数汇总）
-- 说明：为避免与尚未合并的 V13 分支冲突，迁移版本号使用 V14。
-- ========================================================

CREATE TABLE IF NOT EXISTS timetable_course (
    id VARCHAR(36) NOT NULL PRIMARY KEY,
    user_id VARCHAR(36) NOT NULL,
    academic_year VARCHAR(16) NOT NULL,
    course_name VARCHAR(40) NOT NULL,
    day_of_week VARCHAR(8) NOT NULL,
    slot_code VARCHAR(8) NOT NULL,
    weeks VARCHAR(120) NOT NULL,
    place VARCHAR(40) NULL,
    create_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    update_time DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

CREATE INDEX idx_timetable_user_year ON timetable_course(user_id, academic_year);
CREATE INDEX idx_timetable_year ON timetable_course(academic_year);

-- 脱敏演示课程数据（2026-2027 学年）
-- u_student_4 故意不录入 2026-2027 课表，便于体验「待确认」汇总口径。
INSERT INTO timetable_course (id, user_id, academic_year, course_name, day_of_week, slot_code, weeks, place)
VALUES
('tt_1', 'u_student_1', '2026-2027', '程序设计', '周一', '1-2', '1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16', '教学楼 A302'),
('tt_2', 'u_student_1', '2026-2027', '数据结构', '周三', '5-6', '10,11,12,13,14,15,16,17,18,19,20', '实验楼 B402'),
('tt_3', 'u_student_1', '2026-2027', '创新实践', '周五', '9-10', '11,12,13,14,15,16,17,18', '创新中心 201'),
('tt_4', 'u_student_2', '2026-2027', '软件测试', '周一', '1-2', '1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16', '教学楼 A204'),
('tt_5', 'u_student_2', '2026-2027', '技术写作', '周二', '5-6', '1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18', '教学楼 B205'),
('tt_6', 'u_student_3', '2026-2027', '移动应用开发', '周一', '1-2', '1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16', '实验楼 A207'),
('tt_7', 'u_student_3', '2026-2027', '数据分析', '周四', '7-8', '1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16', '教学楼 A306'),
('tt_8', 'u_student_5', '2026-2027', '实验设计', '周一', '1-2', '1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16', NULL),
('tt_9', 'u_student_5', '2026-2027', '组织管理', '周四', '5-6', '1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20', NULL);
