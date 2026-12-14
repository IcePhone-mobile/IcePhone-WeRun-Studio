import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/data/mock/mock_chat_repository.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';

class FailingChatRepository extends MockChatRepository {
  bool shouldFail = true;

  @override
  Future<MessageModel> sendMessage(MessageModel message) async {
    await Future.delayed(const Duration(milliseconds: 30));
    if (shouldFail) {
      throw Exception('网络连接超时，发送失败');
    }
    return super.sendMessage(message);
  }
}

void main() {
  group('ChatViewModel Message State Machine Tests', () {
    test('sendTextMessage immediately marks message as sending and updates to success on repo resolve', () async {
      final repo = MockChatRepository();
      final vm = ChatViewModel(chatRepository: repo);

      expect(vm.messages, isEmpty);

      final sendFuture = vm.sendTextMessage(
        currentUserId: 'u_sender',
        partnerId: 'u_receiver',
        text: '你好，状态机测试',
      );

      // 乐观更新断言：调用瞬间即上屏且状态为 sending
      expect(vm.messages.length, equals(1));
      expect(vm.messages.first.status, equals(MessageStatus.sending));
      expect(vm.messages.first.content, equals('你好，状态机测试'));

      await sendFuture;

      // 异步完成断言：更新为 success
      expect(vm.messages.length, equals(1));
      expect(vm.messages.first.status, equals(MessageStatus.success));
    });

    test('sendMessage failure transitions status to failed and allows resend to succeed', () async {
      final repo = FailingChatRepository();
      final vm = ChatViewModel(chatRepository: repo);

      // 发送将触发异常
      await vm.sendTextMessage(
        currentUserId: 'u_sender',
        partnerId: 'u_receiver',
        text: '弱网消息测试',
      );

      expect(vm.messages.length, equals(1));
      final failedMsg = vm.messages.first;
      expect(failedMsg.status, equals(MessageStatus.failed));

      // 模拟网络恢复，触发重发
      repo.shouldFail = false;
      final resendFuture = vm.resendMessage(failedMsg.clientMsgId);

      // 重发中状态断言
      expect(vm.messages.first.status, equals(MessageStatus.sending));

      final success = await resendFuture;
      expect(success, isTrue);
      expect(vm.messages.first.status, equals(MessageStatus.success));
    });
  });
}
