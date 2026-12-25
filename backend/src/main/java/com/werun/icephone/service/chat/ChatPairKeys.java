package com.werun.icephone.service.chat;

import org.springframework.util.StringUtils;

/**
 * 单聊关系键与摘要归一化工具。
 */
public final class ChatPairKeys {

    private static final int MAX_SUMMARY_LENGTH = 200;

    private ChatPairKeys() {
    }

    public static String pairKey(String firstUserId, String secondUserId) {
        return firstUserId.compareTo(secondUserId) <= 0
                ? firstUserId + ":" + secondUserId
                : secondUserId + ":" + firstUserId;
    }

    public static String userA(String firstUserId, String secondUserId) {
        return firstUserId.compareTo(secondUserId) <= 0 ? firstUserId : secondUserId;
    }

    public static String userB(String firstUserId, String secondUserId) {
        return firstUserId.compareTo(secondUserId) <= 0 ? secondUserId : firstUserId;
    }

    public static String conversationId(String userId, String peerId) {
        return "conv_" + userId + "_" + peerId;
    }

    /**
     * 截断会话列表摘要，避免长文本写入 VARCHAR(500) 时触发 SQL 异常。
     */
    public static String summarize(String msgType, String content, String fileName) {
        String normalizedType = StringUtils.hasText(msgType) ? msgType.trim().toUpperCase() : "TEXT";
        if ("IMAGE".equals(normalizedType)) {
            return "[图片]";
        }
        if ("FILE".equals(normalizedType)) {
            return StringUtils.hasText(fileName) ? "[文件] " + truncate(fileName.trim()) : "[文件]";
        }
        return truncate(content == null ? "" : content.trim());
    }

    private static String truncate(String text) {
        if (text.length() <= MAX_SUMMARY_LENGTH) {
            return text;
        }
        return text.substring(0, MAX_SUMMARY_LENGTH);
    }
}
