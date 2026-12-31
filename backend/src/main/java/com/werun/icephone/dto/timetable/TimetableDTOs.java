package com.werun.icephone.dto.timetable;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.util.List;

public final class TimetableDTOs {

    private TimetableDTOs() {
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class CourseView {
        private String id;
        private String academicYear;
        private String courseName;
        private String dayOfWeek;
        private String slotCode;
        private List<Integer> weeks;
        private String weeksText;
        private String place;
    }

    @Data
    @NoArgsConstructor
    @AllArgsConstructor
    public static class CourseSaveRequest {
        @NotBlank(message = "学年不能为空")
        @Size(max = 16, message = "学年格式不正确")
        private String academicYear;

        @NotBlank(message = "课程名称不能为空")
        @Size(max = 40, message = "课程名称最多 40 个字符")
        private String courseName;

        @NotBlank(message = "星期不能为空")
        @Size(max = 8, message = "星期格式不正确")
        private String dayOfWeek;

        @NotBlank(message = "节次不能为空")
        @Size(max = 8, message = "节次格式不正确")
        private String slotCode;

        @NotBlank(message = "周次不能为空")
        @Size(max = 120, message = "周次最多 120 个字符")
        private String weeks;

        @Size(max = 40, message = "地点最多 40 个字符")
        private String place;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class ImportResultView {
        private String academicYear;
        private Integer importedCount;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class AvailabilityCellView {
        private String dayOfWeek;
        private String slotCode;
        private Integer free;
        private Integer busy;
        private Integer unknown;
        /** common / partial / busy / unknown */
        private String status;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    public static class AvailabilityReportView {
        private String scope;
        private String academicYear;
        private Integer week;
        private Integer total;
        private Integer recorded;
        private Integer unknown;
        private List<String> availableScopes;
        private List<AvailabilityCellView> cells;
    }
}
