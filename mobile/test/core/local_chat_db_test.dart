import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/storage/local_chat_db.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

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
        organization: 'IcePhone',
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

    test('getMessagesByCursor 与 getMaxSeq 按 seq 正确分页与倒序回正', () async {
      const ownerId = 'u_1';
      const partnerId = 'u_2';
      final base = DateTime(2026, 12, 25, 10, 0);

      final items = List.generate(
        5,
        (i) => MessageModel(
          id: 'srv_${i + 1}',
          clientMsgId: 'cli_${i + 1}',
          pairKey: 'u_1#u_2',
          seq: i + 1,
          senderId: i.isEven ? ownerId : partnerId,
          receiverId: i.isEven ? partnerId : ownerId,
          content: 'm${i + 1}',
          timestamp: base.add(Duration(seconds: i)),
        ),
      );
      await db.saveMessages(ownerId, items);

      // 最新 2 条（升序）
      final latestTwo = await db.getMessagesByCursor(ownerId, partnerId, limit: 2);
      expect(latestTwo.map((m) => m.seq).toList(), [4, 5]);

      // 游标向前翻 2 条
      final earlierTwo = await db.getMessagesByCursor(
        ownerId,
        partnerId,
        beforeSeq: 4,
        limit: 2,
      );
      expect(earlierTwo.map((m) => m.seq).toList(), [2, 3]);

      expect(await db.getMaxSeq(ownerId, partnerId), 5);
    });

    test('updateMessageAck 在权威行已存在时不发生主键冲突并合并去重', () async {
      const ownerId = 'u_1';
      const partnerId = 'u_2';
      final now = DateTime(2026, 12, 25, 10, 5);

      // 本地乐观发送行
      await db.saveMessage(
        ownerId,
        MessageModel(
          id: 'tmp_c1',
          clientMsgId: 'c1',
          senderId: ownerId,
          receiverId: partnerId,
          content: 'hello',
          status: MessageStatus.sending,
          timestamp: now,
        ),
      );
      // 模拟重连补偿提前写入了服务端权威行
      await db.saveMessage(
        ownerId,
        MessageModel(
          id: 'srv_1',
          clientMsgId: 'c1',
          pairKey: 'u_1#u_2',
          seq: 9,
          senderId: ownerId,
          receiverId: partnerId,
          content: 'hello',
          status: MessageStatus.success,
          timestamp: now.add(const Duration(seconds: 1)),
        ),
      );

      await db.updateMessageAck(
        ownerId,
        'c1',
        serverId: 'srv_1',
        pairKey: 'u_1#u_2',
        seq: 9,
        timestamp: now.add(const Duration(seconds: 1)),
      );

      final msgs = await db.getMessages(ownerId, partnerId);
      expect(msgs, hasLength(1));
      expect(msgs.single.id, 'srv_1');
      expect(msgs.single.seq, 9);
      expect(msgs.single.status, MessageStatus.success);
    });

    test('markMessagesReadUpTo 按方向与水位更新已读状态及会话水位', () async {
      const ownerId = 'u_1';
      const partnerId = 'u_2';
      const partner = UserModel(
        id: partnerId,
        phone: '13800000002',
        name: '李四',
        gender: UserGender.male,
        role: UserRole.student,
        organization: 'IcePhone',
      );
      final now = DateTime(2026, 12, 25, 10, 10);

      await db.saveConversations(ownerId, [
        ConversationModel(
          id: 'conv_u_1_u_2',
          pairKey: 'u_1#u_2',
          lastMsgSeq: 3,
          partner: partner,
          updatedAt: now,
        ),
      ]);
      await db.saveMessages(ownerId, [
        MessageModel(
          id: 'm1',
          clientMsgId: 'c1',
          pairKey: 'u_1#u_2',
          seq: 1,
          senderId: ownerId,
          receiverId: partnerId,
          content: 'out1',
          timestamp: now,
        ),
        MessageModel(
          id: 'm2',
          clientMsgId: 'c2',
          pairKey: 'u_1#u_2',
          seq: 2,
          senderId: partnerId,
          receiverId: ownerId,
          content: 'in2',
          timestamp: now.add(const Duration(seconds: 1)),
        ),
        MessageModel(
          id: 'm3',
          clientMsgId: 'c3',
          pairKey: 'u_1#u_2',
          seq: 3,
          senderId: ownerId,
          receiverId: partnerId,
          content: 'out3',
          timestamp: now.add(const Duration(seconds: 2)),
        ),
      ]);

      await db.markMessagesReadUpTo(ownerId, partnerId, 2, outgoing: false);
      await db.markMessagesReadUpTo(ownerId, partnerId, 1, outgoing: true);

      final msgs = await db.getMessages(ownerId, partnerId);
      expect(msgs.firstWhere((m) => m.id == 'm1').isRead, isTrue);
      expect(msgs.firstWhere((m) => m.id == 'm2').isRead, isTrue);
      expect(msgs.firstWhere((m) => m.id == 'm3').isRead, isFalse);

      final conv = (await db.getRecentConversations(ownerId)).single;
      expect(conv.lastReadSeq, 2);
      expect(conv.peerReadSeq, 1);
      expect(await db.getLatestConversationUpdatedAt(ownerId), now);
    });

    test('v2 数据库升级至 v3 保留历史消息并补齐新列', () async {
      await db.close();
      final tempDir = await Directory.systemTemp.createTemp('ice_chat_v2_');
      addTearDown(() async {
        await db.close();
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      final dbPath = p.join(tempDir.path, 'legacy_v2.db');
      sqfliteFfiInit();
      final legacy = await databaseFactoryFfi.openDatabase(
        dbPath,
        options: OpenDatabaseOptions(
          version: 2,
          onCreate: (rawDb, _) async {
            await rawDb.execute('''
              CREATE TABLE local_message (
                owner_user_id TEXT NOT NULL,
                id TEXT NOT NULL,
                client_msg_id TEXT,
                sender_id TEXT NOT NULL,
                receiver_id TEXT NOT NULL,
                content TEXT NOT NULL,
                msg_type TEXT NOT NULL,
                file_name TEXT,
                file_size INTEGER,
                is_read INTEGER NOT NULL DEFAULT 0,
                status TEXT NOT NULL DEFAULT 'success',
                timestamp INTEGER NOT NULL,
                PRIMARY KEY (owner_user_id, id)
              )
            ''');
            await rawDb.execute('''
              CREATE TABLE local_conversation (
                owner_user_id TEXT NOT NULL,
                partner_id TEXT NOT NULL,
                partner_json TEXT NOT NULL,
                last_msg_id TEXT,
                last_msg_content TEXT,
                last_msg_type TEXT,
                last_msg_time INTEGER,
                unread_count INTEGER NOT NULL DEFAULT 0,
                updated_at INTEGER NOT NULL,
                PRIMARY KEY (owner_user_id, partner_id)
              )
            ''');
            await rawDb.execute('''
              CREATE TABLE local_conversation_flag (
                owner_user_id TEXT NOT NULL,
                partner_id TEXT NOT NULL,
                is_pinned INTEGER NOT NULL DEFAULT 0,
                is_muted INTEGER NOT NULL DEFAULT 0,
                PRIMARY KEY (owner_user_id, partner_id)
              )
            ''');
            await rawDb.insert('local_message', {
              'owner_user_id': 'u_legacy',
              'id': 'legacy_m1',
              'client_msg_id': 'legacy_c1',
              'sender_id': 'u_legacy',
              'receiver_id': 'u_peer',
              'content': '旧版离线消息',
              'msg_type': 'TEXT',
              'is_read': 1,
              'status': 'success',
              'timestamp': DateTime(2026, 12, 20).millisecondsSinceEpoch,
            });
          },
        ),
      );
      await legacy.close();

      await db.init(customPath: dbPath);
      final msgs = await db.getMessages('u_legacy', 'u_peer');
      expect(msgs, hasLength(1));
      expect(msgs.single.content, '旧版离线消息');
      expect(msgs.single.seq, isNull);
      expect(msgs.single.recalled, isFalse);

      // 升级后新列可正常写入与查询
      await db.saveMessage(
        'u_legacy',
        MessageModel(
          id: 'new_m2',
          clientMsgId: 'new_c2',
          pairKey: 'u_legacy#u_peer',
          seq: 1,
          senderId: 'u_peer',
          receiverId: 'u_legacy',
          content: '升级后新消息',
          timestamp: DateTime(2026, 12, 25),
        ),
      );
      expect(await db.getMaxSeq('u_legacy', 'u_peer'), 1);
    });
  });
}
