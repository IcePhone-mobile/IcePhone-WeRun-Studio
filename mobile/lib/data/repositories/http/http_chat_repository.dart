import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/core/storage/local_chat_db.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/chat_repository.dart';
import 'package:icephone_mobile/data/repositories/http/ws_transport.dart';

/// 基于真实 HTTP 与 WebSocket 的单聊即时通讯仓储实现
class HttpChatRepository implements IChatRepository, IRealtimeChatRepository {
  final ApiClient _client;
  final WsTransport _wsTransport;
  final StreamController<MessageModel> _messageStreamController =
      StreamController<MessageModel>.broadcast();

  StreamSubscription<MessageModel>? _wsMessageSub;
  StreamSubscription<ChatAckEvent>? _wsAckSub;
  StreamSubscription<ChatReadReceiptEvent>? _wsReadReceiptSub;
  String? _boundUserId;

  HttpChatRepository({ApiClient? apiClient, WsTransport? wsTransport})
    : _client = apiClient ?? ApiClient.instance,
      _wsTransport =
          wsTransport ??
          WsTransport(
            tokenProvider: () => (apiClient ?? ApiClient.instance).token,
            wsUriResolver: () =>
                resolveDefaultWsUri((apiClient ?? ApiClient.instance).baseUrl),
            sessionGenerationProvider: () =>
                (apiClient ?? ApiClient.instance).sessionGeneration,
            sessionRefresher: () async {
              await (apiClient ?? ApiClient.instance).get('/api/user/me');
            },
          ) {
    _wsMessageSub = _wsTransport.messageStream.listen(_handleIncomingMessage);
    _wsAckSub = _wsTransport.ackStream.listen(_handleAck);
    _wsReadReceiptSub = _wsTransport.readReceiptStream.listen(
      _handleReadReceipt,
    );
  }

  WsTransport get wsTransport => _wsTransport;

  @override
  WsConnectionState get connectionState => _wsTransport.state;
  @override
  Stream<WsConnectionState> get connectionStateStream =>
      _wsTransport.connectionStateStream;
  @override
  Stream<ChatAckEvent> get ackStream => _wsTransport.ackStream;
  @override
  Stream<ChatReadReceiptEvent> get readReceiptStream =>
      _wsTransport.readReceiptStream;
  @override
  Stream<WsErrorEvent> get errorStream => _wsTransport.errorStream;

  @override
  Stream<MessageModel> get messageStream => _messageStreamController.stream;

  @override
  void bindUser(String userId) {
    if (userId.isNotEmpty) {
      _boundUserId = userId;
    }
  }

  @override
  void connectWebSocketIfNeeded() => _wsTransport.connect();

  void sendWsPing() => _wsTransport.sendPing();

  @override
  void closeRealtimeConnection() {
    _boundUserId = null;
    _wsTransport.disconnect();
  }

  @override
  bool sendMessageViaRealtime(MessageModel message) {
    bindUser(message.senderId);
    return _wsTransport.sendMessagePacket(
      clientMsgId: message.clientMsgId,
      receiverId: message.receiverId,
      content: message.content,
      msgType: message.msgType,
      fileName: message.fileName,
      fileSize: message.fileSize,
    );
  }

  @override
  bool sendReadViaRealtime(String peerId, {int? upToSeq}) {
    return _wsTransport.sendReadPacket(peerId, upToSeq: upToSeq);
  }

  Future<void> _handleIncomingMessage(MessageModel message) async {
    final ownerId = _boundUserId ?? message.receiverId;
    if (LocalChatDb.instance.isInitialized && ownerId.isNotEmpty) {
      await LocalChatDb.instance.saveMessage(ownerId, message);
    }
    if (!_messageStreamController.isClosed) {
      _messageStreamController.add(message);
    }
  }

  Future<void> _handleAck(ChatAckEvent ack) async {
    final ownerId = _boundUserId;
    if (!ack.isSuccess ||
        ownerId == null ||
        ownerId.isEmpty ||
        ack.clientMsgId.isEmpty ||
        ack.id.isEmpty ||
        !LocalChatDb.instance.isInitialized) {
      return;
    }
    await LocalChatDb.instance.updateMessageAck(
      ownerId,
      ack.clientMsgId,
      serverId: ack.id,
      pairKey: ack.pairKey,
      seq: ack.seq,
      timestamp: ack.timestamp,
    );
  }

