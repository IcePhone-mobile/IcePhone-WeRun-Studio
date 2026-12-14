import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/storage/local_chat_db.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';

void main() {
  group('LocalChatDb SQLite Offline Storage Tests', () {
    late LocalChatDb db;

    setUp(() async {
      db = LocalChatDb.instance;
      // 使用内存 SQLite 数据库进行快速测试
      await db.init(inMemory: true);
      await db.clearAll();
    });

    tearDown(() async {
      await db.clearAll();
      await db.close();
    });

    test('saveMessages and getMessages correctly persists and retrieves messages in order', () async {
      const ownerId = 'u_student_1';
      const partnerId = 'u_teacher_1';

      final msg1 = MessageModel(
        id: 'msg_101',
        clientMsgId: 'c_101',
        senderId: ownerId,
        receiverId: partnerId,
        content: '老师您好，第一阶段测试完毕。',
        msgType: MessageType.text,
        status: MessageStatus.success,
        timestamp: DateTime.now().subtract(const Duration(minutes: 10)),
      );

      final msg2 = MessageModel(
        id: 'msg_102',
        clientMsgId: 'c_102',
        senderId: partnerId,
        receiverId: ownerId,
        content: '收到，继续推进第二阶段状态机！',
        msgType: MessageType.text,
        status: MessageStatus.success,
        timestamp: DateTime.now().subtract(const Duration(minutes: 5)),
      );

      await db.saveMessages(ownerId, [msg1, msg2]);

      final retrieved = await db.getMessages(ownerId, partnerId);
      expect(retrieved.length, equals(2));
      expect(retrieved[0].id, equals('msg_101'));
      expect(retrieved[0].content, equals('老师您好，第一阶段测试完毕。'));
      expect(retrieved[1].id, equals('msg_102'));
      expect(retrieved[1].content, equals('收到，继续推进第二阶段状态机！'));
    });

    test('Validates strict multi-account physical data isolation', () async {
      const userA = 'u_student_1';
      const userB = 'u_student_2';
      const partnerId = 'u_teacher_1';

      // 用户 A 产生一条与教师的私密聊天
      final msgA = MessageModel(
        id: 'msg_private_A',
        clientMsgId: 'c_private_A',
        senderId: userA,
        receiverId: partnerId,
        content: '这是学生 A 的私密提问',
        msgType: MessageType.text,
        status: MessageStatus.success,
        timestamp: DateTime.now(),
      );
      await db.saveMessage(userA, msgA);

      // 验证用户 A 查询能正常命中
      final msgsA = await db.getMessages(userA, partnerId);
      expect(msgsA.length, equals(1));
      expect(msgsA.first.content, equals('这是学生 A 的私密提问'));

      // 关键物理隔离断言：用户 B 登录后，查询与同一教师的聊天记录，必须为空，杜绝数据泄露
      final msgsB = await db.getMessages(userB, partnerId);
      expect(msgsB, isEmpty);
    });

    test('updateMessageStatus successfully updates sending status to success and associates server id', () async {
      const ownerId = 'u_student_1';
      const partnerId = 'u_teacher_1';

      final pendingMsg = MessageModel(
        id: 'tmp_c_999',
        clientMsgId: 'c_999',
        senderId: ownerId,
        receiverId: partnerId,
        content: '发送中的消息',
        msgType: MessageType.text,
        status: MessageStatus.sending,
        timestamp: DateTime.now(),
      );

      await db.saveMessage(ownerId, pendingMsg);

      var msgs = await db.getMessages(ownerId, partnerId);
      expect(msgs.first.status, equals(MessageStatus.sending));

      // 模拟服务端响应，正式赋予 ID 并标记成功
      await db.updateMessageStatus(
        ownerId,
        'c_999',
        MessageStatus.success,
        newId: 'srv_msg_999',
      );

      msgs = await db.getMessages(ownerId, partnerId);
      expect(msgs.first.status, equals(MessageStatus.success));
      expect(msgs.first.id, equals('srv_msg_999'));
    });

    test('saveConversations and getRecentConversations correctly persists conversation metadata', () async {
      const ownerId = 'u_student_1';

      const partner = UserModel(
        id: 'u_student_3',
        phone: '13800000003',
        name: '陈皓宇',
        gender: UserGender.male,
        role: UserRole.student,
        department: 'IcePhone · 移动端',
      );

      final lastMsg = MessageModel(
        id: 'm_last',
        clientMsgId: 'c_last',
        senderId: 'u_student_3',
        receiverId: ownerId,
        content: '移动端离线数据库测试',
        msgType: MessageType.text,
        timestamp: DateTime.now(),
      );

      final conv = ConversationModel(
        id: 'conv_1',
        partner: partner,
        lastMessage: lastMsg,
        unreadCount: 3,
        updatedAt: DateTime.now(),
      );

      await db.saveConversations(ownerId, [conv]);

      final cachedList = await db.getRecentConversations(ownerId);
      expect(cachedList.length, equals(1));
      expect(cachedList.first.partner.name, equals('陈皓宇'));
      expect(cachedList.first.unreadCount, equals(3));
      expect(cachedList.first.lastMessage?.content, equals('移动端离线数据库测试'));
    });

    test('clearUserCache removes data for specified user only', () async {
      const userA = 'u_student_1';
      const userB = 'u_student_2';
      const partner = 'u_teacher_1';

      final msgA = MessageModel(
        id: 'msg_a',
        clientMsgId: 'c_a',
        senderId: userA,
        receiverId: partner,
        content: 'A',
        timestamp: DateTime.now(),
      );
      final msgB = MessageModel(
        id: 'msg_b',
        clientMsgId: 'c_b',
        senderId: userB,
        receiverId: partner,
        content: 'B',
        timestamp: DateTime.now(),
      );

      await db.saveMessage(userA, msgA);
      await db.saveMessage(userB, msgB);

      // 清除用户 A
      await db.clearUserCache(userA);

      expect(await db.getMessages(userA, partner), isEmpty);
      expect(await db.getMessages(userB, partner), isNotEmpty);
    });
  });
}
