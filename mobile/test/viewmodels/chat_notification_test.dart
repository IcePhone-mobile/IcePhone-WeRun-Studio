import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/notifications/chat_notification_service.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/chat_repository.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';

/// 只实现消息流与联系人查询的极简仓储，便于精确控制「对方来信」的时机
class _FakeChatRepository implements IChatRepository {
  final StreamController<MessageModel> _controller =
      StreamController<MessageModel>.broadcast();

  List<UserModel> contacts = const [];

  void emit(MessageModel message) => _controller.add(message);

  @override
  Stream<MessageModel> get messageStream => _controller.stream;

  @override
  Future<List<ConversationModel>> getRecentConversations(
    String currentUserId,
  ) async => recentConversations;

  List<ConversationModel> recentConversations = [];

  @override
  Future<List<UserModel>> getAllContacts(String currentUserId) async =>
      contacts;

  @override
  Future<List<UserModel>> refreshContactsFromDatabase(
    String currentUserId,
  ) async => contacts;

  @override
  Future<List<MessageModel>> getMessages(
    String currentUserId,
    String partnerId,
  ) async => [];

  @override
  Future<List<MessageModel>> getMessagesByCursor(
    String currentUserId,
    String partnerId, {
    int? beforeSeq,
    int limit = 30,
  }) async => [];

  @override
  Future<MessageSyncPage> syncMessages(
    String currentUserId,
    String partnerId, {
    int afterSeq = 0,
    int limit = 100,
  }) async => const MessageSyncPage(
    messages: [],
    hasMore: false,
    nextAfterSeq: 0,
    latestSeq: 0,
    clearedSeq: 0,
  );

  @override
  Future<ChatWorkspaceSync> syncWorkspace(
    String currentUserId, {
    DateTime? updatedAfter,
  }) async => ChatWorkspaceSync(
    serverTime: DateTime.now(),
    conversations: recentConversations,
    totalUnreadCount: 0,
  );

  @override
  Future<MessageModel> sendMessage(MessageModel message) async => message;

  @override
  Future<Map<String, dynamic>> uploadFile(
    String filePath, {
    String? customFileName,
  }) async => {};

  @override
  Future<void> markAsRead(String currentUserId, String partnerId) async {}

  @override
  Future<void> markAsReadUpTo(
    String currentUserId,
    String partnerId, {
    int? upToSeq,
  }) async {}

  @override
  Future<void> clearChatHistory(
    String currentUserId,
    String partnerId,
  ) async {}
}

class _FakeNotificationService implements IChatNotificationService {
  _FakeNotificationService({
    this.foreground = false,
    String? pendingOpenPartnerId,
  }) : _pending = pendingOpenPartnerId;

  bool foreground;
  String? _pending;
  final List<Map<String, String>> shown = [];
  final List<String> cancelled = [];
  final StreamController<String> _openController =
      StreamController<String>.broadcast();

  @override
  bool get isAppInForeground => foreground;

  @override
  Stream<String> get openConversationStream => _openController.stream;

  @override
  Future<void> initialize() async {}

  @override
  String? takePendingOpenPartnerId() {
    final value = _pending;
    _pending = null;
    return value;
  }

  @override
  Future<void> requestPermission() async {}

  @override
  Future<void> showChatMessage({
    required String partnerId,
    required String senderName,
    required String body,
  }) async {
    shown.add({'partnerId': partnerId, 'sender': senderName, 'body': body});
  }

  @override
  Future<void> cancelForConversation(String partnerId) async {
    cancelled.add(partnerId);
  }

  @override
  Future<void> cancelAll() async {}
}

const String _currentUserId = 'u1';
const UserModel _partner = UserModel(
  id: 'u2',
  phone: '13800000002',
  name: '张三',
  gender: UserGender.male,
  role: UserRole.student,
  organization: 'IcePhone',
);

MessageModel _incoming({
  MessageType type = MessageType.text,
  String content = '在吗？',
  String? fileName,
}) {
  return MessageModel(
    id: 'msg_${DateTime.now().microsecondsSinceEpoch}',
    clientMsgId: 'c_${DateTime.now().microsecondsSinceEpoch}',
    senderId: _partner.id,
    receiverId: _currentUserId,
    content: content,
    msgType: type,
    fileName: fileName,
    timestamp: DateTime.now(),
  );
}

