package com.werun.icephone.entity;

import com.baomidou.mybatisplus.annotation.IdType;
import com.baomidou.mybatisplus.annotation.TableId;
import com.baomidou.mybatisplus.annotation.TableName;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;
import java.time.LocalDateTime;

/**
 * 单聊关系与会话级递增序列号发号记录。
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@TableName("im_chat_pair")
public class ChatPairEntity implements Serializable {

    private static final long serialVersionUID = 1L;

    @TableId(type = IdType.INPUT)
    private String pairKey;

    private String userA;

    private String userB;

    private Long lastSeq;

    private LocalDateTime updatedAt;
}
