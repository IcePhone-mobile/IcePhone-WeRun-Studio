package com.werun.icephone.controller;

import com.werun.icephone.common.api.Result;
import com.werun.icephone.common.security.UserContext;
import com.werun.icephone.dto.timetable.TimetableDTOs;
import com.werun.icephone.service.TimetableService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ContentDisposition;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.multipart.MultipartFile;

import java.nio.charset.StandardCharsets;
import java.util.List;

@Tag(name = "个人课表与空闲时间模块", description = "学生/负责人个人课表增删改查、Excel 模板与导入，以及全员可见的成员空闲人数汇总")
@RestController
@RequestMapping("/api/timetable")
@RequiredArgsConstructor
public class TimetableController {

    private static final MediaType XLSX_MEDIA_TYPE = MediaType.parseMediaType(
            "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet");

    private final TimetableService timetableService;

    @Operation(summary = "查询我的课表", description = "仅学生（含部门负责人）可用，按学年隔离；管理员/教师返回 403。")
    @GetMapping("/courses")
    public Result<List<TimetableDTOs.CourseView>> listCourses(
            @RequestParam(value = "year", required = false) String year) {
        return Result.success(timetableService.listCourses(UserContext.getUserId(), year));
    }

    @Operation(summary = "新增课程")
    @PostMapping("/courses")
    public Result<TimetableDTOs.CourseView> createCourse(
            @Valid @RequestBody TimetableDTOs.CourseSaveRequest request) {
        return Result.success(timetableService.createCourse(UserContext.getUserId(), request), "已添加课程");
    }

    @Operation(summary = "编辑课程")
    @PutMapping("/courses/{id}")
    public Result<TimetableDTOs.CourseView> updateCourse(
            @PathVariable("id") String id,
            @Valid @RequestBody TimetableDTOs.CourseSaveRequest request) {
        return Result.success(timetableService.updateCourse(UserContext.getUserId(), id, request), "已保存课程");
    }

    @Operation(summary = "删除课程")
    @DeleteMapping("/courses/{id}")
    public Result<Void> deleteCourse(@PathVariable("id") String id) {
        timetableService.deleteCourse(UserContext.getUserId(), id);
        return Result.success(null, "已删除课程");
    }

    @Operation(summary = "下载课表导入 Excel 模板")
    @GetMapping("/template")
    public ResponseEntity<byte[]> downloadTemplate() {
        byte[] content = timetableService.buildTemplate();
        ContentDisposition disposition = ContentDisposition.attachment()
                .filename("timetable-template.xlsx", StandardCharsets.UTF_8)
                .build();
        return ResponseEntity.ok()
                .contentType(XLSX_MEDIA_TYPE)
                .header(HttpHeaders.CONTENT_DISPOSITION, disposition.toString())
                .body(content);
    }

    @Operation(summary = "导入 Excel / CSV 课表", description = "支持 .xlsx 与 .csv（UTF-8 / GB18030），自动识别教务系统二维矩阵课表与标准五列表格模板；文件 ≤1 MB、≤200 条课程安排，出错或冲突整批回滚。")
    @PostMapping(value = "/import", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    public Result<TimetableDTOs.ImportResultView> importCourses(
            @RequestParam("year") String year,
            @RequestParam("file") MultipartFile file) {
        return Result.success(timetableService.importCourses(UserContext.getUserId(), year, file), "课表导入成功");
    }

    @Operation(summary = "查询成员空闲时间汇总", description = "所有已登录成员均可查看并切换 all/IcePhone/WeRun；仅返回人数汇总与状态，不泄露个人课程详情。")
    @GetMapping("/availability")
    public Result<TimetableDTOs.AvailabilityReportView> getAvailability(
            @RequestParam(value = "scope", required = false) String scope,
            @RequestParam(value = "year", required = false) String year,
            @RequestParam(value = "week", required = false) Integer week) {
        return Result.success(timetableService.getAvailability(UserContext.getUserId(), scope, year, week));
    }
}
