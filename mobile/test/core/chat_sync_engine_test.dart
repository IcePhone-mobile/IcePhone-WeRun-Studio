import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/network/api_exception.dart';
import 'package:icephone_mobile/core/sync/chat_sync_engine.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/chat_repository.dart';

class _FakeRealtimeChatRepo implements IChatRepository, IRealtimeChatRepository {
  final StreamController<MessageModel> _msgCtrl =
      StreamController<MessageModel>.broadcast();
  final StreamController<WsConnectionState> _stateCtrl =
      StreamController<WsConnectionState>.broadcast();
  final StreamController<ChatAckEvent> _ackCtrl =
      StreamController<ChatAckEvent>.broadcast();
  final StreamController<ChatReadReceiptEvent> _receiptCtrl =
      StreamController<ChatReadReceiptEvent>.broadcast();
  final StreamController<WsErrorEvent> _errorCtrl =
      StreamController<WsErrorEvent>.broadcast();

  WsConnectionState state = WsConnectionState.connected;
  bool sendViaWsResult = true;
  int wsSendCalls = 0;
  int httpSendCalls = 0;
  int wsReadCalls = 0;
  int? lastWsReadSeq;
  int httpReadCalls = 0;
  int? lastHttpReadSeq;
  int workspaceSyncCalls = 0;
  final List<int> syncAfterSeqs = [];
  Map<int, MessageSyncPage> syncPagesByAfterSeq = {};
  List<ConversationModel> workspaceConversations = [];
  MessageModel? httpSendResponse;

  void setConnectionState(WsConnectionState next) {
    state = next;
    _stateCtrl.add(next);
  }

  void emitAck(ChatAckEvent ack) => _ackCtrl.add(ack);
  void emitError(WsErrorEvent err) => _errorCtrl.add(err);
  void emitReceipt(ChatReadReceiptEvent receipt) => _receiptCtrl.add(receipt);

  void dispose() {
    _msgCtrl.close();
    _stateCtrl.close();
    _ackCtrl.close();
    _receiptCtrl.close();
    _errorCtrl.close();
  }

  @override
  WsConnectionState get connectionState => state;

  @override
  Stream<WsConnectionState> get connectionStateStream => _stateCtrl.stream;

  @override
  Stream<ChatAckEvent> get ackStream => _ackCtrl.stream;

  @override
  Stream<ChatReadReceiptEvent> get readReceiptStream => _receiptCtrl.stream;

  @override
  Stream<WsErrorEvent> get errorStream => _errorCtrl.stream;

  @override
  Stream<MessageModel> get messageStream => _msgCtrl.stream;

  @override
  void bindUser(String userId) {}

  @override
  void connectWebSocketIfNeeded() {}

  @override
  void closeRealtimeConnection() {}

  @override
  bool sendMessageViaRealtime(MessageModel message) {
    wsSendCalls += 1;
    return sendViaWsResult;
  }

  @override
  bool sendReadViaRealtime(String peerId, {int? upToSeq}) {
    wsReadCalls += 1;
    lastWsReadSeq = upToSeq;
    return state == WsConnectionState.connected;
  }

  @override
  Future<MessageModel> sendMessage(MessageModel message) async {
    httpSendCalls += 1;
    return httpSendResponse ??
        message.copyWith(id: 'http_srv_1', seq: 99, status: MessageStatus.success);
  }

  @override
  Future<MessageSyncPage> syncMessages(
    String currentUserId,
    String partnerId, {
    int afterSeq = 0,
    int limit = 100,
  }) async {
    syncAfterSeqs.add(afterSeq);
    return syncPagesByAfterSeq[afterSeq] ??
        MessageSyncPage(
          messages: const [],
          hasMore: false,
          nextAfterSeq: afterSeq,
          latestSeq: afterSeq,
          clearedSeq: 0,
        );
  }

  @override
  Future<ChatWorkspaceSync> syncWorkspace(
    String currentUserId, {
    DateTime? updatedAfter,
  }) async {
    workspaceSyncCalls += 1;
    return ChatWorkspaceSync(
      serverTime: DateTime(2026, 12, 25, 10, 0),
      conversations: workspaceConversations,
      totalUnreadCount: 0,
    );
  }

