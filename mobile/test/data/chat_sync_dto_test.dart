import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/data/models/message_model.dart';

void main() {
  group('IM Phase 3 同步 DTO 解析测试', () {
    test('MessageModel 正确序列化和反序列化 pairKey / seq / recalled', () {
      final json = {
        'id': 'm100',
        'clientMsgId': 'c100',
        'pairKey': 'u1#u2',
        'seq': 15,
        'senderId': 'u1',
        'receiverId': 'u2',
        'content': '测试正文',
        'msgType': 'TEXT',
        'isRead': true,
        'recalled': false,
        'timestamp': '2026-12-25T10:20:30.000',
      };

      final model = MessageModel.fromJson(json);
      expect(model.pairKey, 'u1#u2');
      expect(model.seq, 15);
      expect(model.recalled, isFalse);
      expect(model.isRead, isTrue);

      final roundTrip = model.toJson();
      expect(roundTrip['pairKey'], 'u1#u2');
      expect(roundTrip['seq'], 15);
      expect(roundTrip['recalled'], isFalse);
    });

    test('ConversationModel 正确解析水位字段', () {
      final conv = ConversationModel.fromJson({
        'id': 'conv_u1_u2',
        'pairKey': 'u1#u2',
        'lastMsgSeq': 25,
        'lastReadSeq': 20,
        'peerReadSeq': 18,
        'clearedSeq': 5,
        'unreadCount': 5,
        'updatedAt': '2026-12-25T10:20:30.000',
        'partner': {
          'id': 'u2',
          'phone': '13800000002',
          'name': '张三',
          'gender': 'MALE',
          'role': 'STUDENT',
          'organization': 'IcePhone',
        },
      });

      expect(conv.pairKey, 'u1#u2');
      expect(conv.lastMsgSeq, 25);
      expect(conv.lastReadSeq, 20);
      expect(conv.peerReadSeq, 18);
      expect(conv.clearedSeq, 5);
      expect(conv.unreadCount, 5);
    });

    test('MessageSyncPage 与 ChatWorkspaceSync 正确解析增量响应', () {
      final syncPage = MessageSyncPage.fromJson({
        'pairKey': 'u1#u2',
        'hasMore': true,
        'nextAfterSeq': 50,
        'latestSeq': 120,
        'clearedSeq': 10,
        'messages': [
          {
            'id': 'm50',
            'clientMsgId': 'c50',
            'pairKey': 'u1#u2',
            'seq': 50,
            'senderId': 'u2',
            'receiverId': 'u1',
            'content': 'msg 50',
            'msgType': 'TEXT',
            'isRead': false,
            'recalled': false,
            'timestamp': '2026-12-25T10:20:30.000',
          },
        ],
      });

      expect(syncPage.pairKey, 'u1#u2');
      expect(syncPage.hasMore, isTrue);
      expect(syncPage.nextAfterSeq, 50);
      expect(syncPage.latestSeq, 120);
      expect(syncPage.clearedSeq, 10);
      expect(syncPage.messages.single.seq, 50);

      final workspace = ChatWorkspaceSync.fromJson({
        'serverTime': '2026-12-25T10:25:00.000',
        'totalUnreadCount': 3,
        'conversations': [
          {
            'id': 'conv_u1_u2',
            'pairKey': 'u1#u2',
            'lastMsgSeq': 120,
            'lastReadSeq': 117,
            'peerReadSeq': 115,
            'clearedSeq': 0,
            'unreadCount': 3,
            'updatedAt': '2026-12-25T10:24:00.000',
            'partner': {
              'id': 'u2',
              'phone': '13800000002',
              'name': '张三',
              'gender': 'MALE',
              'role': 'STUDENT',
              'organization': 'IcePhone',
            },
          },
        ],
      });

      expect(workspace.totalUnreadCount, 3);
      expect(workspace.conversations.single.lastMsgSeq, 120);
      expect(workspace.conversations.single.lastReadSeq, 117);
    });
  });
}
