import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

typedef WsChannelFactory = WebSocketChannel Function(Uri uri, String token);
typedef WsTokenProvider = String? Function();
typedef WsUriResolver = Uri Function();
typedef WsSessionGenerationProvider = int Function();
typedef WsSessionRefresher = Future<void> Function();

/// 单聊 WebSocket 传输层：维护连接状态机、PING/PONG 心跳超时与指数退避重连。
class WsTransport {
  WsTransport({
    required this._tokenProvider,
    required this._wsUriResolver,
    this._sessionGenerationProvider,
    this._sessionRefresher,
    WsChannelFactory? channelFactory,
    this.heartbeatInterval = const Duration(seconds: 25),
    this.pongTimeout = const Duration(seconds: 10),
    this.initialReconnectDelay = const Duration(seconds: 1),
    this.maxReconnectDelay = const Duration(seconds: 30),
  }) : _channelFactory = channelFactory ?? _defaultChannelFactory;

  final WsTokenProvider _tokenProvider;
  final WsUriResolver _wsUriResolver;
  final WsSessionGenerationProvider? _sessionGenerationProvider;
  final WsSessionRefresher? _sessionRefresher;
  final WsChannelFactory _channelFactory;

  final Duration heartbeatInterval;
  final Duration pongTimeout;
  final Duration initialReconnectDelay;
  final Duration maxReconnectDelay;

  final StreamController<WsConnectionState> _stateController =
      StreamController<WsConnectionState>.broadcast();
  final StreamController<MessageModel> _messageController =
      StreamController<MessageModel>.broadcast();
  final StreamController<ChatAckEvent> _ackController =
      StreamController<ChatAckEvent>.broadcast();
  final StreamController<ChatReadReceiptEvent> _readReceiptController =
      StreamController<ChatReadReceiptEvent>.broadcast();
  final StreamController<WsErrorEvent> _errorController =
      StreamController<WsErrorEvent>.broadcast();

  WsConnectionState _state = WsConnectionState.disconnected;
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Timer? _heartbeatTimer;
  Timer? _pongTimeoutTimer;
  Timer? _reconnectTimer;

  int _socketGeneration = 0;
  int _reconnectAttempts = 0;
  int? _connectedSessionGeneration;
  String? _connectedToken;
  bool _disposed = false;

  WsConnectionState get state => _state;
  int get reconnectAttempts => _reconnectAttempts;
  Stream<WsConnectionState> get connectionStateStream =>
      _stateController.stream;
  Stream<MessageModel> get messageStream => _messageController.stream;
  Stream<ChatAckEvent> get ackStream => _ackController.stream;
  Stream<ChatReadReceiptEvent> get readReceiptStream =>
      _readReceiptController.stream;
  Stream<WsErrorEvent> get errorStream => _errorController.stream;

  static WebSocketChannel _defaultChannelFactory(Uri uri, String token) {
    if (kIsWeb) {
      return WebSocketChannel.connect(
        uri.replace(queryParameters: {...uri.queryParameters, 'token': token}),
      );
    }
    return IOWebSocketChannel.connect(
      uri,
      headers: {'Authorization': 'Bearer $token'},
    );
  }

  /// 计算第 [attempt] 次重连（从 0 开始）的指数退避延迟。
  Duration computeReconnectDelay(int attempt) {
    final safeAttempt = attempt < 0 ? 0 : attempt;
    final multiplier = math.pow(2, safeAttempt).toInt();
    final rawMs = initialReconnectDelay.inMilliseconds * multiplier;
    final cappedMs = math.min(rawMs, maxReconnectDelay.inMilliseconds);
    return Duration(milliseconds: cappedMs);
  }

  void connect() {
    if (_disposed) return;
    final token = _tokenProvider();
    if (token == null || token.isEmpty) return;

    final sessionGeneration = _sessionGenerationProvider?.call() ?? 0;
    if (_channel != null &&
        _connectedToken == token &&
        _connectedSessionGeneration == sessionGeneration &&
        _state != WsConnectionState.disconnected) {
      return;
    }

    _teardownChannel(resetAttempts: true);
    final generation = _socketGeneration;
    _connectedToken = token;
    _connectedSessionGeneration = sessionGeneration;
    _setState(WsConnectionState.connecting);

    try {
      final uri = _wsUriResolver();
      final channel = _channelFactory(uri, token);
      _channel = channel;

      _subscription = channel.stream.listen(
        (data) {
          if (identical(_channel, channel)) _handleRawFrame(data);
        },
        onError: (Object _) => _handleChannelClosed(channel, generation),
        onDone: () => _handleChannelClosed(channel, generation),
        cancelOnError: false,
      );

      channel.ready.then(
        (_) {
          if (_disposed ||
              generation != _socketGeneration ||
              !identical(_channel, channel)) {
            return;
          }
          _setState(WsConnectionState.connected);
          _startHeartbeat();
          sendPing();
        },
        onError: (Object _) {
          _handleChannelClosed(channel, generation);
        },
      );
    } catch (_) {
      _channel = null;
      _setState(WsConnectionState.disconnected);
      _scheduleReconnect(generation, sessionGeneration);
    }
  }

