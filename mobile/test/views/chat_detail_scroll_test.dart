import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/mock/mock_chat_repository.dart';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';
import 'package:icephone_mobile/views/chat/chat_detail_view.dart';
import 'package:provider/provider.dart';

/// 向 Mock 仓储预置 [count] 条「我 -> 对方」的消息，用于构造不同长度的会话。
Future<void> _seedMessages(
  MockChatRepository repo,
  UserModel me,
  UserModel peer,
  int count,
  String prefix,
) async {
  for (var i = 1; i <= count; i++) {
    await repo.sendMessage(
      MessageModel(
        id: 'seed_${peer.id}_$i',
        clientMsgId: 'seed_c_${peer.id}_$i',
        senderId: me.id,
        receiverId: peer.id,
        content: '$prefix$i',
        msgType: MessageType.text,
        isRead: true,
        timestamp: DateTime(2026, 1, 1, 9, 0, i),
      ),
    );
  }
}

/// 构建聊天详情页（挂载 Provider 与最小 MaterialApp）。
Widget _buildChatView(
  AuthViewModel authVm,
  ChatViewModel chatVm,
  UserModel peer,
) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthViewModel>.value(value: authVm),
      ChangeNotifierProvider<ChatViewModel>.value(value: chatVm),
    ],
    child: MaterialApp(home: ChatDetailView(partner: peer)),
  );
}

void main() {
  group('ChatDetailView 微信式滚动行为', () {
    testWidgets('消息未填满窗口时：保持顶部对齐，不产生任何滚动位移',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;

      final me = MockData.users.first; // 李云泽
      final peer = MockData.users[3]; // 林嘉怡（初始无历史消息）
      final chatRepo = MockChatRepository();
      final authVm = AuthViewModel(
        authRepository: MockAuthRepository(initialUser: me),
      );
      final chatVm = ChatViewModel(chatRepository: chatRepo);
      addTearDown(() {
        chatVm.stopRealtimeSync();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.runAsync(
        () => _seedMessages(chatRepo, me, peer, 2, '短会话消息 '),
      );
      chatVm.clearSession(notify: false);

      await tester.pumpWidget(_buildChatView(authVm, chatVm, peer));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();

      final listView = tester.widget<ListView>(find.byType(ListView));
      final position = listView.controller!.position;

      // 内容不足一屏 -> 不存在可滚动区间
      expect(position.maxScrollExtent, equals(0.0));
      expect(position.pixels, equals(0.0));

      // 两条消息都可见，且贴着消息区顶部（而不是被顶到底部）
      expect(find.text('短会话消息 1'), findsOneWidget);
      expect(find.text('短会话消息 2'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('短会话消息 1')).dy,
        lessThan(400),
        reason: '消息未填满窗口时应从顶部开始排列（微信式）',
      );
    });

    testWidgets('消息填满窗口时：直接落在最底部，且不经过滚动动画',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;

      final me = MockData.users.first; // 李云泽
      final peer = MockData.users[2]; // 陈皓宇
      final chatRepo = MockChatRepository();
      final authVm = AuthViewModel(
        authRepository: MockAuthRepository(initialUser: me),
      );
      final chatVm = ChatViewModel(chatRepository: chatRepo);
      addTearDown(() {
        chatVm.stopRealtimeSync();
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.runAsync(
        () => _seedMessages(chatRepo, me, peer, 40, '长会话消息 '),
      );
      chatVm.clearSession(notify: false);

      await tester.pumpWidget(_buildChatView(authVm, chatVm, peer));
      // 只推进到 enterChat 完成 + 一帧后处理，用于判断是否存在滚动过渡
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump();

      final listView = tester.widget<ListView>(find.byType(ListView));
      final position = listView.controller!.position;

      expect(position.maxScrollExtent, greaterThan(0.0));
      // 关键断言：刷新首帧后就已经在最底部 —— 若使用 animateTo 会停留在中间位置
      expect(position.pixels, equals(position.maxScrollExtent));
      expect(find.text('长会话消息 40'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(position.maxScrollExtent, greaterThan(0.0));
    });
  });
}