  Future<void> _handleReadReceipt(ChatReadReceiptEvent receipt) async {
    final ownerId = _boundUserId;
    if (ownerId == null ||
        ownerId.isEmpty ||
        receipt.peerId.isEmpty ||
        receipt.upToSeq <= 0 ||
        !LocalChatDb.instance.isInitialized) {
      return;
    }
    await LocalChatDb.instance.markMessagesReadUpTo(
      ownerId,
      receipt.peerId,
      receipt.upToSeq,
      outgoing: true,
    );
  }

  @override
  Future<List<ConversationModel>> getRecentConversations(
    String currentUserId,
  ) async {
    bindUser(currentUserId);
    connectWebSocketIfNeeded();
    try {
      final data = await _client.get('/api/chat/conversations');
      if (data is List) {
        final list = data
            .map(
              (item) =>
                  ConversationModel.fromJson(item as Map<String, dynamic>),
            )
            .toList();
        if (LocalChatDb.instance.isInitialized) {
          await LocalChatDb.instance.saveConversations(currentUserId, list);
        }
        return list;
      }
    } catch (e) {
      debugPrint('网络拉取最近会话异常，降级读取本地 SQLite 缓存: $e');
    }

    if (LocalChatDb.instance.isInitialized) {
      return await LocalChatDb.instance.getRecentConversations(currentUserId);
    }
    return [];
  }

