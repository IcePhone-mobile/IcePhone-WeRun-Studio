package com.werun.icephone.dto.stats;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;
import java.time.LocalDateTime;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class StudentMonthlyStatDTO implements Serializable {

    private static final long serialVersionUID = 1L;

    private String userId;
    private String userName;
    private Integer gender;
    private String department;
    private String studentNo;
    private String month;
    private Integer postCount;
    private Integer likeReceivedCount;
    private Integer commentReceivedCount;
    private LocalDateTime lastPostTime;
}
