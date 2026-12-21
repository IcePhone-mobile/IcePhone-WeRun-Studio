package com.werun.icephone.dto.meeting;

import jakarta.validation.constraints.NotBlank;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * 接受邀请 / 登记请假
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class RespondMeetingRequest {

    /**
     * accept / leave
     */
    @NotBlank(message = "请选择回应方式")
    private String action;

    /**
     * 请假时必填
     */
    private String reason;
}
