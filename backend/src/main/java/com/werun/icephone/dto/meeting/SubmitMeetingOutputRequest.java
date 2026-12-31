package com.werun.icephone.dto.meeting;

import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * 提交会后产出（纪要 / 行动项 / 周报）
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class SubmitMeetingOutputRequest {

    @Size(max = 1500, message = "产出内容最多 1500 字")
    private String content;

    @Size(max = 1500, message = "纪要最多 1500 字")
    private String minutes;

    @Size(max = 1500, message = "行动项最多 1500 字")
    private String actions;
}
