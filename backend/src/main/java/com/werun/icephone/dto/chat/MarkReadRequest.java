package com.werun.icephone.dto.chat;

import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;

import java.io.Serializable;

/**
 * 标记已读请求体（可选传入水位序列号，防止误标在途新消息）。
 */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
public class MarkReadRequest implements Serializable {

    private static final long serialVersionUID = 1L;

    private Long upToSeq;
}
