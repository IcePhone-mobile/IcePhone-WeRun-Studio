package com.werun.icephone.service;

import com.werun.icephone.dto.chat.ConversationDTO;
import com.werun.icephone.dto.chat.MessageDTO;
import com.werun.icephone.dto.chat.SendMessageRequest;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest
@ActiveProfiles("test")
@Transactional
class ChatServiceTest {

    @Autowired
    private ChatService chatService;

    @Test
    @DisplayName("发送单聊消息：消息成功持久化，并双向创建/更新会话")
    void testSendMessage() {
        SendMessageRequest request = SendMessageRequest.builder()
                .clientMsgId("test_c_1001")
                .receiverId("u_student_2")
                .content("晓月你好，后端接口正在进行自动化测试！")
                .msgType("TEXT")
                .build();

        MessageDTO messageDTO = chatService.sendMessage("u_student_1", request);

        assertNotNull(messageDTO.getId());
        assertEquals("test_c_1001", messageDTO.getClientMsgId());
        assertEquals("u_student_1", messageDTO.getSenderId());
        assertEquals("u_student_2", messageDTO.getReceiverId());
        assertEquals("晓月你好，后端接口正在进行自动化测试！", messageDTO.getContent());
        assertFalse(messageDTO.getIsRead());

        // 验证会话列表中能够查到该联系人
        List<ConversationDTO> conversations = chatService.getRecentConversations("u_student_1");
        assertTrue(conversations.stream().anyMatch(c -> c.getPartner().getId().equals("u_student_2")));

        // 接收方的未读数应该 >= 1
        List<ConversationDTO> receiverConvs = chatService.getRecentConversations("u_student_2");
        ConversationDTO toStudent1 = receiverConvs.stream()
                .filter(c -> c.getPartner().getId().equals("u_student_1"))
                .findFirst()
                .orElse(null);
        assertNotNull(toStudent1);
        assertTrue(toStudent1.getUnreadCount() >= 1);
    }

    @Test
    @DisplayName("客户端幂等防重：重复提交相同 clientMsgId 不会重复插入消息")
    void testSendDuplicateClientMsgId() {
        SendMessageRequest request = SendMessageRequest.builder()
                .clientMsgId("idempotent_msg_888")
                .receiverId("u_student_3")
                .content("唯一消息幂等测试")
                .msgType("TEXT")
                .build();

        MessageDTO first = chatService.sendMessage("u_student_1", request);
        MessageDTO second = chatService.sendMessage("u_student_1", request);

        assertEquals(first.getId(), second.getId(), "相同 clientMsgId 必须返回已存在的消息实体");
    }

    @Test
    @DisplayName("查询“最近”会话：正确聚合联系人信息与最后一条消息")
    void testGetRecentConversations() {
        List<ConversationDTO> conversations = chatService.getRecentConversations("u_student_1");
        assertNotNull(conversations);
        assertFalse(conversations.isEmpty(), "初始种子数据中李云泽拥有与周明辉老师的聊天会话");

        ConversationDTO teacherConv = conversations.stream()
                .filter(c -> c.getPartner().getId().equals("u_teacher_1"))
                .findFirst()
                .orElse(null);

        assertNotNull(teacherConv);
        assertEquals("周明辉", teacherConv.getPartner().getName());
        assertEquals("辉", teacherConv.getPartner().getAvatarChar());
        assertNotNull(teacherConv.getLastMessage());
    }

    @Test
    @DisplayName("分页拉取历史消息：按时间顺序正确返回")
    void testGetMessages() {
        List<MessageDTO> messages = chatService.getMessages("u_student_1", "u_teacher_1", 1, 20);
        assertNotNull(messages);
        assertFalse(messages.isEmpty());

        // 验证时间排序
        for (int i = 0; i < messages.size() - 1; i++) {
            assertTrue(messages.get(i).getTimestamp().compareTo(messages.get(i + 1).getTimestamp()) <= 0);
        }
    }

    @Test
    @DisplayName("标记已读：清零会话未读数并将消息状态更新为已读")
    void testMarkAsRead() {
        // 初始状态下周老师给李云泽发的消息包含一条未读 (msg_4)
        int initialUnread = chatService.getTotalUnreadCount("u_student_1");
        assertTrue(initialUnread >= 1);

        // 李云泽阅读了来自周老师的消息
        chatService.markAsRead("u_student_1", "u_teacher_1");

        // 验证会话未读清零
        List<ConversationDTO> conversations = chatService.getRecentConversations("u_student_1");
        ConversationDTO teacherConv = conversations.stream()
                .filter(c -> c.getPartner().getId().equals("u_teacher_1"))
                .findFirst()
                .orElse(null);

        assertNotNull(teacherConv);
        assertEquals(0, teacherConv.getUnreadCount());
    }
}
