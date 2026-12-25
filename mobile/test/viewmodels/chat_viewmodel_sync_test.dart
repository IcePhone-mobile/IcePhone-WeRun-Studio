import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/chat_repository.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';

class _TestRealtimeRepo implements IChatRepository, IRealtimeChatRepository {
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

  final List<MessageModel> allMessages = [];
  final List<int?> requestedBeforeSeqs = [];

  void emitReceipt(ChatReadReceiptEvent receipt) => _receiptCtrl.add(receipt);

  void dispose() {
    _msgCtrl.close();
    _stateCtrl.close();
    _ackCtrl.close();
    _receiptCtrl.close();
    _errorCtrl.close();
  }

  @override
  WsConnectionState get connectionState => WsConnectionState.connected;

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
  bool sendMessageViaRealtime(MessageModel message) => true;

  @override
  bool sendReadViaRealtime(String peerId, {int? upToSeq}) => true;

  @override
  Future<List<MessageModel>> getMessagesByCursor(
    String currentUserId,
    String partnerId, {
    int? beforeSeq,
    int limit = 30,
  }) async {
    requestedBeforeSeqs.add(beforeSeq);
    final filtered = beforeSeq == null
        ? List<MessageModel>.from(allMessages)
        : allMessages.where((m) => (m.seq ?? 0) < beforeSeq).toList();
    filtered.sort((a, b) => (a.seq ?? 0).compareTo(b.seq ?? 0));
    if (filtered.length <= limit) return filtered;
    return filtered.sublist(filtered.length - limit);
  }

  @override
  Future<MessageSyncPage> syncMessages(
    String currentUserId,
    String partnerId, {
    int afterSeq = 0,
    int limit = 100,
  }) async => MessageSyncPage(
    messages: const [],
    hasMore: false,
    nextAfterSeq: afterSeq,
    latestSeq: afterSeq,
    clearedSeq: 0,
  );

  @override
  Future<ChatWorkspaceSync> syncWorkspace(
    String currentUserId, {
    DateTime? updatedAfter,
  }) async => ChatWorkspaceSync(
    serverTime: DateTime.now(),
    conversations: const [],
    totalUnreadCount: 0,
  );

  @override
  Future<List<ConversationModel>> getRecentConversations(
    String currentUserId,
  ) async => const [];

  @override
  Future<List<UserModel>> getAllContacts(String currentUserId) async => const [];

  @override
  Future<List<UserModel>> refreshContactsFromDatabase(
    String currentUserId,
  ) async => const [];

  @override
  Future<List<MessageModel>> getMessages(
    String currentUserId,
    String partnerId,
  ) => getMessagesByCursor(currentUserId, partnerId, limit: 100);

  @override
  Future<MessageModel> sendMessage(MessageModel message) async => message;

  @override
  Future<Map<String, dynamic>> uploadFile(
    String filePath, {
    String? customFileName,
  }) async => const {};

  @override
  Future<void> markAsRead(String currentUserId, String partnerId) async {}

  @override
  Future<void> markAsReadUpTo(
    String currentUserId,
    String partnerId, {
    int? upToSeq,
  }) async {}

  @override
  Future<void> clearChatHistory(String currentUserId, String partnerId) async {}
}

void main() {
  group('ChatViewModel 游标历史与已读回执', () {
    test('enterChat 拉取最新一页并支持 beforeSeq 向前翻页去重拼接', () async {
      final repo = _TestRealtimeRepo();
      for (var i = 1; i <= 45; i++) {
        repo.allMessages.add(
          MessageModel(
            id: 'm$i',
            clientMsgId: 'c$i',
            pairKey: 'u1:u2',
            seq: i,
            senderId: i.isEven ? 'u1' : 'u2',
            receiverId: i.isEven ? 'u2' : 'u1',
            content: 'msg $i',
            timestamp: DateTime(2026, 12, 25, 10, 0, i),
          ),
        );
      }
      final vm = ChatViewModel(chatRepository: repo);
      addTearDown(() {
        vm.dispose();
        repo.dispose();
      });

      await vm.enterChat('u1', 'u2');
      expect(vm.messages, hasLength(30));
      expect(vm.messages.first.seq, 16);
      expect(vm.messages.last.seq, 45);
      expect(vm.hasMoreHistory, isTrue);

      final added = await vm.loadMoreHistory('u1', 'u2');
      expect(added, 15);
      expect(repo.requestedBeforeSeqs, [null, 16]);
      expect(vm.messages, hasLength(45));
      expect(vm.messages.first.seq, 1);
      expect(vm.hasMoreHistory, isFalse);
    });

    test('收到 READ_RECEIPT 仅将水位以内的我方已发消息标记为已读', () async {
      final repo = _TestRealtimeRepo();
      repo.allMessages.addAll([
        MessageModel(
          id: 'm1',
          clientMsgId: 'c1',
          pairKey: 'u1:u2',
          seq: 1,
          senderId: 'u1',
          receiverId: 'u2',
          content: 'first',
          timestamp: DateTime(2026, 12, 25, 10, 0, 1),
        ),
        MessageModel(
          id: 'm2',
          clientMsgId: 'c2',
          pairKey: 'u1:u2',
          seq: 2,
          senderId: 'u1',
          receiverId: 'u2',
          content: 'second',
          timestamp: DateTime(2026, 12, 25, 10, 0, 2),
        ),
      ]);
      final vm = ChatViewModel(chatRepository: repo);
      addTearDown(() {
        vm.dispose();
        repo.dispose();
      });

      await vm.enterChat('u1', 'u2');
      repo.emitReceipt(
        ChatReadReceiptEvent(
          pairKey: 'u1:u2',
          peerId: 'u2',
          upToSeq: 1,
          timestamp: DateTime(2026, 12, 25, 10, 1),
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(vm.messages.first.isRead, isTrue);
      expect(vm.messages.last.isRead, isFalse);
    });

    test('禁止给自己发送消息', () async {
      final repo = _TestRealtimeRepo();
      final vm = ChatViewModel(chatRepository: repo);
      addTearDown(() {
        vm.dispose();
        repo.dispose();
      });

      await vm.sendTextMessage(
        currentUserId: 'u1',
        partnerId: 'u1',
        text: 'self message',
      );
      expect(vm.messages, isEmpty);
    });
  });
}
