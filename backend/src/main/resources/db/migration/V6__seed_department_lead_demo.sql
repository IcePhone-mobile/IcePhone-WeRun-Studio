-- 演示环境需要一个部门负责人账号来体验会议管理能力：
-- 将 WeRun 的李云泽标记为部门负责人（幂等，可重复执行）
UPDATE sys_user
SET is_department_lead = TRUE
WHERE id = 'u_student_1'
  AND role = 'STUDENT'
  AND organization = 'WeRun';