  bool sendMessagePacket({
    required String clientMsgId,
    required String receiverId,
    required String content,
    required MessageType msgType,
    String? fileName,
    int? fileSize,
  }) {
    final payload = <String, dynamic>{
      'action': 'SEND',
      'clientMsgId': clientMsgId,
      'receiverId': receiverId,
      'content': content,
      'msgType': msgType.name.toUpperCase(),
      'fileName': ?fileName,
      'fileSize': ?fileSize,
    };
    return _sendJson(payload);
  }

  bool sendReadPacket(String peerId, {int? upToSeq}) {
    if (peerId.isEmpty) return false;
    final payload = <String, dynamic>{
      'action': 'READ',
      'peerId': peerId,
      'upToSeq': ?upToSeq,
    };
    return _sendJson(payload);
  }

  bool sendPing() {
    final channel = _channel;
    if (_disposed || channel == null) return false;
    final sent = _sendJson({'action': 'PING'});
    if (!sent) return false;

    _pongTimeoutTimer?.cancel();
    final generation = _socketGeneration;
    _pongTimeoutTimer = Timer(pongTimeout, () {
      if (_disposed ||
          generation != _socketGeneration ||
          !identical(_channel, channel)) {
        return;
      }
      _forceCloseForTimeout(channel, generation);
    });
    return true;
  }

  void disconnect() {
    _teardownChannel(resetAttempts: true);
    _connectedToken = null;
    _connectedSessionGeneration = null;
    _setState(WsConnectionState.disconnected);
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    disconnect();
    _stateController.close();
    _messageController.close();
    _ackController.close();
    _readReceiptController.close();
    _errorController.close();
  }