  @override
  Future<void> markAsReadUpTo(
    String currentUserId,
    String partnerId, {
    int? upToSeq,
  }) async {
    httpReadCalls += 1;
    lastHttpReadSeq = upToSeq;
  }

  @override
  Future<void> clearChatHistory(String currentUserId, String partnerId) async {}

  @override
  Future<List<UserModel>> getAllContacts(String currentUserId) async => const [];

  @override
  Future<List<MessageModel>> getMessages(
    String currentUserId,
    String partnerId,
  ) async => const [];

  @override
  Future<List<MessageModel>> getMessagesByCursor(
    String currentUserId,
    String partnerId, {
    int? beforeSeq,
    int limit = 30,
  }) async => const [];

  @override
  Future<List<ConversationModel>> getRecentConversations(
    String currentUserId,
  ) async => const [];

  @override
  Future<void> markAsRead(String currentUserId, String partnerId) async {}

  @override
  Future<List<UserModel>> refreshContactsFromDatabase(
    String currentUserId,
  ) async => const [];

  @override
  Future<Map<String, dynamic>> uploadFile(
    String filePath, {
    String? customFileName,
  }) async => const {};
}

MessageModel _msg({
  required String id,
  required String clientMsgId,
  required String senderId,
  required String receiverId,
  int? seq,
  String content = 'hello',
}) {
  return MessageModel(
    id: id,
    clientMsgId: clientMsgId,
    pairKey: 'u1:u2',
    seq: seq,
    senderId: senderId,
    receiverId: receiverId,
    content: content,
    status: MessageStatus.sending,
    timestamp: DateTime(2026, 12, 25, 10, 0),
  );
}

