package com.werun.icephone.dto.meeting;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

/**
 * 可被邀请的成员
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class MeetingMemberDTO {

    private String id;
    private String name;
    private String department;
}