  bool _sendJson(Map<String, dynamic> payload) {
    final channel = _channel;
    if (_disposed || channel == null) return false;
    try {
      channel.sink.add(jsonEncode(payload));
      return true;
    } catch (_) {
      return false;
    }
  }

  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(heartbeatInterval, (_) {
      if (_disposed || _channel == null) return;
      sendPing();
    });
  }

  void _handleRawFrame(dynamic data) {
    if (_disposed) return;
    try {
      final text = data is String ? data : utf8.decode(data as List<int>);
      final map = jsonDecode(text) as Map<String, dynamic>;
      final event = (map['event'] as String?)?.toUpperCase();
      if (event == null || event.isEmpty) return;

      // 收到任意合法服务端帧即证明链路存活并已通过鉴权，重置退避计数与心跳超时。
      _pongTimeoutTimer?.cancel();
      _pongTimeoutTimer = null;
      _reconnectAttempts = 0;
      if (_state != WsConnectionState.connected) {
        _setState(WsConnectionState.connected);
      }

      switch (event) {
        case 'PONG':
          break;
        case 'MESSAGE':
          final rawData = map['data'];
          if (rawData is Map<String, dynamic>) {
            final merged = <String, dynamic>{
              ...rawData,
              if (rawData['pairKey'] == null && map['pairKey'] != null)
                'pairKey': map['pairKey'],
              if (rawData['seq'] == null && map['seq'] != null)
                'seq': map['seq'],
            };
            final message = MessageModel.fromJson(merged)
                .copyWith(status: MessageStatus.success);
            _messageController.add(message);
          }
          break;
        case 'ACK':
          _ackController.add(ChatAckEvent.fromJson(map));
          break;
        case 'READ_RECEIPT':
          _readReceiptController.add(ChatReadReceiptEvent.fromJson(map));
          break;
        case 'ERROR':
          _errorController.add(WsErrorEvent.fromJson(map));
          break;
        default:
          break;
      }
    } catch (e) {
      debugPrint('解析 WebSocket 下行报文异常: $e');
    }
  }

  void _forceCloseForTimeout(WebSocketChannel channel, int generation) {
    if (!identical(_channel, channel)) return;
    final sessionGeneration = _connectedSessionGeneration ?? 0;
    _cancelTimers(cancelReconnect: false);
    final sub = _subscription;
    _subscription = null;
    _channel = null;
    _setState(WsConnectionState.disconnected);
    sub?.cancel();
    channel.sink.close();
    _scheduleReconnect(generation, sessionGeneration);
  }

  void _handleChannelClosed(WebSocketChannel channel, int generation) {
    if (_disposed || !identical(_channel, channel)) return;
    final sessionGeneration = _connectedSessionGeneration ?? 0;
    _cancelTimers(cancelReconnect: false);
    final sub = _subscription;
    _subscription = null;
    _channel = null;
    _setState(WsConnectionState.disconnected);
    sub?.cancel();
    _scheduleReconnect(generation, sessionGeneration);
  }

  void _scheduleReconnect(int socketGeneration, int sessionGeneration) {
    if (_disposed || socketGeneration != _socketGeneration) return;
    final currentToken = _tokenProvider();
    if (currentToken == null || currentToken.isEmpty) return;

    final delay = computeReconnectDelay(_reconnectAttempts);
    _reconnectAttempts += 1;

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(delay, () async {
      if (_disposed || socketGeneration != _socketGeneration) return;
      final tokenNow = _tokenProvider();
      if (tokenNow == null || tokenNow.isEmpty) return;
      final sessionNow = _sessionGenerationProvider?.call() ?? 0;
      if (sessionNow != sessionGeneration) return;

      if (tokenNow == _connectedToken && _sessionRefresher != null) {
        try {
          await _sessionRefresher();
        } catch (_) {
          // 会话续期失败或过期由 HTTP 客户端统一处理。
        }
      }

      if (_disposed || socketGeneration != _socketGeneration) return;
      final tokenAfter = _tokenProvider();
      final sessionAfter = _sessionGenerationProvider?.call() ?? 0;
      if (tokenAfter == null ||
          tokenAfter.isEmpty ||
          sessionAfter != sessionGeneration) {
        return;
      }

      _connectAfterBackoff(tokenAfter, sessionAfter);
    });
  }

  void _connectAfterBackoff(String token, int sessionGeneration) {
    // 保留 _reconnectAttempts，直至收到服务端有效帧后才清零，防止抖动连接无限快速重连。
    _teardownChannel(resetAttempts: false);
    final generation = _socketGeneration;
    _connectedToken = token;
    _connectedSessionGeneration = sessionGeneration;
    _setState(WsConnectionState.connecting);

    try {
      final uri = _wsUriResolver();
      final channel = _channelFactory(uri, token);
      _channel = channel;

      _subscription = channel.stream.listen(
        (data) {
          if (identical(_channel, channel)) _handleRawFrame(data);
        },
        onError: (Object _) => _handleChannelClosed(channel, generation),
        onDone: () => _handleChannelClosed(channel, generation),
        cancelOnError: false,
      );

      channel.ready.then(
        (_) {
          if (_disposed ||
              generation != _socketGeneration ||
              !identical(_channel, channel)) {
            return;
          }
          _setState(WsConnectionState.connected);
          _startHeartbeat();
          sendPing();
        },
        onError: (Object _) {
          _handleChannelClosed(channel, generation);
        },
      );
    } catch (_) {
      _channel = null;
      _setState(WsConnectionState.disconnected);
      _scheduleReconnect(generation, sessionGeneration);
    }
  }

  void _teardownChannel({required bool resetAttempts}) {
    ++_socketGeneration;
    _cancelTimers(cancelReconnect: true);
    if (resetAttempts) {
      _reconnectAttempts = 0;
    }
    final sub = _subscription;
    _subscription = null;
    final channel = _channel;
    _channel = null;
    sub?.cancel();
    channel?.sink.close();
  }

  void _cancelTimers({required bool cancelReconnect}) {
    if (cancelReconnect) {
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
    }
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    _pongTimeoutTimer?.cancel();
    _pongTimeoutTimer = null;
  }

  void _setState(WsConnectionState next) {
    if (_disposed || _state == next) return;
    _state = next;
    _stateController.add(next);
  }
}

/// 根据 HTTP API 基地址推导 WebSocket 连接地址。
Uri resolveDefaultWsUri(String httpBaseUrl) {
  String wsHost;
  if (httpBaseUrl.startsWith('https://')) {
    wsHost = 'wss://${httpBaseUrl.substring(8)}';
  } else if (httpBaseUrl.startsWith('http://')) {
    wsHost = 'ws://${httpBaseUrl.substring(7)}';
  } else if (kIsWeb) {
    wsHost = 'ws://localhost:8088';
  } else if (Platform.isAndroid) {
    wsHost = 'ws://10.0.2.2:8088';
  } else {
    wsHost = 'ws://localhost:8088';
  }
  return Uri.parse('$wsHost/ws/chat');
}