  @override
  Future<List<UserModel>> getAllContacts(String currentUserId) async {
    bindUser(currentUserId);
    final data = await _client.get('/api/user/contacts');
    if (data is List) {
      return data
          .map((item) => UserModel.fromJson(item as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  @override
  Future<List<UserModel>> refreshContactsFromDatabase(
    String currentUserId,
  ) async {
    return await getAllContacts(currentUserId);
  }

  @override
  Future<List<MessageModel>> getMessages(
    String currentUserId,
    String partnerId,
  ) {
    return getMessagesByCursor(currentUserId, partnerId, limit: 100);
  }

  @override
  Future<List<MessageModel>> getMessagesByCursor(
    String currentUserId,
    String partnerId, {
    int? beforeSeq,
    int limit = 30,
  }) async {
    bindUser(currentUserId);
    try {
      final data = await _client.get(
        '/api/chat/messages/$partnerId',
        queryParams: {
          'limit': limit,
          if (beforeSeq != null && beforeSeq > 0) 'beforeSeq': beforeSeq,
        },
      );
      if (data is List) {
        final messages = data
            .map((item) => MessageModel.fromJson(item as Map<String, dynamic>))
            .toList();
        if (LocalChatDb.instance.isInitialized) {
          await LocalChatDb.instance.saveMessages(currentUserId, messages);
        }
        return messages;
      }
    } catch (e) {
      debugPrint('网络拉取历史消息异常，降级读取本地 SQLite 缓存: $e');
    }

    if (LocalChatDb.instance.isInitialized) {
      return await LocalChatDb.instance.getMessagesByCursor(
        currentUserId,
        partnerId,
        beforeSeq: beforeSeq,
        limit: limit,
      );
    }
    return [];
  }

  @override
  Future<MessageSyncPage> syncMessages(
    String currentUserId,
    String partnerId, {
    int afterSeq = 0,
    int limit = 100,
  }) async {
    bindUser(currentUserId);
    final data = await _client.get(
      '/api/chat/messages/$partnerId/sync',
      queryParams: {'afterSeq': afterSeq, 'limit': limit},
    );
    if (data is Map<String, dynamic>) {
      final page = MessageSyncPage.fromJson(data);
      if (LocalChatDb.instance.isInitialized && page.messages.isNotEmpty) {
        await LocalChatDb.instance.saveMessages(currentUserId, page.messages);
      }
      return page;
    }
    throw Exception('增量同步消息失败: 服务端返回非标准对象');
  }

  @override
  Future<ChatWorkspaceSync> syncWorkspace(
    String currentUserId, {
    DateTime? updatedAfter,
  }) async {
    bindUser(currentUserId);
    final data = await _client.get(
      '/api/chat/sync',
      queryParams: {
        if (updatedAfter != null)
          'updatedAfter': updatedAfter.toIso8601String(),
      },
    );
    if (data is Map<String, dynamic>) {
      final sync = ChatWorkspaceSync.fromJson(data);
      if (LocalChatDb.instance.isInitialized && sync.conversations.isNotEmpty) {
        await LocalChatDb.instance.saveConversations(
          currentUserId,
          sync.conversations,
        );
      }
      return sync;
    }
    throw Exception('同步会话工作区失败: 服务端返回非标准对象');
  }

  @override
  Future<MessageModel> sendMessage(MessageModel message) async {
    bindUser(message.senderId);
    // 1. 发送前先落盘本地 SQLite (状态为 sending)
    if (LocalChatDb.instance.isInitialized) {
      await LocalChatDb.instance.saveMessage(message.senderId, message);
    }

    final body = {
      'clientMsgId': message.clientMsgId,
      'receiverId': message.receiverId,
      'content': message.content,
      'msgType': message.msgType.name.toUpperCase(),
      'fileName': message.fileName,
      'fileSize': message.fileSize,
    };

    try {
      final data = await _client.post('/api/chat/send', body: body);
      if (data is Map<String, dynamic>) {
        final savedMessage = MessageModel.fromJson(data)
            .copyWith(status: MessageStatus.success);
        // 2. 成功后更新本地 SQLite 状态与服务端分配的 id / pairKey / seq
        if (LocalChatDb.instance.isInitialized) {
          await LocalChatDb.instance.updateMessageAck(
            message.senderId,
            message.clientMsgId,
            serverId: savedMessage.id,
            pairKey: savedMessage.pairKey,
            seq: savedMessage.seq,
            timestamp: savedMessage.timestamp,
          );
        }
        _messageStreamController.add(savedMessage);
        return savedMessage;
      }
      throw Exception('发送消息失败: 服务端返回非标准对象');
    } catch (e) {
      // 3. 网络异常失败时标记本地状态为 failed
      if (LocalChatDb.instance.isInitialized) {
        await LocalChatDb.instance.updateMessageStatus(
          message.senderId,
          message.clientMsgId,
          MessageStatus.failed,
        );
      }
      rethrow;
    }
  }

  @override
  Future<Map<String, dynamic>> uploadFile(
    String filePath, {
    String? customFileName,
  }) async {
    final result = await _client.uploadMultipartFile(
      '/api/chat/upload',
      filePath,
      customFileName: customFileName,
    );
    if (result['url'] != null) {
      result['url'] = _client.resolveStaticUrl(result['url'] as String);
    }
    return result;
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
    bindUser(currentUserId);
    try {
      await _client.post(
        '/api/chat/read/$partnerId',
        body: upToSeq != null ? {'upToSeq': upToSeq} : null,
      );
      if (LocalChatDb.instance.isInitialized &&
          upToSeq != null &&
          upToSeq > 0) {
        await LocalChatDb.instance.markMessagesReadUpTo(
          currentUserId,
          partnerId,
          upToSeq,
          outgoing: false,
        );
      }
    } catch (_) {}
  }

  @override
  Future<void> clearChatHistory(String currentUserId, String partnerId) async {
    bindUser(currentUserId);
    // 1. 删除服务端数据库中的双向消息明细与会话索引
    await _client.delete('/api/chat/conversation/$partnerId');

    // 2. 同步清理本地 SQLite 离线缓存
    if (LocalChatDb.instance.isInitialized) {
      await LocalChatDb.instance.deleteMessages(currentUserId, partnerId);
      await LocalChatDb.instance.deleteConversation(currentUserId, partnerId);
    }
  }

  void dispose() {
    _wsMessageSub?.cancel();
    _wsAckSub?.cancel();
    _wsReadReceiptSub?.cancel();
    _wsTransport.dispose();
    _messageStreamController.close();
  }
}
