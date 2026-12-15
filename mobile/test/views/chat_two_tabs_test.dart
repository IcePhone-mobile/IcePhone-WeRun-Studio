import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/mock/mock_chat_repository.dart';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';
import 'package:icephone_mobile/views/chat/conversation_list_view.dart';
import 'package:provider/provider.dart';

void main() {
  group('ConversationListView Two Pinned Tabs Tests', () {
    testWidgets(
        'Validates Recent tab realtime sync and Contacts tab category groups with db refresh',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;

      final authRepo = MockAuthRepository(initialUser: MockData.users.first);
      final authVm = AuthViewModel(authRepository: authRepo);
      final chatRepo = MockChatRepository();
      final chatVm = ChatViewModel(chatRepository: chatRepo);

      addTearDown(() {
        chatVm.stopRealtimeSync();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider.value(value: chatVm),
          ],
          child: const MaterialApp(
            home: ConversationListView(),
          ),
        ),
      );
      // 前进时钟，让Mock数据异步加载完成
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 验证置顶两栏存在
      expect(find.text('最近'), findsOneWidget);
      expect(find.text('联系人'), findsOneWidget);

      // 验证“最近”标签下：
      // 1. 显示有消息记录的联系人（如周明辉、苏晓月）
      expect(find.text('周明辉'), findsOneWidget);
      expect(find.text('苏晓月'), findsOneWidget);

      // 切换至“联系人”标签
      await tester.tap(find.text('联系人'));
      await tester.pumpAndSettle();

      // 验证联系人按指定分类规则完整呈现
      expect(find.text('WeRun · 前端'), findsOneWidget);
      expect(find.text('WeRun · 后端'), findsOneWidget);
      expect(find.text('IcePhone · 移动端'), findsOneWidget);
      expect(find.text('IcePhone · 小程序端'), findsOneWidget);
      expect(find.text('教师'), findsOneWidget);
    });

    testWidgets(
        'Sending message to contact without prior history immediately adds them to Recent tab',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;

      final authRepo = MockAuthRepository(initialUser: MockData.users.first);
      final authVm = AuthViewModel(authRepository: authRepo);
      final chatRepo = MockChatRepository();
      final chatVm = ChatViewModel(chatRepository: chatRepo);

      addTearDown(() {
        chatVm.stopRealtimeSync();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider.value(value: chatVm),
          ],
          child: const MaterialApp(
            home: ConversationListView(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 验证初始“最近”列表中不存在“林嘉怡”
      expect(find.text('林嘉怡'), findsNothing);

      // 切换至联系人列表
      await tester.tap(find.text('联系人'));
      await tester.pumpAndSettle();

      // 联系人列表中应存在“林嘉怡” (IcePhone · 小程序端)
      expect(find.text('林嘉怡'), findsOneWidget);

      // 点击林嘉怡所在的整行卡片或“发消息”按钮进入聊天详情
      await tester.tap(find.text('林嘉怡'));
      await tester.pumpAndSettle();

      // 验证已进入聊天页面并向林嘉怡发一条消息
      expect(find.text('发送即时消息给 林嘉怡...'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '你好嘉怡，小程序端架构推进如何？');
      await tester.tap(find.byIcon(Icons.send_rounded));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      // 返回消息列表页
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();

      // 切回“最近”分栏
      await tester.tap(find.text('最近'));
      await tester.pumpAndSettle();

      // 验证“林嘉怡”已被实时纳入“最近”会话列表，且最新消息为刚发送的内容
      expect(find.text('林嘉怡'), findsOneWidget);
      expect(find.text('你好嘉怡，小程序端架构推进如何？'), findsOneWidget);
    });

    testWidgets(
        'Real-time messageStream broadcast updates recent conversations dynamically',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;

      final currentUser = MockData.users.first; // 李云泽 (u_student_1)
      final peerUser = MockData.users[2]; // 陈皓宇 (u_student_3)

      final authRepo = MockAuthRepository(initialUser: currentUser);
      final authVm = AuthViewModel(authRepository: authRepo);
      final chatRepo = MockChatRepository();
      final chatVm = ChatViewModel(chatRepository: chatRepo);

      addTearDown(() {
        chatVm.stopRealtimeSync();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider.value(value: chatVm),
          ],
          child: const MaterialApp(
            home: ConversationListView(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 初始李云泽的最近列表中不存在陈皓宇
      expect(find.text('陈皓宇'), findsNothing);

      // 模拟对端用户通过 WebSocket/网关向李云泽发送一条消息
      final incomingMsg = MessageModel(
        id: 'msg_stream_test',
        clientMsgId: 'c_stream_test',
        senderId: peerUser.id,
        receiverId: currentUser.id,
        content: '云泽，移动端跨平台性能测试报告已出炉！',
        msgType: MessageType.text,
        isRead: false,
        timestamp: DateTime.now(),
      );
      final sendFuture = chatRepo.sendMessage(incomingMsg);
      // 前进时钟让 sendMessage 的 80ms 延时触发并广播事件
      await tester.pump(const Duration(milliseconds: 100));
      await sendFuture;
      // 前进时钟让 loadConversations 中的 getRecentConversations 50ms 延时完成
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();

      // 验证无任何手动刷新的情况下，陈皓宇即时出现在“最近”列表中
      expect(find.text('陈皓宇'), findsOneWidget);
      expect(find.text('云泽，移动端跨平台性能测试报告已出炉！'), findsOneWidget);
    });

    testWidgets(
        'Validates no cross-user session leakage or message list flicker when switching accounts',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;

      final user1 = MockData.users[0]; // 李云泽 (拥有与周明辉、苏晓月的聊天)
      final user2 = MockData.users[3]; // 林嘉怡 (初始无聊天消息)

      final authRepo = MockAuthRepository(initialUser: user1);
      final authVm = AuthViewModel(authRepository: authRepo);
      final chatRepo = MockChatRepository();
      final chatVm = ChatViewModel(chatRepository: chatRepo);

      addTearDown(() {
        chatVm.stopRealtimeSync();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProxyProvider<AuthViewModel, ChatViewModel>(
              create: (_) => chatVm,
              update: (_, auth, chat) {
                final vm = chat ?? chatVm;
                final uid = auth.currentUser?.id;
                if (uid == null ||
                    (vm.syncedUserId != null && vm.syncedUserId != uid)) {
                  vm.clearSession(notify: false);
                }
                return vm;
              },
            ),
          ],
          child: const MaterialApp(
            home: ConversationListView(),
          ),
        ),
      );

      // 加载用户1（李云泽）的会话数据
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 验证李云泽的最近会话展示正常
      expect(find.text('周明辉'), findsOneWidget);
      expect(find.text('苏晓月'), findsOneWidget);
      expect(chatVm.syncedUserId, equals(user1.id));

      // 模拟注销登录
      chatVm.clearSession();
      final logoutFuture = authVm.logout();
      await tester.pump(const Duration(milliseconds: 100));
      await logoutFuture;
      await tester.pump();

      // 验证注销后会话状态已被彻底清除
      expect(chatVm.syncedUserId, isNull);
      expect(chatVm.recentConversations, isEmpty);

      // 模拟用户2（林嘉怡）登录
      final switchFuture = authVm.switchUser(user2.id);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await switchFuture;

      // 关键断言：在首帧渲染（尚未完成异步网络拉取）时，绝不展示用户1的残留会话
      await tester.pump();
      expect(find.text('周明辉'), findsNothing);
      expect(find.text('苏晓月'), findsNothing);

      // 前进时钟等待用户2数据加载完毕
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      // 验证用户2的数据加载完成且呈现空状态（无串扰）
      expect(find.text('周明辉'), findsNothing);
      expect(find.text('苏晓月'), findsNothing);
      expect(find.text('暂无最近会话'), findsOneWidget);
      expect(chatVm.syncedUserId, equals(user2.id));
    });
  });
}
