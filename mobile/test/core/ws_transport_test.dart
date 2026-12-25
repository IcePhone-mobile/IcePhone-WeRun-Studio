import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/repositories/http/ws_transport.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class _FakeWebSocketSink implements WebSocketSink {
  final List<String> sent = [];
  bool closed = false;
  final Completer<void> _doneCompleter = Completer<void>();

  @override
  void add(dynamic data) {
    if (closed) throw StateError('sink already closed');
    sent.add(data.toString());
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future<void> addStream(Stream<dynamic> stream) async {
    await for (final item in stream) {
      add(item);
    }
  }

  @override
  Future<void> close([int? closeCode, String? closeReason]) async {
    closed = true;
    if (!_doneCompleter.isCompleted) {
      _doneCompleter.complete();
    }
  }

  @override
  Future<void> get done => _doneCompleter.future;
}

class _FakeWebSocketChannel extends Fake implements WebSocketChannel {
  _FakeWebSocketChannel()
    : _incoming = StreamController<dynamic>.broadcast(),
      _sink = _FakeWebSocketSink();

  final StreamController<dynamic> _incoming;
  final _FakeWebSocketSink _sink;
  final Completer<void> _readyCompleter = Completer<void>();

  void completeReady() {
    if (!_readyCompleter.isCompleted) {
      _readyCompleter.complete();
    }
  }

  void failReady(Object error) {
    if (!_readyCompleter.isCompleted) {
      _readyCompleter.completeError(error);
    }
  }

  void emitJson(Map<String, dynamic> payload) {
    _incoming.add(jsonEncode(payload));
  }

  Future<void> serverClose() async {
    await _incoming.close();
  }

  List<String> get sentFrames => _sink.sent;
  bool get isSinkClosed => _sink.closed;

  @override
  int? get closeCode => null;

  @override
  String? get closeReason => null;

  @override
  String? get protocol => null;

  @override
  Future<void> get ready => _readyCompleter.future;

  @override
  WebSocketSink get sink => _sink;

  @override
  Stream<dynamic> get stream => _incoming.stream;
}

Future<void> _flush() => Future<void>.delayed(const Duration(milliseconds: 5));

void main() {
  group('WsTransport 传输层状态机与协议解析', () {
    test('指数退避按 1s -> 2s -> 4s -> 8s -> 16s -> 30s 上限计算', () {
      final transport = WsTransport(
        tokenProvider: () => 'tok',
        wsUriResolver: () => Uri.parse('ws://example.test/ws/chat'),
      );
      addTearDown(transport.dispose);

      expect(transport.computeReconnectDelay(0), const Duration(seconds: 1));
      expect(transport.computeReconnectDelay(1), const Duration(seconds: 2));
      expect(transport.computeReconnectDelay(2), const Duration(seconds: 4));
      expect(transport.computeReconnectDelay(3), const Duration(seconds: 8));
      expect(transport.computeReconnectDelay(4), const Duration(seconds: 16));
      expect(transport.computeReconnectDelay(5), const Duration(seconds: 30));
      expect(transport.computeReconnectDelay(10), const Duration(seconds: 30));
    });

    test('连接状态切换并在 ready 后发送初始 PING', () async {
      final channels = <_FakeWebSocketChannel>[];
      final states = <WsConnectionState>[];
      final transport = WsTransport(
        tokenProvider: () => 'token-1',
        wsUriResolver: () => Uri.parse('ws://example.test/ws/chat'),
        heartbeatInterval: const Duration(seconds: 60),
        pongTimeout: const Duration(seconds: 60),
        channelFactory: (_, _) {
          final ch = _FakeWebSocketChannel();
          channels.add(ch);
          return ch;
        },
      );
      addTearDown(transport.dispose);
      transport.connectionStateStream.listen(states.add);

      transport.connect();
      expect(transport.state, WsConnectionState.connecting);
      expect(channels, hasLength(1));

      channels.first.completeReady();
      await _flush();

      expect(transport.state, WsConnectionState.connected);
      expect(states, [
        WsConnectionState.connecting,
        WsConnectionState.connected,
      ]);
      expect(channels.first.sentFrames, hasLength(1));
      expect(jsonDecode(channels.first.sentFrames.single), {'action': 'PING'});
    });

    test('完整解析 MESSAGE / ACK / READ_RECEIPT / ERROR 事件', () async {
      final channel = _FakeWebSocketChannel();
      final transport = WsTransport(
        tokenProvider: () => 'token-1',
        wsUriResolver: () => Uri.parse('ws://example.test/ws/chat'),
        heartbeatInterval: const Duration(seconds: 60),
        pongTimeout: const Duration(seconds: 60),
        channelFactory: (_, _) => channel,
      );
      addTearDown(transport.dispose);

      final messages = <MessageModel>[];
      final acks = <ChatAckEvent>[];
      final receipts = <ChatReadReceiptEvent>[];
      final errors = <WsErrorEvent>[];
      transport.messageStream.listen(messages.add);
      transport.ackStream.listen(acks.add);
      transport.readReceiptStream.listen(receipts.add);
      transport.errorStream.listen(errors.add);

      transport.connect();
      channel.completeReady();
      await _flush();

      channel.emitJson({
        'event': 'MESSAGE',
        'pairKey': 'u1#u2',
        'seq': 12,
        'data': {
          'id': 'm12',
          'clientMsgId': 'c12',
          'senderId': 'u2',
          'receiverId': 'u1',
          'content': '你好',
          'msgType': 'TEXT',
          'timestamp': '2026-12-25T10:00:00.000',
        },
      });
      channel.emitJson({
        'event': 'ACK',
        'clientMsgId': 'c13',
        'id': 'm13',
        'pairKey': 'u1#u2',
        'seq': 13,
        'status': 'SUCCESS',
        'timestamp': '2026-12-25T10:00:01.000',
      });
      channel.emitJson({
        'event': 'READ_RECEIPT',
        'pairKey': 'u1#u2',
        'peerId': 'u2',
        'upToSeq': 13,
        'timestamp': '2026-12-25T10:00:02.000',
      });
      channel.emitJson({
        'event': 'ERROR',
        'code': 400,
        'clientMsgId': 'c14',
        'message': '不能给自己发送消息',
        'timestamp': '2026-12-25T10:00:03.000',
      });
      await _flush();

      expect(messages.single.id, 'm12');
      expect(messages.single.pairKey, 'u1#u2');
      expect(messages.single.seq, 12);
      expect(acks.single.isSuccess, isTrue);
      expect(acks.single.seq, 13);
      expect(receipts.single.peerId, 'u2');
      expect(receipts.single.upToSeq, 13);
      expect(errors.single.code, 400);
      expect(errors.single.clientMsgId, 'c14');
    });

    test('PONG 超时主动断开并按退避重连，收到有效帧后重置退避计数', () async {
      final channels = <_FakeWebSocketChannel>[];
      final transport = WsTransport(
        tokenProvider: () => 'token-1',
        wsUriResolver: () => Uri.parse('ws://example.test/ws/chat'),
        heartbeatInterval: const Duration(seconds: 60),
        pongTimeout: const Duration(milliseconds: 30),
        initialReconnectDelay: const Duration(milliseconds: 25),
        maxReconnectDelay: const Duration(milliseconds: 100),
        channelFactory: (_, _) {
          final ch = _FakeWebSocketChannel();
          channels.add(ch);
          return ch;
        },
      );
      addTearDown(transport.dispose);

      transport.connect();
      channels.first.completeReady();
      // 等待 pong 超时关闭 + 第 1 次重连触发
      await Future<void>.delayed(const Duration(milliseconds: 90));

      expect(channels.first.isSinkClosed, isTrue);
      expect(channels.length, greaterThanOrEqualTo(2));
      expect(transport.reconnectAttempts, greaterThanOrEqualTo(1));

      channels[1].completeReady();
      channels[1].emitJson({'event': 'PONG'});
      await _flush();

      expect(transport.state, WsConnectionState.connected);
      expect(transport.reconnectAttempts, 0);
    });

    test('disconnect 立即取消重连并关闭连接', () async {
      final channels = <_FakeWebSocketChannel>[];
      final transport = WsTransport(
        tokenProvider: () => 'token-1',
        wsUriResolver: () => Uri.parse('ws://example.test/ws/chat'),
        heartbeatInterval: const Duration(seconds: 60),
        pongTimeout: const Duration(seconds: 60),
        initialReconnectDelay: const Duration(milliseconds: 25),
        channelFactory: (_, _) {
          final ch = _FakeWebSocketChannel();
          channels.add(ch);
          return ch;
        },
      );
      addTearDown(transport.dispose);

      transport.connect();
      channels.first.completeReady();
      await _flush();
      await channels.first.serverClose();
      transport.disconnect();
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(transport.state, WsConnectionState.disconnected);
      expect(channels, hasLength(1));
    });

    test('sendMessagePacket 与 sendReadPacket 输出标准信令格式', () async {
      final channel = _FakeWebSocketChannel();
      final transport = WsTransport(
        tokenProvider: () => 'token-1',
        wsUriResolver: () => Uri.parse('ws://example.test/ws/chat'),
        heartbeatInterval: const Duration(seconds: 60),
        pongTimeout: const Duration(seconds: 60),
        channelFactory: (_, _) => channel,
      );
      addTearDown(transport.dispose);

      transport.connect();
      channel.completeReady();
      await _flush();
      channel.sentFrames.clear();

      expect(
        transport.sendMessagePacket(
          clientMsgId: 'c1',
          receiverId: 'u2',
          content: 'hi',
          msgType: MessageType.text,
        ),
        isTrue,
      );
      expect(transport.sendReadPacket('u2', upToSeq: 7), isTrue);

      expect(jsonDecode(channel.sentFrames[0]), {
        'action': 'SEND',
        'clientMsgId': 'c1',
        'receiverId': 'u2',
        'content': 'hi',
        'msgType': 'TEXT',
      });
      expect(jsonDecode(channel.sentFrames[1]), {
        'action': 'READ',
        'peerId': 'u2',
        'upToSeq': 7,
      });
    });
  });
}