void main() {
  group('ChatSyncEngine 核心同步策略', () {
    test('WS 已连接时优先走 WS 并由 ACK 确认，不触发 HTTP 回退', () async {
      final repo = _FakeRealtimeChatRepo();
      final engine = ChatSyncEngine(
        chatRepository: repo,
        ackTimeout: const Duration(milliseconds: 200),
      );
      addTearDown(() {
        engine.dispose();
        repo.dispose();
      });

      engine.start('u1');
      final future = engine.sendMessage(
        _msg(id: 'tmp_1', clientMsgId: 'c1', senderId: 'u1', receiverId: 'u2'),
      );
      repo.emitAck(
        ChatAckEvent(
          clientMsgId: 'c1',
          id: 'srv_1',
          pairKey: 'u1:u2',
          seq: 11,
          status: 'SUCCESS',
          timestamp: DateTime(2026, 12, 25, 10, 0, 1),
        ),
      );

      final result = await future;
      expect(result.id, 'srv_1');
      expect(result.seq, 11);
      expect(result.status, MessageStatus.success);
      expect(repo.wsSendCalls, 1);
      expect(repo.httpSendCalls, 0);
      expect(engine.knownMaxSeq('u2'), 11);
    });

    test('WS 返回 400 业务 ERROR 时立即失败，不做无意义 HTTP 重试', () async {
      final repo = _FakeRealtimeChatRepo();
      final engine = ChatSyncEngine(
        chatRepository: repo,
        ackTimeout: const Duration(milliseconds: 200),
      );
      addTearDown(() {
        engine.dispose();
        repo.dispose();
      });

      engine.start('u1');
      final future = engine.sendMessage(
        _msg(id: 'tmp_2', clientMsgId: 'c2', senderId: 'u1', receiverId: 'u1'),
      );
      repo.emitError(
        WsErrorEvent(
          code: 400,
          clientMsgId: 'c2',
          message: '不能给自己发送消息',
          timestamp: DateTime(2026, 12, 25, 10, 0, 2),
        ),
      );

      await expectLater(
        future,
        throwsA(isA<ApiException>().having((e) => e.code, 'code', 400)),
      );
      expect(repo.wsSendCalls, 1);
      expect(repo.httpSendCalls, 0);
    });

    test('WS ACK 超时后自动回退幂等 HTTP 发送', () async {
      final repo = _FakeRealtimeChatRepo();
      final engine = ChatSyncEngine(
        chatRepository: repo,
        ackTimeout: const Duration(milliseconds: 30),
      );
      addTearDown(() {
        engine.dispose();
        repo.dispose();
      });

      engine.start('u1');
      final result = await engine.sendMessage(
        _msg(id: 'tmp_3', clientMsgId: 'c3', senderId: 'u1', receiverId: 'u2'),
      );

      expect(repo.wsSendCalls, 1);
      expect(repo.httpSendCalls, 1);
      expect(result.id, 'http_srv_1');
      expect(result.seq, 99);
    });

    test('检测到 seq 空洞时自动分页增量补齐全部缺失消息', () async {
      final repo = _FakeRealtimeChatRepo();
      final syncedBatches = <List<MessageModel>>[];
      final engine = ChatSyncEngine(
        chatRepository: repo,
        onMessagesSynced: (_, msgs) => syncedBatches.add(msgs),
      );
      addTearDown(() {
        engine.dispose();
        repo.dispose();
      });

      repo.syncPagesByAfterSeq = {
        7: MessageSyncPage(
          pairKey: 'u1:u2',
          messages: [
            _msg(id: 'm8', clientMsgId: 'c8', senderId: 'u2', receiverId: 'u1', seq: 8),
          ],
          hasMore: true,
          nextAfterSeq: 8,
          latestSeq: 10,
          clearedSeq: 0,
        ),
        8: MessageSyncPage(
          pairKey: 'u1:u2',
          messages: [
            _msg(id: 'm9', clientMsgId: 'c9', senderId: 'u2', receiverId: 'u1', seq: 9),
            _msg(id: 'm10', clientMsgId: 'c10', senderId: 'u2', receiverId: 'u1', seq: 10),
          ],
          hasMore: false,
          nextAfterSeq: 10,
          latestSeq: 10,
          clearedSeq: 0,
        ),
      };

      engine.start('u1');
      engine.recordKnownSeq('u2', 7);
      await engine.handleIncomingMessage(
        'u1',
        _msg(id: 'm10', clientMsgId: 'c10', senderId: 'u2', receiverId: 'u1', seq: 10),
      );

      expect(repo.syncAfterSeqs, [7, 8]);
      expect(syncedBatches.single.map((m) => m.seq).toList(), [8, 9, 10]);
      expect(engine.knownMaxSeq('u2'), 10);
    });

    test('重连进入 connected 自动触发工作区补偿与当前会话增量同步', () async {
      final repo = _FakeRealtimeChatRepo();
      final engine = ChatSyncEngine(chatRepository: repo);
      addTearDown(() {
        engine.dispose();
        repo.dispose();
      });

      engine.start('u1');
      engine.setActivePartner('u2');
      repo.setConnectionState(WsConnectionState.connected);
      await Future<void>.delayed(const Duration(milliseconds: 10));

      expect(repo.workspaceSyncCalls, 1);
      expect(repo.syncAfterSeqs, [0]);
      expect(engine.hasConnectedBefore, isTrue);
    });

    test('已读水位节流合并上报且不重复回退', () async {
      final repo = _FakeRealtimeChatRepo();
      final engine = ChatSyncEngine(
        chatRepository: repo,
        readThrottleDuration: const Duration(milliseconds: 30),
      );
      addTearDown(() {
        engine.dispose();
        repo.dispose();
      });

      engine.start('u1');
      engine.scheduleMarkRead('u1', 'u2', upToSeq: 5);
      engine.scheduleMarkRead('u1', 'u2', upToSeq: 8);
      engine.scheduleMarkRead('u1', 'u2', upToSeq: 6);
      await Future<void>.delayed(const Duration(milliseconds: 60));

      expect(repo.wsReadCalls, 1);
      expect(repo.lastWsReadSeq, 8);

      // 小于已上报水位不再重复发包
      engine.scheduleMarkRead('u1', 'u2', upToSeq: 7);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(repo.wsReadCalls, 1);
    });
  });
}
