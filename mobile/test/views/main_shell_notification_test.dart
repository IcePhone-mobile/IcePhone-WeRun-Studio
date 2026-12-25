import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/notifications/chat_notification_service.dart';
import 'package:icephone_mobile/core/theme/app_theme.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/mock/mock_feed_repository.dart';
import 'package:icephone_mobile/data/mock/mock_meeting_repository.dart';
import 'package:icephone_mobile/data/mock/mock_member_repository.dart';
import 'package:icephone_mobile/data/mock/mock_notification_repository.dart';
import 'package:icephone_mobile/data/mock/mock_stats_repository.dart';
import 'package:icephone_mobile/data/mock/mock_task_repository.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/chat_repository.dart';
import 'package:icephone_mobile/data/repositories/meeting_repository.dart';
import 'package:icephone_mobile/data/repositories/member_repository.dart';
import 'package:icephone_mobile/data/repositories/task_repository.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/feed_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/notification_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/stats_viewmodel.dart';
import 'package:icephone_mobile/views/chat/chat_detail_view.dart';
import 'package:icephone_mobile/views/main_shell_view.dart';
import 'package:provider/provider.dart';

class _StubChatRepository implements IChatRepository {
  final StreamController<MessageModel> _controller =
      StreamController<MessageModel>.broadcast();

  @override
  Stream<MessageModel> get messageStream => _controller.stream;

  @override
  Future<List<ConversationModel>> getRecentConversations(
    String currentUserId,
  ) async => [];

  @override
  Future<List<UserModel>> getAllContacts(String currentUserId) async =>
      const [_partner, _otherPartner];

  @override
  Future<List<UserModel>> refreshContactsFromDatabase(
    String currentUserId,
  ) async => const [_partner, _otherPartner];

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
    conversations: const [],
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

class _StubNotificationService implements IChatNotificationService {
  _StubNotificationService({String? initialPendingPartnerId})
    : _pending = initialPendingPartnerId;

  String? _pending;
  final StreamController<String> _openController =
      StreamController<String>.broadcast();

  void tapNotification(String partnerId) {
    _pending = partnerId;
    _openController.add(partnerId);
  }

  @override
  bool get isAppInForeground => true;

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
  }) async {}

  @override
  Future<void> cancelForConversation(String partnerId) async {}

  @override
  Future<void> cancelAll() async {}
}

const UserModel _currentUser = UserModel(
  id: 'u1',
  phone: '13800000001',
  name: '李明',
  gender: UserGender.male,
  role: UserRole.student,
  organization: 'IcePhone',
);

const UserModel _partner = UserModel(
  id: 'u2',
  phone: '13800000002',
  name: '张三',
  gender: UserGender.male,
  role: UserRole.student,
  organization: 'IcePhone',
);

const UserModel _otherPartner = UserModel(
  id: 'u3',
  phone: '13800000003',
  name: '王五',
  gender: UserGender.female,
  role: UserRole.student,
  organization: 'WeRun',
);

void main() {
  testWidgets('冷启动点击通知仅消费一次并进入目标单聊', (tester) async {
    final chatRepo = _StubChatRepository();
    final notificationService = _StubNotificationService(
      initialPendingPartnerId: _partner.id,
    );
    final chatVm = ChatViewModel(
      chatRepository: chatRepo,
      notificationService: notificationService,
    );
    addTearDown(chatVm.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<IMemberRepository>.value(value: MockMemberRepository()),
          Provider<ITaskRepository>.value(value: MockTaskRepository()),
          Provider<IMeetingRepository>.value(value: MockMeetingRepository()),
          ChangeNotifierProvider(
            create: (_) =>
                NotificationViewModel(repository: MockNotificationRepository()),
          ),
          ChangeNotifierProvider(
            create: (_) => AuthViewModel(
              authRepository: MockAuthRepository(initialUser: _currentUser),
            ),
          ),
          ChangeNotifierProvider<ChatViewModel>.value(value: chatVm),
          ChangeNotifierProvider(
            create: (_) => FeedViewModel(feedRepository: MockFeedRepository()),
          ),
          ChangeNotifierProvider(
            create: (_) =>
                StatsViewModel(statsRepository: MockStatsRepository()),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          home: Consumer<AuthViewModel>(
            builder: (_, authVm, _) => authVm.currentUser != null
                ? const MainShellView()
                : const SizedBox.shrink(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ChatDetailView), findsOneWidget);
    expect(find.text(_partner.name), findsOneWidget);
    expect(chatVm.pendingOpenPartnerId, isNull);

    // 已在目标单聊中再次收到同会话通知点击，不重复压栈
    notificationService.tapNotification(_partner.id);
    await tester.pumpAndSettle();
    expect(find.byType(ChatDetailView), findsOneWidget);
    expect(chatVm.pendingOpenPartnerId, isNull);

    // 切换到另一位联系人的通知，先回到根壳层再打开，不堆叠多个单聊页
    notificationService.tapNotification(_otherPartner.id);
    await tester.pumpAndSettle();
    expect(find.byType(ChatDetailView), findsOneWidget);
    expect(find.text(_otherPartner.name), findsOneWidget);
    expect(chatVm.pendingOpenPartnerId, isNull);

    // 返回一次即可回到主壳层，确认没有重复叠加
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ChatDetailView), findsNothing);
    expect(find.byType(MainShellView), findsOneWidget);
  });
}
