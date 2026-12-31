package com.werun.icephone.service;

import com.werun.icephone.common.exception.BusinessException;
import com.werun.icephone.dto.timetable.TimetableDTOs;
import com.werun.icephone.service.timetable.TimetableXlsxUtil;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class TimetableServiceIntegrationTest {

    private static final String STUDENT_WERUN = "u_student_1";
    private static final String STUDENT_ICE = "u_student_4";
    private static final String TEACHER = "u_teacher_1";

    @Autowired
    private TimetableService timetableService;

    @Test
    void studentCanCrudOwnCoursesAndTeacherIsRejected() {
        String emptyYear = "2027-2028";
        TimetableDTOs.CourseSaveRequest req = new TimetableDTOs.CourseSaveRequest(
                emptyYear, "软件工程", "周二", "3-4", "1-8,10", "教学楼 A101");
        TimetableDTOs.CourseView created = timetableService.createCourse(STUDENT_WERUN, req);
        assertThat(created.getWeeksText()).isEqualTo("1-8,10");

        // 重叠校验
        TimetableDTOs.CourseSaveRequest overlap = new TimetableDTOs.CourseSaveRequest(
                emptyYear, "冲突课程", "周二", "3-4", "8-12", null);
        BusinessException conflictEx = assertThrows(BusinessException.class,
                () -> timetableService.createCourse(STUDENT_WERUN, overlap));
        assertThat(conflictEx.getMessage()).contains("第 8 周");

        // 编辑自身允许保留重叠周次
        TimetableDTOs.CourseSaveRequest update = new TimetableDTOs.CourseSaveRequest(
                emptyYear, "软件工程导论", "周二", "3-4", "1-12", "实验楼 B301");
        TimetableDTOs.CourseView updated = timetableService.updateCourse(STUDENT_WERUN, created.getId(), update);
        assertEquals("软件工程导论", updated.getCourseName());
        assertEquals("1-12", updated.getWeeksText());

        // 他人禁止修改或删除
        BusinessException otherEdit = assertThrows(BusinessException.class,
                () -> timetableService.updateCourse(STUDENT_ICE, created.getId(), update));
        assertEquals(403, otherEdit.getCode());
        BusinessException otherDel = assertThrows(BusinessException.class,
                () -> timetableService.deleteCourse(STUDENT_ICE, created.getId()));
        assertEquals(403, otherDel.getCode());

        // 教师无个人课表
        BusinessException teacherEx = assertThrows(BusinessException.class,
                () -> timetableService.listCourses(TEACHER, emptyYear));
        assertEquals(403, teacherEx.getCode());

        // 本人删除
        timetableService.deleteCourse(STUDENT_WERUN, created.getId());
        assertThat(timetableService.listCourses(STUDENT_WERUN, emptyYear)).isEmpty();
    }

    @Test
    void templateRoundtripImportAndAtomicRollbackOnError() throws Exception {
        String year = "2025-2026";
        byte[] templateBytes = timetableService.buildTemplate();
        MockMultipartFile validFile = new MockMultipartFile(
                "file", "timetable-template.xlsx",
                "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                templateBytes);

        TimetableDTOs.ImportResultView result = timetableService.importCourses(STUDENT_ICE, year, validFile);
        assertEquals(2, result.getImportedCount());
        assertThat(timetableService.listCourses(STUDENT_ICE, year)).hasSize(2);

        // 第二行错误时整批不写入
        byte[] badBytes = buildCustomXlsx(List.of(
                List.of("课程名称", "星期", "节次", "周次", "地点"),
                List.of("有效课程", "周日", "9-10", "1-4", "教学楼 C101"),
                List.of("非法课程", "周八", "1-2", "1-4", "")
        ));
        MockMultipartFile badFile = new MockMultipartFile(
                "file", "bad.xlsx",
                "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
                badBytes);
        BusinessException badEx = assertThrows(BusinessException.class,
                () -> timetableService.importCourses(STUDENT_ICE, year, badFile));
        assertThat(badEx.getMessage()).contains("第 3 行");
        assertThat(timetableService.listCourses(STUDENT_ICE, year)).hasSize(2);
    }

    @Test
    void availabilityIsVisibleToAllMembersWithPrivacyPreserved() {
        // 普通学生缺省为本部门，且允许切换全部/IcePhone/WeRun
        TimetableDTOs.AvailabilityReportView defaultStudentReport =
                timetableService.getAvailability(STUDENT_WERUN, null, "2026-2027", 12);
        assertEquals("WeRun", defaultStudentReport.getScope());
        assertThat(defaultStudentReport.getAvailableScopes()).containsExactly("all", "IcePhone", "WeRun");
        assertEquals(3, defaultStudentReport.getTotal());
        assertEquals(3, defaultStudentReport.getRecorded());
        assertEquals(0, defaultStudentReport.getUnknown());

        // WeRun 周一 1-2 节全员有课
        TimetableDTOs.AvailabilityCellView monFirst = defaultStudentReport.getCells().stream()
                .filter(c -> "周一".equals(c.getDayOfWeek()) && "1-2".equals(c.getSlotCode()))
                .findFirst().orElseThrow();
        assertEquals("busy", monFirst.getStatus());
        assertEquals(0, monFirst.getFree());
        assertEquals(3, monFirst.getBusy());

        // 学生切换 IcePhone（u_student_4 故意未录课表 → unknown=1）
        TimetableDTOs.AvailabilityReportView iceReport =
                timetableService.getAvailability(STUDENT_WERUN, "IcePhone", "2026-2027", 12);
        assertEquals("IcePhone", iceReport.getScope());
        assertEquals(2, iceReport.getTotal());
        assertEquals(1, iceReport.getRecorded());
        assertEquals(1, iceReport.getUnknown());
        assertThat(iceReport.getCells()).allMatch(c -> "unknown".equals(c.getStatus()));

        // 教师缺省为全部
        TimetableDTOs.AvailabilityReportView teacherReport =
                timetableService.getAvailability(TEACHER, null, "2026-2027", 12);
        assertEquals("all", teacherReport.getScope());
        assertEquals(5, teacherReport.getTotal());
        assertEquals(4, teacherReport.getRecorded());
        assertEquals(1, teacherReport.getUnknown());

        // 验证返回中不包含任何具体课程名称
        assertThat(defaultStudentReport.toString()).doesNotContain("程序设计", "软件测试", "实验设计");
        assertThat(TimetableXlsxUtil.readFirstSheetRows(
                new java.io.ByteArrayInputStream(timetableService.buildTemplate()))).hasSize(3);
    }

    private byte[] buildCustomXlsx(List<List<String>> rows) throws Exception {
        StringBuilder sheet = new StringBuilder(
                "<?xml version=\"1.0\" encoding=\"UTF-8\"?><worksheet xmlns=\"http://schemas.openxmlformats.org/spreadsheetml/2006/main\"><sheetData>");
        for (int r = 0; r < rows.size(); r++) {
            int rowNum = r + 1;
            sheet.append("<row r=\"").append(rowNum).append("\">");
            List<String> row = rows.get(r);
            for (int c = 0; c < row.size(); c++) {
                sheet.append("<c r=\"").append((char) ('A' + c)).append(rowNum)
                        .append("\" t=\"inlineStr\"><is><t>").append(row.get(c)).append("</t></is></c>");
            }
            sheet.append("</row>");
        }
        sheet.append("</sheetData></worksheet>");

        try (ByteArrayOutputStream baos = new ByteArrayOutputStream();
             ZipOutputStream zos = new ZipOutputStream(baos, StandardCharsets.UTF_8)) {
            zos.putNextEntry(new ZipEntry("xl/worksheets/sheet1.xml"));
            zos.write(sheet.toString().getBytes(StandardCharsets.UTF_8));
            zos.closeEntry();
            zos.finish();
            return baos.toByteArray();
        }
    }
}
