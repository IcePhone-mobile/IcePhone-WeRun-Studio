package com.werun.icephone.dto.meeting;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * 取消会议
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CancelMeetingRequest {

    @NotBlank(message = "请填写取消原因")
    @Size(max = 1500, message = "取消原因最多 1500 字")
    private String reason;
}
