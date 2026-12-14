package com.werun.icephone.dto.stats;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class StatsOverviewDTO implements Serializable {

    private static final long serialVersionUID = 1L;

    private String month;
    private String department;
    private Integer totalPosts;
    private Integer totalLikes;
    private Integer totalComments;
    private Integer activeStudentCount;
    private Integer totalStudentCount;
    private StudentMonthlyStatDTO topPoster;
}
