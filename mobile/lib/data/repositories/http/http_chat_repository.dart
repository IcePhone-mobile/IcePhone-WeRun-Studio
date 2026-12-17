import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/core/storage/local_chat_db.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/chat_repository.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// 基于真实 HTTP 与 WebSocket 的单聊即时通讯仓储实现
class HttpChatRepository implements IChatRepository {
  final ApiClient _client;
  final StreamController<MessageModel> _messageStreamController =
      StreamController<MessageModel>.broadcast();

  WebSocketChannel? _wsChannel;
  Timer? _heartbeatTimer;
  Timer? _reconnectTimer;
  int _socketGeneration = 0;
  String? _connectedToken;

  HttpChatRepository({ApiClient? apiClient})
    : _client = apiClient ?? ApiClient.instance;

  @override
  Stream<MessageModel> get messageStream => _messageStreamController.stream;

  void connectWebSocketIfNeeded() {
    final token = _client.token;
    if (token == null || token.isEmpty) return;
    if (_wsChannel != null && _connectedToken == token) return;

    _disconnectWebSocket();
    _connectedToken = token;

    try {
      final wsHost = _resolveWsHost();
      final uri = Uri.parse('$wsHost/ws/chat');
      final channel = kIsWeb
          ? WebSocketChannel.connect(
              uri.replace(queryParameters: {'token': token}),
            )
          : IOWebSocketChannel.connect(
              uri,
              headers: {'Authorization': 'Bearer $token'},
            );
      _wsChannel = channel;
      channel.stream.listen(
        (data) {
          if (identical(_wsChannel, channel)) _handleWsMessage(data);
        },
        onError: (Object _) => _reconnectAfterDelay(channel),
        onDone: () => _reconnectAfterDelay(channel),
      );

      // 启动心跳保活 (每 25 秒一次 PING)
      _heartbeatTimer?.cancel();
      _heartbeatTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        sendWsPing();
      });
    } catch (e) {
      debugPrint('WebSocket 连接异常');
    }
  }

  void _handleWsMessage(dynamic data) {
    try {
      final text = data is String ? data : utf8.decode(data as List<int>);
      final map = jsonDecode(text) as Map<String, dynamic>;
      final event = map['event'] as String?;

      if (event == 'MESSAGE') {
        final msgData = map['data'] as Map<String, dynamic>?;
        if (msgData != null) {
          final message = MessageModel.fromJson(msgData)
              .copyWith(status: MessageStatus.success);
          if (LocalChatDb.instance.isInitialized &&
              message.receiverId.isNotEmpty) {
            LocalChatDb.instance.saveMessage(message.receiverId, message);
          }
          _messageStreamController.add(message);
        }
      }
    } catch (e) {
      debugPrint('解析 WebSocket 下行报文异常: $e');
    }
  }

  void sendWsPing() {
    if (_wsChannel != null) {
      try {
        _wsChannel!.sink.add(jsonEncode({'action': 'PING'}));
      } catch (_) {}
    }
  }

  void closeRealtimeConnection() => _disconnectWebSocket();

  void _disconnectWebSocket() {
    ++_socketGeneration;
    _reconnectTimer?.cancel();
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    final channel = _wsChannel;
    _wsChannel = null;
    _connectedToken = null;
    channel?.sink.close();
  }

  void _reconnectAfterDelay(WebSocketChannel channel) {
    if (!identical(_wsChannel, channel)) return;
    _heartbeatTimer?.cancel();
    _wsChannel = null;
    final socketGeneration = _socketGeneration;
    final sessionGeneration = _client.sessionGeneration;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(seconds: 5), () async {
      if (socketGeneration != _socketGeneration ||
          _client.token == null ||
          sessionGeneration != _client.sessionGeneration) {
        return;
      }
      if (_client.token == _connectedToken) {
        try {
          // A policy close or a failed handshake may mean the Access Token expired.
          await _client.get('/api/user/me');
        } catch (_) {
          // The HTTP client owns refresh and confirmed session expiry.
        }
      }
      if (socketGeneration == _socketGeneration &&
          sessionGeneration == _client.sessionGeneration) {
        connectWebSocketIfNeeded();
      }
    });
  }

  String _resolveWsHost() {
    final httpBase = _client.baseUrl;
    if (httpBase.startsWith('https://')) {
      return 'wss://${httpBase.substring(8)}';
    } else if (httpBase.startsWith('http://')) {
      return 'ws://${httpBase.substring(7)}';
    }
    if (kIsWeb) return 'ws://localhost:8088';
    if (Platform.isAndroid) return 'ws://10.0.2.2:8088';
    return 'ws://localhost:8088';
  }

  @override
  Future<List<ConversationModel>> getRecentConversations(
    String currentUserId,
  ) async {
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
  ) async {
    try {
      final data = await _client.get(
        '/api/chat/messages/$partnerId',
        queryParams: {'page': 1, 'size': 100},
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
      return await LocalChatDb.instance.getMessages(currentUserId, partnerId);
    }
    return [];
  }

  @override
  Future<MessageModel> sendMessage(MessageModel message) async {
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
        // 2. 成功后更新本地 SQLite 状态与正式服务端分配的 ID
        if (LocalChatDb.instance.isInitialized) {
          await LocalChatDb.instance.updateMessageStatus(
            message.senderId,
            message.clientMsgId,
            MessageStatus.success,
            newId: savedMessage.id,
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
  Future<void> markAsRead(String currentUserId, String partnerId) async {
    try {
      await _client.post('/api/chat/read/$partnerId');
    } catch (_) {}
  }

  @override
  Future<void> clearChatHistory(String currentUserId, String partnerId) async {
    // 1. 删除服务端数据库中的双向消息明细与会话索引
    await _client.delete('/api/chat/conversation/$partnerId');

    // 2. 同步清理本地 SQLite 离线缓存
    if (LocalChatDb.instance.isInitialized) {
      await LocalChatDb.instance.deleteMessages(currentUserId, partnerId);
      await LocalChatDb.instance.deleteConversation(currentUserId, partnerId);
    }
  }

  void dispose() {
    _disconnectWebSocket();
    _messageStreamController.close();
  }
}
