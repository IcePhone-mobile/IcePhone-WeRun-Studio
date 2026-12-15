package com.werun.icephone.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.AllArgsConstructor;
import lombok.NoArgsConstructor;
import lombok.Builder;
import lombok.Data;

@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@TableName("auth_session")
public class AuthSession {
    @TableId(type = IdType.INPUT)
    private String id;
    private String userId;
    private String refreshHash;
    private Long expiresAt;
    private Long revokedAt;
}
