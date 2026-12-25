package com.werun.icephone.dto.chat;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;
import java.util.List;

/**
 * 单聊增量同步分页结果。
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class MessageSyncDTO implements Serializable {

    private static final long serialVersionUID = 1L;

    private String pairKey;
    private List<MessageDTO> messages;
    private Boolean hasMore;
    private Long nextAfterSeq;
    private Long latestSeq;
    private Long clearedSeq;
}
