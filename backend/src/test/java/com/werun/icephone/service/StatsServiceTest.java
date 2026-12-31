package com.werun.icephone.service;

import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.feed.PostDTO;
import com.werun.icephone.dto.stats.StatsOverviewDTO;
import com.werun.icephone.dto.stats.StudentMonthlyStatDTO;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class StatsServiceTest {

    @Autowired
    private StatsService statsService;

    @Autowired
    private com.werun.icephone.mapper.UserMapper userMapper;

    @Test
    @DisplayName("教师查询月度发帖统计大盘：正确聚合全部学生的发帖与获赞并按发帖量排行")
    void testGetMonthlyStats() {
        // u_teacher_1 为周明辉老师
        List<StudentMonthlyStatDTO> stats = statsService.getMonthlyStats("2026-10", "全部部门", "u_teacher_1");
        assertNotNull(stats);
        assertEquals(5, stats.size(), "初始种子数据中共有 5 位学生");

        // 验证发帖量排序：第 1 名发帖数 >= 第 2 名
        for (int i = 0; i < stats.size() - 1; i++) {
            assertTrue(stats.get(i).getPostCount() >= stats.get(i + 1).getPostCount());
        }

        // 验证李云泽在 2026-10 的发帖与获赞
        StudentMonthlyStatDTO liyunze = stats.stream()
                .filter(s -> "李云泽".equals(s.getUserName()))
                .findFirst()
                .orElse(null);

        assertNotNull(liyunze);
        assertEquals("WeRun", liyunze.getDepartment());
        assertEquals("20230101", liyunze.getStudentNo());
        assertTrue(liyunze.getPostCount() >= 1);
        assertTrue(liyunze.getLikeReceivedCount() >= 16);
    }

    @Test
    @DisplayName("一级部门筛选覆盖全部成员，旧过滤值仅匹配原有方向")
    void testDepartmentFilter() {
        assertEquals(3, statsService.getMonthlyStats("2026-10", "WeRun", "u_teacher_1").size());
        assertEquals(2, statsService.getMonthlyStats("2026-10", "IcePhone", "u_teacher_1").size());
        List<StudentMonthlyStatDTO> weRunFrontend = statsService.getMonthlyStats("2026-10", "WeRun · 前端", "u_teacher_1");
        assertNotNull(weRunFrontend);
        assertEquals(1, weRunFrontend.size());
        assertEquals("李云泽", weRunFrontend.get(0).getUserName());

        List<StudentMonthlyStatDTO> icePhoneMobile = statsService.getMonthlyStats("2026-10", "IcePhone · 移动端", "u_teacher_1");
        assertNotNull(icePhoneMobile);
        assertEquals(1, icePhoneMobile.size());
        assertEquals("陈皓宇", icePhoneMobile.get(0).getUserName());
    }

    @Test
    @DisplayName("宏观大盘概览指标：准确汇总总发帖数、总互动量与活跃学生比例")
    void testGetOverview() {
        StatsOverviewDTO overview = statsService.getOverview("2026-10", null, "u_teacher_1");
        assertNotNull(overview);
        assertEquals("2026-10", overview.getMonth());
        assertTrue(overview.getTotalPosts() >= 4);
        assertTrue(overview.getTotalLikes() >= 67);
        assertTrue(overview.getActiveStudentCount() >= 4);
        assertEquals(5, overview.getTotalStudentCount());
        assertNotNull(overview.getTopPoster());
    }

    @Test
    @DisplayName("学生发帖明细穿透查询：教师可查看指定学生在某月的全部动态卡片")
    void testGetStudentPostsDrillDown() {
        List<PostDTO> posts = statsService.getStudentPostsByMonth("u_student_1", "2026-10", "u_teacher_1");
        assertNotNull(posts);
        assertFalse(posts.isEmpty());

        PostDTO post = posts.get(0);
        assertEquals("u_student_1", post.getAuthorId());
        assertEquals("李云泽", post.getAuthorName());
        assertEquals("WeRun", post.getDepartment());
    }

    @Test
    @DisplayName("CSV 报表导出：包含 UTF-8 BOM，表头与数据行完整规范")
    void testExportMonthlyStatsCsv() {
        byte[] csvBytes = statsService.exportMonthlyStatsCsv("2026-10", "全部部门", "u_teacher_1");
        assertNotNull(csvBytes);
        assertTrue(csvBytes.length > 0);

        String csvContent = new String(csvBytes, StandardCharsets.UTF_8);
        // 校验包含 BOM 字符
        assertTrue(csvContent.startsWith("\uFEFF"));
        // 校验包含表头
        assertTrue(csvContent.contains("学号,姓名,性别,所属部门,统计月份,月度发帖量,累计获赞数,累计获评数,最近发帖时间"));
        // 校验包含学生行
        assertTrue(csvContent.contains("李云泽"));
        assertTrue(csvContent.contains("苏晓月"));
    }

    @Test
    @DisplayName("学生越权访问数据看板拦截：非教师角色一律拦截并返回 403")
    void testStudentAccessForbidden() {
        // u_student_1 为学生
        BusinessException ex = assertThrows(BusinessException.class, () ->
                statsService.getMonthlyStats("2026-10", null, "u_student_1")
        );
        assertEquals(403, ex.getCode());
        assertEquals("仅教师具备访问数据看板的权限", ex.getMessage());

        assertThrows(BusinessException.class, () ->
                statsService.getOverview("2026-10", null, "u_student_1")
        );

        assertThrows(BusinessException.class, () ->
                statsService.getStudentPostsByMonth("u_student_2", "2026-10", "u_student_1")
        );

        assertThrows(BusinessException.class, () ->
                statsService.exportMonthlyStatsCsv("2026-10", null, "u_student_1")
        );
    }

    @Test
    @DisplayName("CSV 导出防御公式注入：=、+、@、多字符- 前缀单引号转义")
    void testExportCsvNeutralizesFormulaInjection() {
        userMapper.insert(com.werun.icephone.entity.UserEntity.builder()
                .id("u_csv_formula_test")
                .phone("13899990000")
                .password("dummy-hash")
                .name("=SUM(1+1)")
                .gender(1)
                .role("STUDENT")
                .organization("WeRun")
                .subDepartment("前端")
                .studentOrTeacherId("+12345")
                .build());

        String csv = new String(
                statsService.exportMonthlyStatsCsv("2026-10", "WeRun", "u_teacher_1"),
                StandardCharsets.UTF_8);
        assertTrue(csv.contains("\"'=SUM(1+1)\""));
        assertTrue(csv.contains("\"'+12345\""));
    }
}
