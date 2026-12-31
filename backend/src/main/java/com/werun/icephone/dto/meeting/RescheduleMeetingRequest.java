package com.werun.icephone.dto.meeting;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;

/**
 * 改期
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class RescheduleMeetingRequest {

    @NotNull(message = "请选择新的开始时间")
    private LocalDateTime startAt;

    @NotNull(message = "请选择新的结束时间")
    private LocalDateTime endAt;

    @NotBlank(message = "请填写改期原因")
    @Size(max = 1500, message = "改期原因最多 1500 字")
    private String reason;
}
