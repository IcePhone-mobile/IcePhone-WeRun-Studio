import 'dart:async';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/chat_repository.dart';

class MockChatRepository implements IChatRepository, ChatIncomingMessageSimulator {
  final List<MessageModel> _messages = List.from(MockData.initialMessages);
  final StreamController<MessageModel> _messageController =
      StreamController<MessageModel>.broadcast();

  @override
  Stream<MessageModel> get messageStream => _messageController.stream;

  @override
  Future<List<ConversationModel>> getRecentConversations(String currentUserId) async {
    await Future.delayed(const Duration(milliseconds: 50));

    // 获取除自己以外的所有用户
    final contacts = MockData.users.where((u) => u.id != currentUserId).toList();
    final List<ConversationModel> conversations = [];

    for (final contact in contacts) {
      // 查找与该联系人的所有消息
      final chatMessages = _messages.where((m) =>
          (m.senderId == currentUserId && m.receiverId == contact.id) ||
          (m.senderId == contact.id && m.receiverId == currentUserId)).toList()
        ..sort((a, b) => b.timestamp.compareTo(a.timestamp));

      // 需求明确要求：“最近就是所有发过消息的人”
      // 只有发生过消息互通的联系人才展示在“最近”列表中
      if (chatMessages.isNotEmpty) {
        final lastMessage = chatMessages.first;
        final unreadCount = _messages.where((m) =>
            m.senderId == contact.id &&
            m.receiverId == currentUserId &&
            !m.isRead).length;

        conversations.add(ConversationModel(
          id: 'conv_${contact.id}',
          partner: contact,
          lastMessage: lastMessage,
          unreadCount: unreadCount,
          updatedAt: lastMessage.timestamp,
        ));
      }
    }

    // 按最新消息时间降序排序
    conversations.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return conversations;
  }

  @override
  Future<List<UserModel>> getAllContacts(String currentUserId) async {
    await Future.delayed(const Duration(milliseconds: 60));
    return MockData.users.where((u) => u.id != currentUserId).toList();
  }

  @override
  Future<List<UserModel>> refreshContactsFromDatabase(String currentUserId) async {
    // 模拟向远程数据库执行全量拉取查询
    await Future.delayed(const Duration(milliseconds: 260));
    return List.from(MockData.users.where((u) => u.id != currentUserId));
  }

  @override
  Future<List<MessageModel>> getMessages(String currentUserId, String partnerId) async {
    await Future.delayed(const Duration(milliseconds: 50));
    final chatMessages = _messages.where((m) =>
        (m.senderId == currentUserId && m.receiverId == partnerId) ||
        (m.senderId == partnerId && m.receiverId == currentUserId)).toList()
      ..sort((a, b) => a.timestamp.compareTo(b.timestamp));

    return chatMessages;
  }

  @override
  Future<List<MessageModel>> getMessagesByCursor(
    String currentUserId,
    String partnerId, {
    int? beforeSeq,
    int limit = 30,
  }) async {
    final all = await getMessages(currentUserId, partnerId);
    final filtered = (beforeSeq != null && beforeSeq > 0)
        ? all.where((m) => (m.seq ?? 0) > 0 && (m.seq ?? 0) < beforeSeq).toList()
        : all;
    if (filtered.length <= limit) return filtered;
    return filtered.sublist(filtered.length - limit);
  }

  @override
  Future<MessageSyncPage> syncMessages(
    String currentUserId,
    String partnerId, {
    int afterSeq = 0,
    int limit = 100,
  }) async {
    final all = await getMessages(currentUserId, partnerId);
    final newer = all.where((m) => (m.seq ?? 0) > afterSeq).toList();
    final hasMore = newer.length > limit;
    final pageItems = hasMore ? newer.sublist(0, limit) : newer;
    final latestSeq = all.fold<int>(0, (prev, m) {
      final seq = m.seq ?? 0;
      return seq > prev ? seq : prev;
    });
    final nextAfterSeq = pageItems.isNotEmpty
        ? (pageItems.last.seq ?? afterSeq)
        : afterSeq;
    return MessageSyncPage(
      messages: pageItems,
      hasMore: hasMore,
      nextAfterSeq: nextAfterSeq,
      latestSeq: latestSeq,
      clearedSeq: 0,
    );
  }

  @override
  Future<ChatWorkspaceSync> syncWorkspace(
    String currentUserId, {
    DateTime? updatedAfter,
  }) async {
    final conversations = await getRecentConversations(currentUserId);
    final filtered = updatedAfter == null
        ? conversations
        : conversations.where((c) => c.updatedAt.isAfter(updatedAfter)).toList();
    final totalUnread = conversations.fold<int>(
      0,
      (sum, c) => sum + c.unreadCount,
    );
    return ChatWorkspaceSync(
      serverTime: DateTime.now(),
      conversations: filtered,
      totalUnreadCount: totalUnread,
    );
  }

  @override
  Future<MessageModel> sendMessage(MessageModel message) async {
    await Future.delayed(const Duration(milliseconds: 80));
    _messages.add(message);
    _messageController.add(message);
    return message;
  }

  @override
  Future<Map<String, dynamic>> uploadFile(String filePath, {String? customFileName}) async {
    await Future.delayed(const Duration(milliseconds: 100));
    final name = customFileName ?? filePath.replaceAll('\\', '/').split('/').last;
    return {
      'url': 'https://images.unsplash.com/photo-1555066931-4365d14bab8c?auto=format&fit=crop&w=600&q=80',
      'fileName': name,
      'fileSize': 102400,
    };
  }

  @override
  Future<void> markAsRead(String currentUserId, String partnerId) {
    return markAsReadUpTo(currentUserId, partnerId);
  }

  @override
  Future<void> markAsReadUpTo(
    String currentUserId,
    String partnerId, {
    int? upToSeq,
  }) async {
    for (int i = 0; i < _messages.length; i++) {
      final msg = _messages[i];
      final withinWatermark =
          upToSeq == null || (msg.seq ?? 0) == 0 || (msg.seq ?? 0) <= upToSeq;
      if (msg.senderId == partnerId &&
          msg.receiverId == currentUserId &&
          !msg.isRead &&
          withinWatermark) {
        _messages[i] = msg.copyWith(isRead: true);
      }
    }
  }

  @override
  Future<void> clearChatHistory(String currentUserId, String partnerId) async {
    await Future.delayed(const Duration(milliseconds: 80));
    _messages.removeWhere((m) =>
        (m.senderId == currentUserId && m.receiverId == partnerId) ||
        (m.senderId == partnerId && m.receiverId == currentUserId));
  }

  /// 模拟对方来信：随机挑一位联系人给当前用户发一条消息
  @override
  Future<MessageModel> simulateIncomingMessage(String currentUserId) async {
    final candidates =
        MockData.users.where((u) => u.id != currentUserId).toList();
    if (candidates.isEmpty) {
      throw StateError('Mock 数据中没有可用的联系人');
    }
    final partner = candidates[DateTime.now().millisecond % candidates.length];
    final now = DateTime.now();
    final message = MessageModel(
      id: 'msg_mock_${now.millisecondsSinceEpoch}',
      clientMsgId: 'c_mock_${now.millisecondsSinceEpoch}',
      senderId: partner.id,
      receiverId: currentUserId,
      content: '这是一条模拟来信，用于验证系统通知提醒',
      msgType: MessageType.text,
      status: MessageStatus.success,
      timestamp: now,
    );
    _messages.add(message);
    _messageController.add(message);
    return message;
  }
}
