package com.werun.icephone.entity;

import com.baomidou.mybatisplus.annotation.FieldFill;
import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableField;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;
import java.time.LocalDateTime;

/**
 * 会议受邀明细实体
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@TableName("meeting_invitee")
public class MeetingInviteeEntity implements Serializable {

    private static final long serialVersionUID = 1L;

    @TableId(type = IdType.ASSIGN_UUID)
    private String id;

    private String meetingId;

    private String userId;

    private String name;

    private String department;

    /**
     * invited=待回应, accepted=已接受, leave=已请假
     */
    private String response;

    private String leaveReason;

    /**
     * 邀请版本，改期后 +1 需重新确认
     */
    private Integer inviteVersion;

    private LocalDateTime signedAt;

    private String makeupReason;

    /**
     * pending / approved / rejected
     */
    private String makeupState;

    private LocalDateTime makeupRequestedAt;

    private String makeupDecidedBy;

    private String makeupDecisionReason;

    private LocalDateTime makeupDecidedAt;

    @TableField(fill = FieldFill.INSERT)
    private LocalDateTime createTime;

    @TableField(fill = FieldFill.INSERT_UPDATE)
    private LocalDateTime updateTime;
}
