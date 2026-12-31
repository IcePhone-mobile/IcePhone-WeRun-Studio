package com.werun.icephone.service.timetable;

import com.werun.icephone.service.TimetableService;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.mock.web.MockMultipartFile;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.zip.ZipEntry;
import java.util.zip.ZipOutputStream;

import static org.assertj.core.api.Assertions.assertThat;
import static org.junit.jupiter.api.Assertions.assertEquals;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class TimetableMatrixParserTest {

    private static final String REAL_SAMPLE_CSV = """
            2026秋季学期(0000000000)演示学生课表,,,,,,,,
            ,,星期一,星期二,星期三,星期四,星期五,星期六,星期日
            上午,1-2,"软件构造
            教师甲[1-5，7-9]周M楼-207",,"软件构造
            教师甲[1-5，7-9]周M楼-207",,,,
            上午,3-4,"体育（5）(羽毛球)
            教师乙[1-5，7-9]周","大数据技术
            教师丙[1-5，7-9]周研究院-二楼机房
            软件工程概论
            教师丙[15]周
            M楼-106，教师丙[16，17]周
            M楼-106，教师丙[18]周
            M楼-307，教师丁[10，11]周
            M楼-106，教师丁[12，13]周
            M楼-106","人工智能导论
            教师戊[1-5，7]周M楼-106","大数据技术
            教师丙[1-5，7-9]周研究院-二楼机房
            软件工程概论
            教师丙[14，15]周，教师丙[16，17]周，教师丁[10，11]周，教师丁[12，13]周
            M楼-106","人工智能导论
            教师戊[1-5，7]周M楼-106
            软件工程概论
            教师丙[16，17]周，教师丁[12，13]周
            M楼-106",,
            下午,5-6,,"爱情与婚姻
            教师己[10-17]周M楼-204",,"世界名画赏析
            教师庚[1-5，7-9]周M楼-303",,,
            下午,7-8,"深度学习
            教师辛[10-17]周M楼-105","形势与政策（3）
            教师壬[14-17]周N楼-227","深度学习
            教师辛[10-17]周M楼-105",,,,
            晚上,9-10,,"生产与运作管理
            教师癸[1-5，7-9]周M楼-207",,"生产与运作管理
            教师癸[1，2]周M楼-207，[3-5]周研究院-中401，[7-9]周研究院-中401",,,
            晚上,11-12,,,,,,,
            """;

    @Autowired
    private TimetableService timetableService;

    @Test
    void parsesRealUniversityMatrixCsvAndImportsCleanly() {
        List<List<String>> rows = TimetableXlsxUtil.readCsvRows(REAL_SAMPLE_CSV.getBytes(StandardCharsets.UTF_8));
        assertThat(TimetableMatrixParser.isMatrixFormat(rows)).isTrue();

        List<TimetableMatrixParser.ParsedCourse> parsed = TimetableMatrixParser.parse(rows);

        // 核对关键复杂单元格：
        // 1) 无地点课程
        assertThat(parsed).anySatisfy(c -> {
            assertEquals("体育（5）(羽毛球)", c.courseName());
            assertEquals("周一", c.dayOfWeek());
            assertEquals("3-4", c.slotCode());
            assertThat(c.weeks()).containsExactly(1, 2, 3, 4, 5, 7, 8, 9);
            assertThat(c.place()).isNull();
        });

        // 2) 周二 3-4：软件工程概论拆分到 M楼-106 和 M楼-307 且合并连续周
        assertThat(parsed).anySatisfy(c -> {
            assertEquals("软件工程概论", c.courseName());
            assertEquals("周二", c.dayOfWeek());
            assertEquals("M楼-106", c.place());
            assertThat(c.weeks()).containsExactly(10, 11, 12, 13, 15, 16, 17);
        });
        assertThat(parsed).anySatisfy(c -> {
            assertEquals("软件工程概论", c.courseName());
            assertEquals("周二", c.dayOfWeek());
            assertEquals("M楼-307", c.place());
            assertThat(c.weeks()).containsExactly(18);
        });

        // 3) 周四 3-4：4 个周段共享末尾单独一行的 M楼-106
        assertThat(parsed).anySatisfy(c -> {
            assertEquals("软件工程概论", c.courseName());
            assertEquals("周四", c.dayOfWeek());
            assertEquals("M楼-106", c.place());
            assertThat(c.weeks()).containsExactly(10, 11, 12, 13, 14, 15, 16, 17);
        });

        // 4) 周四 9-10：同课不同教室拆分合并
        assertThat(parsed).anySatisfy(c -> {
            assertEquals("生产与运作管理", c.courseName());
            assertEquals("周四", c.dayOfWeek());
            assertEquals("9-10", c.slotCode());
            assertEquals("M楼-207", c.place());
            assertThat(c.weeks()).containsExactly(1, 2);
        });
        assertThat(parsed).anySatisfy(c -> {
            assertEquals("生产与运作管理", c.courseName());
            assertEquals("周四", c.dayOfWeek());
            assertEquals("9-10", c.slotCode());
            assertEquals("研究院-中401", c.place());
            assertThat(c.weeks()).containsExactly(3, 4, 5, 7, 8, 9);
        });

        // 5) 端到端通过 Service 导入空学年（不存储首行学号/姓名）
        MockMultipartFile csvFile = new MockMultipartFile(
                "file", "schedule.csv", "text/csv",
                REAL_SAMPLE_CSV.getBytes(StandardCharsets.UTF_8));
        var imported = timetableService.importCourses("u_student_4", "2027-2028", csvFile);
        assertEquals(parsed.size(), imported.getImportedCount());
        var stored = timetableService.listCourses("u_student_4", "2027-2028");
        assertThat(stored).hasSize(parsed.size());
        assertThat(stored.toString()).doesNotContain("演示学生", "0000000000");
    }

    @Test
    void sharedStringsSkipPhoneticRubyHints() throws Exception {
        String sharedStrings = """
                <?xml version="1.0" encoding="UTF-8"?>
                <sst xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" count="1" uniqueCount="1">
                  <si>
                    <t>课程名称</t>
                    <rPh sb="0" eb="2"><t>KECHENG</t></rPh>
                  </si>
                </sst>
                """;
        String sheet = """
                <?xml version="1.0" encoding="UTF-8"?>
                <worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">
                  <sheetData>
                    <row r="1"><c r="A1" t="s"><v>0</v></c></row>
                  </sheetData>
                </worksheet>
                """;
        ByteArrayOutputStream baos = new ByteArrayOutputStream();
        try (ZipOutputStream zos = new ZipOutputStream(baos, StandardCharsets.UTF_8)) {
            zos.putNextEntry(new ZipEntry("xl/sharedStrings.xml"));
            zos.write(sharedStrings.getBytes(StandardCharsets.UTF_8));
            zos.closeEntry();
            zos.putNextEntry(new ZipEntry("xl/worksheets/sheet1.xml"));
            zos.write(sheet.getBytes(StandardCharsets.UTF_8));
            zos.closeEntry();
        }
        List<List<String>> rows = TimetableXlsxUtil.readFirstSheetRows(new ByteArrayInputStream(baos.toByteArray()));
        assertEquals("课程名称", rows.get(0).get(0));
    }
}
