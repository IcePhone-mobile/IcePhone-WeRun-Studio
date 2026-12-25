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

    @Test
    @DisplayName("禁止给自己发送消息")
    void testSendToSelfRejected() {
        SendMessageRequest request = SendMessageRequest.builder()
                .clientMsgId("self_msg_1")
                .receiverId("u_student_1")
                .content("测试自发消息")
                .msgType("TEXT")
                .build();

        com.werun.icephone.common.exception.BusinessException ex = assertThrows(
                com.werun.icephone.common.exception.BusinessException.class,
                () -> chatService.sendMessage("u_student_1", request)
        );
        assertEquals(400, ex.getCode());
    }

    @Test
    @DisplayName("会话级 seq 严格递增，不同发送方可使用相同 clientMsgId")
    void testSeqOrderingAndSenderScopedIdempotency() {
        MessageDTO m1 = chatService.sendMessage("u_student_1", SendMessageRequest.builder()
                .clientMsgId("shared_cid_1")
                .receiverId("u_student_4")
                .content("第一条")
                .msgType("TEXT")
                .build());
        MessageDTO m2 = chatService.sendMessage("u_student_4", SendMessageRequest.builder()
                .clientMsgId("shared_cid_1")
                .receiverId("u_student_1")
                .content("第二条")
                .msgType("TEXT")
                .build());

        assertNotEquals(m1.getId(), m2.getId());
        assertEquals(m1.getPairKey(), m2.getPairKey());
        assertEquals(1L, m1.getSeq());
        assertEquals(2L, m2.getSeq());
    }

    @Test
    @DisplayName("长文本消息不触发会话摘要截断错误")
    void testLongTextMessageSummaryTruncated() {
        String longContent = "长".repeat(1200);
        MessageDTO sent = chatService.sendMessage("u_student_1", SendMessageRequest.builder()
                .clientMsgId("long_msg_1")
                .receiverId("u_student_3")
                .content(longContent)
                .msgType("TEXT")
                .build());

        assertEquals(longContent, sent.getContent());
        ConversationDTO conv = chatService.getRecentConversations("u_student_3").stream()
                .filter(c -> c.getPartner().getId().equals("u_student_1"))
                .findFirst()
                .orElseThrow();
        assertEquals(sent.getSeq(), conv.getLastMsgSeq());
    }

    @Test
    @DisplayName("按水位已读不会误标在途新消息，并推进对端 peerReadSeq")
    void testMarkAsReadWithWatermark() {
        MessageDTO first = chatService.sendMessage("u_student_2", SendMessageRequest.builder()
                .clientMsgId("wm_1")
                .receiverId("u_student_4")
                .content("消息1")
                .msgType("TEXT")
                .build());
        chatService.sendMessage("u_student_2", SendMessageRequest.builder()
                .clientMsgId("wm_2")
                .receiverId("u_student_4")
                .content("消息2")
                .msgType("TEXT")
                .build());

        chatService.markAsRead("u_student_4", "u_student_2", first.getSeq());

        ConversationDTO receiverConv = chatService.getRecentConversations("u_student_4").stream()
                .filter(c -> c.getPartner().getId().equals("u_student_2"))
                .findFirst()
                .orElseThrow();
        assertEquals(first.getSeq(), receiverConv.getLastReadSeq());
        assertEquals(1, receiverConv.getUnreadCount());

        ConversationDTO senderConv = chatService.getRecentConversations("u_student_2").stream()
                .filter(c -> c.getPartner().getId().equals("u_student_4"))
                .findFirst()
                .orElseThrow();
        assertEquals(first.getSeq(), senderConv.getPeerReadSeq());
    }

    @Test
    @DisplayName("单向清空仅隐藏本人视角历史，不影响对端，新消息到达后自动恢复")
    void testSingleUserClearHistoryDoesNotAffectPeer() {
        MessageDTO oldMsg = chatService.sendMessage("u_student_3", SendMessageRequest.builder()
                .clientMsgId("clr_1")
                .receiverId("u_student_4")
                .content("清空前的历史")
                .msgType("TEXT")
                .build());

        chatService.clearChatHistory("u_student_4", "u_student_3");

        assertTrue(chatService.getRecentConversations("u_student_4").stream()
                .noneMatch(c -> c.getPartner().getId().equals("u_student_3")));
        assertTrue(chatService.getMessages("u_student_4", "u_student_3", 1, 20).isEmpty());

        // 对端记录必须完整保留
        assertTrue(chatService.getRecentConversations("u_student_3").stream()
                .anyMatch(c -> c.getPartner().getId().equals("u_student_4")));
        assertTrue(chatService.getMessages("u_student_3", "u_student_4", 1, 20).stream()
                .anyMatch(m -> m.getId().equals(oldMsg.getId())));

        // 对端再发新消息后，清空方会话恢复显示，且仅可见清空水位之后的消息
        MessageDTO newMsg = chatService.sendMessage("u_student_3", SendMessageRequest.builder()
                .clientMsgId("clr_2")
                .receiverId("u_student_4")
                .content("清空后的新消息")
                .msgType("TEXT")
                .build());

        assertTrue(chatService.getRecentConversations("u_student_4").stream()
                .anyMatch(c -> c.getPartner().getId().equals("u_student_3")));
        List<MessageDTO> visibleAfterClear = chatService.getMessages("u_student_4", "u_student_3", 1, 20);
        assertEquals(1, visibleAfterClear.size());
        assertEquals(newMsg.getId(), visibleAfterClear.get(0).getId());
    }

    @Test
    @DisplayName("超过 100 条消息时游标分页能正确拿到最新消息且向上翻页不漏不重")
    void testCursorPaginationOver100MessagesAndSync() {
        for (int i = 1; i <= 120; i++) {
            chatService.sendMessage("u_student_2", SendMessageRequest.builder()
                    .clientMsgId("bulk_120_" + i)
                    .receiverId("u_student_3")
                    .content("第 " + i + " 条消息")
                    .msgType("TEXT")
                    .build());
        }

        // 默认不传 beforeSeq，拿到最新 30 条（seq 91..120，按升序返回）
        List<MessageDTO> latest = chatService.getMessagesByCursor("u_student_3", "u_student_2", null, 30);
        assertEquals(30, latest.size());
        assertEquals(91L, latest.get(0).getSeq());
        assertEquals(120L, latest.get(29).getSeq());

        // 向上游标翻页（beforeSeq = 91），拿到 seq 61..90
        List<MessageDTO> earlier = chatService.getMessagesByCursor("u_student_3", "u_student_2", 91L, 30);
        assertEquals(30, earlier.size());
        assertEquals(61L, earlier.get(0).getSeq());
        assertEquals(90L, earlier.get(29).getSeq());

        // 断线缺口增量补齐：从 afterSeq=100 分两页拉取（limit=15 -> 101..115 hasMore=true，再拉 116..120 hasMore=false）
        com.werun.icephone.dto.chat.MessageSyncDTO page1 = chatService.syncMessages("u_student_3", "u_student_2", 100L, 15);
        assertTrue(page1.getHasMore());
        assertEquals(15, page1.getMessages().size());
        assertEquals(101L, page1.getMessages().get(0).getSeq());
        assertEquals(115L, page1.getNextAfterSeq());
        assertEquals(120L, page1.getLatestSeq());

        com.werun.icephone.dto.chat.MessageSyncDTO page2 = chatService.syncMessages(
                "u_student_3", "u_student_2", page1.getNextAfterSeq(), 15);
        assertFalse(page2.getHasMore());
        assertEquals(5, page2.getMessages().size());
        assertEquals(116L, page2.getMessages().get(0).getSeq());
        assertEquals(120L, page2.getNextAfterSeq());

        // 全局补偿接口返回最新未读数与服务端时间
        com.werun.icephone.dto.chat.ChatWorkspaceSyncDTO wsSync = chatService.syncWorkspace("u_student_3", null);
        assertNotNull(wsSync.getServerTime());
        assertTrue(wsSync.getTotalUnreadCount() >= 120);
        assertTrue(wsSync.getConversations().stream().anyMatch(c -> c.getPartner().getId().equals("u_student_2")));
    }
}
