package com.werun.icephone.service;

import com.werun.icephone.dto.feed.PostDTO;
import com.werun.icephone.dto.stats.StatsOverviewDTO;
import com.werun.icephone.dto.stats.StudentMonthlyStatDTO;

import java.util.List;

/**
 * 教师端数据看板服务接口
 */
public interface StatsService {

    /**
     * 获取指定月份的学生发帖统计列表 (支持部门筛选，按发帖量倒序排行榜展示)
     */
    List<StudentMonthlyStatDTO> getMonthlyStats(String month, String department, String currentUserId);

    /**
     * 获取指定月份的看板宏观大盘汇总指标
     */
    StatsOverviewDTO getOverview(String month, String department, String currentUserId);

    /**
     * 穿透查询指定学生在指定月份发布的所有动态详情
     */
    List<PostDTO> getStudentPostsByMonth(String studentId, String month, String currentUserId);

    /**
     * 导出指定月份与部门的学生发帖统计 CSV 报表 (带 UTF-8 BOM，防乱码)
     */
    byte[] exportMonthlyStatsCsv(String month, String department, String currentUserId);
}
