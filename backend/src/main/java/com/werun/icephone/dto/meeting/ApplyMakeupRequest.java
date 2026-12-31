package com.werun.icephone.dto.meeting;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * 申请补签
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class ApplyMakeupRequest {

    @NotBlank(message = "请填写补签原因")
    @Size(max = 1500, message = "补签原因最多 1500 字")
    private String reason;
}
