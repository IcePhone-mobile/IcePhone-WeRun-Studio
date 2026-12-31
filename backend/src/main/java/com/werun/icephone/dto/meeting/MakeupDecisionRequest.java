package com.werun.icephone.dto.meeting;

import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * 补签审批
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class MakeupDecisionRequest {

    @NotNull(message = "请选择审批结果")
    private Boolean approved;

    @Size(max = 1500, message = "审批意见最多 1500 字")
    private String reason;
}
