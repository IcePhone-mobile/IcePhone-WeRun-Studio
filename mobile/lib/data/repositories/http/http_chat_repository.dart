import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/core/storage/local_chat_db.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/chat_repository.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

/// 基于真实 HTTP 与 WebSocket 的单聊即时通讯仓储实现
class HttpChatRepository implements IChatRepository {
  final ApiClient _client;
  final StreamController<MessageModel> _messageStreamController =
      StreamController<MessageModel>.broadcast();

  WebSocketChannel? _wsChannel;
  Timer? _heartbeatTimer;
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
      final uri = Uri.parse('$wsHost/ws/chat?token=$token');
      _wsChannel = WebSocketChannel.connect(uri);

      _wsChannel!.stream.listen(
        (data) {
          _handleWsMessage(data);
        },
        onError: (err) {
          debugPrint('WebSocket 出错: $err');
          _reconnectAfterDelay();
        },
        onDone: () {
          debugPrint('WebSocket 连接关闭');
          _reconnectAfterDelay();
        },
      );

      // 启动心跳保活 (每 25 秒一次 PING)
      _heartbeatTimer?.cancel();
      _heartbeatTimer = Timer.periodic(const Duration(seconds: 25), (_) {
        sendWsPing();
      });
    } catch (e) {
      debugPrint('WebSocket 连接异常: $e');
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
          final message =
              MessageModel.fromJson(msgData).copyWith(status: MessageStatus.success);
          if (LocalChatDb.instance.isInitialized && message.receiverId.isNotEmpty) {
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

  void _disconnectWebSocket() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _wsChannel?.sink.close();
    _wsChannel = null;
  }

  void _reconnectAfterDelay() {
    _heartbeatTimer?.cancel();
    _wsChannel = null;
    Future.delayed(const Duration(seconds: 5), () {
      if (_connectedToken == _client.token && _client.token != null) {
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
  Future<List<ConversationModel>> getRecentConversations(String currentUserId) async {
    connectWebSocketIfNeeded();
    try {
      final data = await _client.get('/api/chat/conversations');
      if (data is List) {
        final list = data
            .map((item) => ConversationModel.fromJson(item as Map<String, dynamic>))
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
  Future<List<UserModel>> refreshContactsFromDatabase(String currentUserId) async {
    return await getAllContacts(currentUserId);
  }

  @override
  Future<List<MessageModel>> getMessages(String currentUserId, String partnerId) async {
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
        final savedMessage =
            MessageModel.fromJson(data).copyWith(status: MessageStatus.success);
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
  Future<Map<String, dynamic>> uploadFile(String filePath, {String? customFileName}) async {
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

  void dispose() {
    _disconnectWebSocket();
    _messageStreamController.close();
  }
}
