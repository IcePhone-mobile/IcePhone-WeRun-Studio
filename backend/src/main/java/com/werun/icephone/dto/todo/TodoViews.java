package com.werun.icephone.dto.todo;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 统一待办模块返回视图。所有时间均为 Asia/Shanghai 本地时间。
 */
public final class TodoViews {

    private TodoViews() {
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class TodoItemView {
        /** 稳定标识，用于前端 Key 复用，如 pending:task:id:review */
        private String key;
        /** task / meeting */
        private String targetType;
        private String targetId;
        private String title;
        /** 如：待执行、进行中、已逾期、即将到期、待审核、待重新提交、认领待审批、待回应、改期待确认、可签到、补签待审、待提交周报 */
        private String tag;
        /** blue / amber / teal / gray */
        private String tone;
        /** clipboard / calendar / checkCircle / file */
        private String icon;
        /** 来源标签：任务 · 项目名 / 任务 · 独立任务 / 会议 · 组会 */
        private String source;
        /** 当前处理人或历史执行人姓名 */
        private String actorName;
        /** 附加说明，如 "2 条待处理申请"、"提交人：苏晓月"、"签到窗口关闭时间" */
        private String detail;
        /** 相关时间（截止 / 会议开始 / 签到结束 / 申请时间 / 处理时间） */
        private LocalDateTime time;
        /** 时间标签：截止 / 会议开始 / 申请于 / 处理于 */
        private String timeLabel;
        /** pending / done */
        private String status;
        /** 当前用户是否仍有权点击打开详情 */
        private Boolean canOpenDetail;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class TodoSummaryView {
        private LocalDateTime serverNow;
        private String userName;
        private String userDepartment;
        private Boolean canUseTimetable;
        private Boolean canViewAvailability;
        private Integer pendingCount;
        private Integer todayCount;
        private Integer doneCount;
        private List<TodoItemView> items;
    }
}
