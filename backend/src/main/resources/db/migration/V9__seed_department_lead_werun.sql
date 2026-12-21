-- ========================================================
-- 角色调整：李云泽回到普通学生（演示学生视角），
-- 新增 WeRun 部门负责人周知远（13800000005）
-- ========================================================

UPDATE sys_user SET is_department_lead = FALSE WHERE id = 'u_student_1';

INSERT INTO sys_user
(id, phone, password, name, gender, role, organization, sub_department,
 student_or_teacher_id, email, bio, is_department_lead)
VALUES
('u_student_5', '13800000005', '$2a$10$sRjV2Y2bIJt0t5F3K8qtfOc5Cq/EF0LDq3Ejxm2zzSawyjCuIkdOS',
 '周知远', 1, 'STUDENT', 'WeRun', '后端', '20230105', 'zhouzhiyuan@hit.edu.cn',
 '负责 WeRun 后端与部门会议组织', TRUE);
