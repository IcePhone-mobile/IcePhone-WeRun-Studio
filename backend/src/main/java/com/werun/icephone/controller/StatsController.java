package com.werun.icephone.controller;

import com.werun.icephone.common.api.Result;
import com.werun.icephone.common.security.UserContext;
import com.werun.icephone.dto.feed.PostDTO;
import com.werun.icephone.dto.stats.StatsOverviewDTO;
import com.werun.icephone.dto.stats.StudentMonthlyStatDTO;
import com.werun.icephone.service.StatsService;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.io.IOException;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.List;

@Tag(name = "教师端数据看板模块", description = "学生月度发帖统计大盘、部门筛选、明细穿透与报表一键导出")
@RestController
@RequestMapping("/api/stats")
@RequiredArgsConstructor
public class StatsController {

    private final StatsService statsService;

    @Operation(summary = "获取学生月度发帖排行榜与互动明细 (仅管理员/教师)")
    @GetMapping("/monthly")
    public Result<List<StudentMonthlyStatDTO>> getMonthlyStats(
            @RequestParam(value = "month", required = false) String month,
            @RequestParam(value = "department", required = false) String department
    ) {
        String currentUserId = UserContext.getUserId();
        List<StudentMonthlyStatDTO> stats = statsService.getMonthlyStats(month, department, currentUserId);
        return Result.success(stats);
    }

    @Operation(summary = "获取数据看板宏观总览指标 (仅管理员/教师)")
    @GetMapping("/overview")
    public Result<StatsOverviewDTO> getOverview(
            @RequestParam(value = "month", required = false) String month,
            @RequestParam(value = "department", required = false) String department
    ) {
        String currentUserId = UserContext.getUserId();
        StatsOverviewDTO overview = statsService.getOverview(month, department, currentUserId);
        return Result.success(overview);
    }

    @Operation(summary = "穿透查看指定学生在某月发布的全部动态详情 (仅管理员/教师)")
    @GetMapping("/students/{studentId}/posts")
    public Result<List<PostDTO>> getStudentPosts(
            @PathVariable("studentId") String studentId,
            @RequestParam(value = "month", required = false) String month
    ) {
        String currentUserId = UserContext.getUserId();
        List<PostDTO> posts = statsService.getStudentPostsByMonth(studentId, month, currentUserId);
        return Result.success(posts);
    }

    @Operation(summary = "导出月度学生发帖统计 CSV 报表 (带 UTF-8 BOM，仅管理员/教师)")
    @GetMapping("/export")
    public void exportStats(
            @RequestParam(value = "month", required = false) String month,
            @RequestParam(value = "department", required = false) String department,
            HttpServletResponse response
    ) throws IOException {
        String currentUserId = UserContext.getUserId();
        byte[] csvBytes = statsService.exportMonthlyStatsCsv(month, department, currentUserId);

        String trimmedMonth = month != null ? month.trim() : "";
        String targetMonth = trimmedMonth.matches("\\d{4}-(0[1-9]|1[0-2])") ? trimmedMonth : "current";
        String fileName = "monthly_stats_" + targetMonth + ".csv";
        String encodedFileName = URLEncoder.encode(fileName, StandardCharsets.UTF_8).replace("+", "%20");

        response.setContentType("text/csv; charset=UTF-8");
        response.setHeader(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=\"" + encodedFileName + "\"; filename*=UTF-8''" + encodedFileName);
        response.setContentLength(csvBytes.length);
        response.getOutputStream().write(csvBytes);
        response.getOutputStream().flush();
    }
}
