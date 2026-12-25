import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';

abstract class IChatRepository {
  /// 获取最近会话列表（仅包含所有发过消息的联系人）
  Future<List<ConversationModel>> getRecentConversations(String currentUserId);

  /// 获取全量联系人列表（按组织与部门规则分类）
  Future<List<UserModel>> getAllContacts(String currentUserId);

  /// 向后端数据库发起实时查询，刷新联系人数据
  Future<List<UserModel>> refreshContactsFromDatabase(String currentUserId);

  /// 获取与指定联系人的历史聊天记录
  Future<List<MessageModel>> getMessages(String currentUserId, String partnerId);

  /// 基于会话序列号游标向上翻页加载历史消息（返回按 seq 升序排列的结果）
  Future<List<MessageModel>> getMessagesByCursor(
    String currentUserId,
    String partnerId, {
    int? beforeSeq,
    int limit = 30,
  });

  /// 基于会话序列号增量拉取断线期间缺失的新消息
  Future<MessageSyncPage> syncMessages(
    String currentUserId,
    String partnerId, {
    int afterSeq = 0,
    int limit = 100,
  });

  /// 重连或回到前台时增量同步会话摘要与总未读数
  Future<ChatWorkspaceSync> syncWorkspace(
    String currentUserId, {
    DateTime? updatedAfter,
  });

  /// 即时消息广播事件流（支持真实长连接推送与 Mock 实时事件联动）
  Stream<MessageModel> get messageStream;

  /// 发送即时消息
  Future<MessageModel> sendMessage(MessageModel message);

  /// 上传聊天多媒体文件（图片、文档）
  Future<Map<String, dynamic>> uploadFile(String filePath, {String? customFileName});

  /// 标记消息为已读
  Future<void> markAsRead(String currentUserId, String partnerId);

  /// 按已读水位线标记消息为已读（防止误标在途新消息）
  Future<void> markAsReadUpTo(
    String currentUserId,
    String partnerId, {
    int? upToSeq,
  });

  /// 清空与指定联系人的聊天记录（服务端数据库 + 本地 SQLite 缓存）
  Future<void> clearChatHistory(String currentUserId, String partnerId);
}

/// 支持长连接实时推送、ACK 回执与连接状态观察的扩展仓储契约。
abstract class IRealtimeChatRepository {
  WsConnectionState get connectionState;
  Stream<WsConnectionState> get connectionStateStream;
  Stream<ChatAckEvent> get ackStream;
  Stream<ChatReadReceiptEvent> get readReceiptStream;
  Stream<WsErrorEvent> get errorStream;

  void bindUser(String userId);
  void connectWebSocketIfNeeded();
  void closeRealtimeConnection();
  bool sendMessageViaRealtime(MessageModel message);
  bool sendReadViaRealtime(String peerId, {int? upToSeq});
}

/// 仅离线 Mock 环境实现的「模拟对方来信」能力。
///
/// 用于在没有后端与第二台设备的情况下，验证消息提醒链路（含系统通知）。
abstract class ChatIncomingMessageSimulator {
  Future<MessageModel> simulateIncomingMessage(String currentUserId);
}
