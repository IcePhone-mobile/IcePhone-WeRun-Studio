package com.werun.icephone.dto.meeting;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.time.LocalDateTime;
import java.util.List;

/**
 * 发起会议预约请求
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class CreateMeetingRequest {

    @NotBlank(message = "请填写会议名称")
    @Size(max = 100, message = "会议名称最多 100 字")
    private String title;

    /**
     * group / internal / exchange
     */
    @NotBlank(message = "请选择会议类型")
    private String type;

    @NotNull(message = "请选择开始时间")
    private LocalDateTime startAt;

    @NotNull(message = "请选择结束时间")
    private LocalDateTime endAt;

    @NotBlank(message = "请填写地点或线上链接")
    @Size(max = 100, message = "地点或线上链接最多 100 字")
    private String venue;

    @NotBlank(message = "请填写议题")
    @Size(max = 1500, message = "议题最多 1500 字")
    private String agenda;

    /**
     * 管理员／教师跨部门发起时必须指定归属部门
     */
    private String department;

    /**
     * 幂等键：同一次填表的重试应复用同一个值
     */
    @Size(max = 64, message = "幂等键最多 64 字符")
    private String requestId;

    @NotEmpty(message = "请至少选择一位受邀成员")
    private List<String> inviteeIds;
}
