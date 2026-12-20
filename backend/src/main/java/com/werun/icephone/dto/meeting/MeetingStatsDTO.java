package com.werun.icephone.dto.meeting;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

/**
 * 部门内会议统计：按会议开始日期归期
 * 口径：取消不计场次；出席与产出只算已结束且未取消；会前请假不计应到，未回应仍计入；
 * 出席率＝（正常签到＋补签通过）÷ 应到人次
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class MeetingStatsDTO {

    /** 统计部门，教师可传 ALL 表示两部门合并 */
    private String department;

    private LocalDate from;

    private LocalDate to;

    private LocalDateTime updatedAt;

    /** 场次：开始日期落在区间内且未取消的会议数 */
    private int sessions;

    /** 已结束且未取消的会议数（出席与产出只统计这部分） */
    private int finishedSessions;

    /** 应到人次：已结束未取消会议的受邀者，排除会前请假 */
    private int expectedAttendances;

    /** 正常签到人次 */
    private int normalCheckins;

    /** 补签通过人次（与正常签到不重复） */
    private int makeupCheckins;

    /** 出席率，零分母为 null，前端显示「—」 */
    private Double attendanceRate;

    /** 应交产出：已结束未取消的组会与交流预约数 */
    private int outputRequired;

    /** 已归档产出数 */
    private int outputArchived;

    private List<Item> items;

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class Item {

        private String id;

        private String title;

        private String type;

        private String department;

        private LocalDateTime startAt;

        private LocalDateTime endAt;

        private boolean canceled;

        private boolean finished;

        private int expected;

        private int checkedIn;

        private int makeup;

        private boolean outputArchived;
    }
}