Future<void> _settle() => Future<void>.delayed(Duration.zero);

void main() {
  group('聊天消息系统通知规则', () {
    late _FakeChatRepository repo;
    late _FakeNotificationService notifications;
    late ChatViewModel viewModel;

    setUp(() async {
      repo = _FakeChatRepository()..contacts = const [_partner];
      notifications = _FakeNotificationService(foreground: false);
      viewModel = ChatViewModel(
        chatRepository: repo,
        notificationService: notifications,
      );
      viewModel.startRealtimeSync(_currentUserId, periodic: false);
      await _settle();
    });

    tearDown(() {
      viewModel.dispose();
    });

    test('应用在后台时，收到消息弹系统通知并带上对方姓名与内容', () async {
      repo.emit(_incoming(content: '今晚开会'));
      await _settle();

      expect(notifications.shown, hasLength(1));
      expect(notifications.shown.single['partnerId'], _partner.id);
      expect(notifications.shown.single['sender'], _partner.name);
      expect(notifications.shown.single['body'], '今晚开会');
    });

    test('应用在前台时不弹系统通知，仅由界面更新未读红点', () async {
      notifications.foreground = true;

      repo.emit(_incoming());
      await _settle();

      expect(notifications.shown, isEmpty);
    });

    test('免打扰会话完全静默，不弹通知且不计入底部未读红点', () async {
      repo.recentConversations = [
        ConversationModel(
          id: 'conv_u2',
          partner: _partner,
          unreadCount: 3,
          updatedAt: DateTime.now(),
        ),
      ];
      await viewModel.loadConversations(_currentUserId, silent: true);
      expect(viewModel.totalUnreadCount, 3);

      await viewModel.setConversationMuted(
        _currentUserId,
        _partner.id,
        true,
      );
      expect(viewModel.totalUnreadCount, 0);

      repo.emit(_incoming());
      await _settle();

      expect(notifications.shown, isEmpty);
    });

    test('正在查看该会话时不重复提醒，并撤销该会话的旧通知', () async {
      await viewModel.enterChat(_currentUserId, _partner.id);
      expect(viewModel.activePartnerId, _partner.id);
      expect(notifications.cancelled, contains(_partner.id));

      repo.emit(_incoming());
      await _settle();

      expect(notifications.shown, isEmpty);
    });

    test('图片与文件消息使用可读的预览文案', () async {
      repo.emit(_incoming(type: MessageType.image, content: 'https://a/b.png'));
      await _settle();
      expect(notifications.shown.single['body'], '[图片]');

      repo.emit(
        _incoming(type: MessageType.file, content: 'https://a/c.pdf', fileName: '周报.pdf'),
      );
      await _settle();
      expect(notifications.shown.last['body'], '[文件] 周报.pdf');
    });

    test('点击通知会暴露待打开的会话，供外层消费一次', () async {
      viewModel.takePendingOpenPartnerId();
      notifications._openController.add(_partner.id);
      await _settle();

      expect(viewModel.pendingOpenPartnerId, _partner.id);
      expect(viewModel.takePendingOpenPartnerId(), _partner.id);
      expect(viewModel.pendingOpenPartnerId, isNull);
    });

    test('已绑定账号后清理会话会清除待打开通知，防止跨账号残留', () async {
      notifications._openController.add(_partner.id);
      await _settle();
      expect(viewModel.pendingOpenPartnerId, _partner.id);

      viewModel.clearSession(notify: false);
      expect(viewModel.pendingOpenPartnerId, isNull);
    });
  });

  group('冷启动待打开通知会话隔离', () {
    test('未绑定账号时的初始化清理会保留冷启动通知目标', () {
      final repo = _FakeChatRepository()..contacts = const [_partner];
      final notifications = _FakeNotificationService(
        pendingOpenPartnerId: _partner.id,
      );
      final vm = ChatViewModel(
        chatRepository: repo,
        notificationService: notifications,
      );
      addTearDown(vm.dispose);

      vm.clearSession(notify: false);
      expect(vm.pendingOpenPartnerId, _partner.id);

      vm.clearSession(clearPendingOpen: true);
      expect(vm.pendingOpenPartnerId, isNull);
    });
  });
}
