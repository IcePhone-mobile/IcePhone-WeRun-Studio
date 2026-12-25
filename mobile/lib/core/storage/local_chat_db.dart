import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

/// 移动端本地 SQLite 离线消息与会话存储引擎
/// 具备：多账号物理隔离 (owner_user_id 索引)、秒开即时读取、Batch 批量事务落盘与断网自愈
class LocalChatDb {
  static final LocalChatDb _instance = LocalChatDb._internal();
  factory LocalChatDb() => _instance;
  static LocalChatDb get instance => _instance;

  LocalChatDb._internal();

  Database? _db;
  bool _isInitialized = false;

  bool get isInitialized => _isInitialized && _db != null && _db!.isOpen;
  Database get db {
    if (_db == null || !_db!.isOpen) {
      throw StateError('LocalChatDb 尚未初始化或已关闭，请先调用 init()');
    }
    return _db!;
  }

  /// 初始化本地 SQLite 数据库
  /// 跨平台自适应：移动端采用原生 SQLite 驱动，Windows 桌面端与测试环境自适应 FFI 引擎
  Future<void> init({String? customPath, bool inMemory = false}) async {
    if (_isInitialized && _db != null && _db!.isOpen) return;

    // Web 端无原生 SQLite 驱动，跳过本地缓存初始化（调用方均以 isInitialized 兜底）
    if (kIsWeb) return;

    if (!kIsWeb &&
        (Platform.isWindows ||
            Platform.isLinux ||
            Platform.isMacOS ||
            Platform.environment.containsKey('FLUTTER_TEST'))) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    String path;
    if (inMemory) {
      path = inMemoryDatabasePath;
    } else if (customPath != null) {
      path = customPath;
    } else {
      final dbFolder = await getDatabasesPath();
      path = p.join(dbFolder, 'icephone_chat.db');
    }

    _db = await openDatabase(
      path,
      version: 3,
      onCreate: (db, version) async {
        await _createTables(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await _createFlagTable(db);
        }
        if (oldVersion < 3) {
          await _migrateToV3(db);
        }
      },
    );
    _isInitialized = true;
  }

  Future<void> _createTables(Database db) async {
    // 1. 离线消息明细表
    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_message (
        owner_user_id TEXT NOT NULL,
        id TEXT NOT NULL,
        client_msg_id TEXT,
        pair_key TEXT,
        seq INTEGER NOT NULL DEFAULT 0,
        sender_id TEXT NOT NULL,
        receiver_id TEXT NOT NULL,
        content TEXT NOT NULL,
        msg_type TEXT NOT NULL,
        file_name TEXT,
        file_size INTEGER,
        is_read INTEGER NOT NULL DEFAULT 0,
        recalled INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'success',
        timestamp INTEGER NOT NULL,
        PRIMARY KEY (owner_user_id, id)
      )
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_local_msg_owner_partner 
      ON local_message(owner_user_id, sender_id, receiver_id, timestamp)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_local_msg_client 
      ON local_message(owner_user_id, client_msg_id)
    ''');

    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_local_msg_owner_pair_seq
      ON local_message(owner_user_id, pair_key, seq)
    ''');

    // 2. 离线最近会话列表表
    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_conversation (
        owner_user_id TEXT NOT NULL,
        partner_id TEXT NOT NULL,
        partner_json TEXT NOT NULL,
        pair_key TEXT,
        last_msg_seq INTEGER NOT NULL DEFAULT 0,
        last_read_seq INTEGER NOT NULL DEFAULT 0,
        peer_read_seq INTEGER NOT NULL DEFAULT 0,
        cleared_seq INTEGER NOT NULL DEFAULT 0,
        last_msg_id TEXT,
        last_msg_content TEXT,
        last_msg_type TEXT,
        last_msg_time INTEGER,
        unread_count INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER NOT NULL,
        PRIMARY KEY (owner_user_id, partner_id)
      )
    ''');

    // 3. 会话个性化设置表 (置顶 / 消息免打扰)
    await _createFlagTable(db);
  }

  Future<void> _migrateToV3(Database db) async {
    await db.execute('ALTER TABLE local_message ADD COLUMN pair_key TEXT');
    await db.execute(
      'ALTER TABLE local_message ADD COLUMN seq INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute(
      'ALTER TABLE local_message ADD COLUMN recalled INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute('''
      CREATE INDEX IF NOT EXISTS idx_local_msg_owner_pair_seq
      ON local_message(owner_user_id, pair_key, seq)
    ''');

    await db.execute('ALTER TABLE local_conversation ADD COLUMN pair_key TEXT');
    await db.execute(
      'ALTER TABLE local_conversation ADD COLUMN last_msg_seq INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute(
      'ALTER TABLE local_conversation ADD COLUMN last_read_seq INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute(
      'ALTER TABLE local_conversation ADD COLUMN peer_read_seq INTEGER NOT NULL DEFAULT 0',
    );
    await db.execute(
      'ALTER TABLE local_conversation ADD COLUMN cleared_seq INTEGER NOT NULL DEFAULT 0',
    );
  }

  Future<void> _createFlagTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS local_conversation_flag (
        owner_user_id TEXT NOT NULL,
        partner_id TEXT NOT NULL,
        is_pinned INTEGER NOT NULL DEFAULT 0,
        is_muted INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (owner_user_id, partner_id)
      )
    ''');
  }

  // --- 消息操作 ---

  /// 批量缓存消息（使用 SQLite batch 事务提交）
  Future<void> saveMessages(String ownerUserId, List<MessageModel> messages) async {
    if (!isInitialized || messages.isEmpty) return;

    final batch = db.batch();
    for (final msg in messages) {
      batch.insert(
        'local_message',
        _messageToMap(ownerUserId, msg),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 单条保存或更新消息
  Future<void> saveMessage(String ownerUserId, MessageModel message) async {
    if (!isInitialized) return;

    await db.insert(
      'local_message',
      _messageToMap(ownerUserId, message),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 更新消息状态（如发送中 -> 成功 / 失败）以及服务端分配的正式 ID
  Future<void> updateMessageStatus(
    String ownerUserId,
    String clientMsgId,
    MessageStatus status, {
    String? newId,
  }) async {
    if (!isInitialized || clientMsgId.isEmpty) return;

    final values = <String, dynamic>{
      'status': status.name,
    };
    if (newId != null && newId.isNotEmpty) {
      values['id'] = newId;
    }

    await db.update(
      'local_message',
      values,
      where: 'owner_user_id = ? AND client_msg_id = ?',
      whereArgs: [ownerUserId, clientMsgId],
    );
  }

  /// 应用服务端 ACK 或 HTTP 发送回包，事务内避免临时 ID 与已同步权威 ID 冲突。
  Future<void> updateMessageAck(
    String ownerUserId,
    String clientMsgId, {
    required String serverId,
    String? pairKey,
    int? seq,
    DateTime? timestamp,
  }) async {
    if (!isInitialized || clientMsgId.isEmpty || serverId.isEmpty) return;

    await db.transaction((txn) async {
      final existingAuthoritative = await txn.query(
        'local_message',
        columns: ['id'],
        where: 'owner_user_id = ? AND id = ?',
        whereArgs: [ownerUserId, serverId],
        limit: 1,
      );

      final values = <String, dynamic>{
        'status': MessageStatus.success.name,
        if (pairKey != null && pairKey.isNotEmpty) 'pair_key': pairKey,
        if (seq != null && seq > 0) 'seq': seq,
        if (timestamp != null) 'timestamp': timestamp.millisecondsSinceEpoch,
      };

      if (existingAuthoritative.isNotEmpty) {
        await txn.delete(
          'local_message',
          where: 'owner_user_id = ? AND client_msg_id = ? AND id != ?',
          whereArgs: [ownerUserId, clientMsgId, serverId],
        );
        await txn.update(
          'local_message',
          values,
          where: 'owner_user_id = ? AND id = ?',
          whereArgs: [ownerUserId, serverId],
        );
      } else {
        await txn.update(
          'local_message',
          {'id': serverId, ...values},
          where: 'owner_user_id = ? AND client_msg_id = ?',
          whereArgs: [ownerUserId, clientMsgId],
        );
      }
    });
  }

  /// 查询指定联系人的离线历史聊天消息（严格按照 owner_user_id 物理隔离）
  Future<List<MessageModel>> getMessages(String ownerUserId, String partnerId) async {
    if (!isInitialized) return [];

    final list = await db.query(
      'local_message',
      where:
          'owner_user_id = ? AND ((sender_id = ? AND receiver_id = ?) OR (sender_id = ? AND receiver_id = ?))',
      whereArgs: [ownerUserId, ownerUserId, partnerId, partnerId, ownerUserId],
      orderBy: 'CASE WHEN seq > 0 THEN 0 ELSE 1 END ASC, seq ASC, timestamp ASC',
    );

    return list.map(_mapToMessage).toList();
  }

  /// 按 seq 游标查询指定联系人的历史消息，返回结果按展示顺序（升序）排列。
  Future<List<MessageModel>> getMessagesByCursor(
    String ownerUserId,
    String partnerId, {
    int? beforeSeq,
    int limit = 30,
  }) async {
    if (!isInitialized) return [];
    final safeLimit = limit.clamp(1, 200);
    final hasCursor = beforeSeq != null && beforeSeq > 0;

    final whereClause = hasCursor
        ? 'owner_user_id = ? AND ((sender_id = ? AND receiver_id = ?) OR (sender_id = ? AND receiver_id = ?)) AND seq > 0 AND seq < ?'
        : 'owner_user_id = ? AND ((sender_id = ? AND receiver_id = ?) OR (sender_id = ? AND receiver_id = ?))';
    final whereArgs = <Object>[
      ownerUserId,
      ownerUserId,
      partnerId,
      partnerId,
      ownerUserId,
      if (hasCursor) beforeSeq,
    ];

    final list = await db.query(
      'local_message',
      where: whereClause,
      whereArgs: whereArgs,
      orderBy: 'CASE WHEN seq > 0 THEN 0 ELSE 1 END DESC, seq DESC, timestamp DESC',
      limit: safeLimit,
    );

    return list.reversed.map(_mapToMessage).toList();
  }

  /// 获取本地已落盘的会话最大 seq（无消息时返回 0）。
  Future<int> getMaxSeq(String ownerUserId, String partnerId) async {
    if (!isInitialized) return 0;
    final rows = await db.rawQuery(
      '''
      SELECT MAX(seq) AS max_seq
      FROM local_message
      WHERE owner_user_id = ?
        AND ((sender_id = ? AND receiver_id = ?) OR (sender_id = ? AND receiver_id = ?))
      ''',
      [ownerUserId, ownerUserId, partnerId, partnerId, ownerUserId],
    );
    if (rows.isEmpty) return 0;
    return (rows.first['max_seq'] as num?)?.toInt() ?? 0;
  }

  /// 按水位序列号推进本地消息已读状态与会话水位（[outgoing] 为 true 表示对端已读我方发出的消息）。
  Future<void> markMessagesReadUpTo(
    String ownerUserId,
    String partnerId,
    int upToSeq, {
    bool outgoing = false,
  }) async {
    if (!isInitialized || upToSeq <= 0) return;

    await db.transaction((txn) async {
      await txn.update(
        'local_message',
        {'is_read': 1},
        where:
            'owner_user_id = ? AND sender_id = ? AND receiver_id = ? AND seq > 0 AND seq <= ? AND is_read = 0',
        whereArgs: outgoing
            ? [ownerUserId, ownerUserId, partnerId, upToSeq]
            : [ownerUserId, partnerId, ownerUserId, upToSeq],
      );

      final watermarkColumn = outgoing ? 'peer_read_seq' : 'last_read_seq';
      await txn.rawUpdate(
        '''
        UPDATE local_conversation
        SET $watermarkColumn = CASE WHEN $watermarkColumn < ? THEN ? ELSE $watermarkColumn END
        WHERE owner_user_id = ? AND partner_id = ?
        ''',
        [upToSeq, upToSeq, ownerUserId, partnerId],
      );
    });
  }

  /// 获取本地缓存中最近一次会话更新时间，用于工作区增量补偿。
  Future<DateTime?> getLatestConversationUpdatedAt(String ownerUserId) async {
    if (!isInitialized) return null;
    final rows = await db.rawQuery(
      'SELECT MAX(updated_at) AS max_updated FROM local_conversation WHERE owner_user_id = ?',
      [ownerUserId],
    );
    if (rows.isEmpty) return null;
    final millis = (rows.first['max_updated'] as num?)?.toInt();
    return millis != null ? DateTime.fromMillisecondsSinceEpoch(millis) : null;
  }

  // --- 最近会话操作 ---

  /// 批量保存最近会话列表
  Future<void> saveConversations(
      String ownerUserId, List<ConversationModel> conversations) async {
    if (!isInitialized || conversations.isEmpty) return;

    final batch = db.batch();
    for (final conv in conversations) {
      batch.insert(
        'local_conversation',
        {
          'owner_user_id': ownerUserId,
          'partner_id': conv.partner.id,
          'partner_json': jsonEncode(conv.partner.toJson()),
          'pair_key': conv.pairKey,
          'last_msg_seq': conv.lastMsgSeq,
          'last_read_seq': conv.lastReadSeq,
          'peer_read_seq': conv.peerReadSeq,
          'cleared_seq': conv.clearedSeq,
          'last_msg_id': conv.lastMessage?.id,
          'last_msg_content': conv.lastMessage?.content,
          'last_msg_type': conv.lastMessage?.msgType.name.toUpperCase(),
          'last_msg_time': conv.lastMessage?.timestamp.millisecondsSinceEpoch,
          'unread_count': conv.unreadCount,
          'updated_at': conv.updatedAt.millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  /// 查询最近会话列表（按更新时间降序）
  Future<List<ConversationModel>> getRecentConversations(String ownerUserId) async {
    if (!isInitialized) return [];

    final list = await db.query(
      'local_conversation',
      where: 'owner_user_id = ?',
      whereArgs: [ownerUserId],
      orderBy: 'updated_at DESC',
    );

    final result = <ConversationModel>[];
    for (final row in list) {
      try {
        final partnerJson =
            jsonDecode(row['partner_json'] as String) as Map<String, dynamic>;
        final partner = UserModel.fromJson(partnerJson);
        final pairKey = row['pair_key'] as String?;
        final lastMsgSeq = (row['last_msg_seq'] as num?)?.toInt() ?? 0;

        MessageModel? lastMsg;
        final lastMsgContent = row['last_msg_content'] as String?;
        if (lastMsgContent != null) {
          final rawType = (row['last_msg_type'] as String?)?.toUpperCase();
          MessageType msgType = MessageType.text;
          if (rawType == 'IMAGE') msgType = MessageType.image;
          if (rawType == 'FILE') msgType = MessageType.file;

          final lastTimeMillis =
              row['last_msg_time'] as int? ?? row['updated_at'] as int;
          lastMsg = MessageModel(
            id: row['last_msg_id'] as String? ?? '',
            clientMsgId: '',
            pairKey: pairKey,
            seq: lastMsgSeq > 0 ? lastMsgSeq : null,
            senderId: '',
            receiverId: '',
            content: lastMsgContent,
            msgType: msgType,
            timestamp: DateTime.fromMillisecondsSinceEpoch(lastTimeMillis),
            status: MessageStatus.success,
          );
        }

        result.add(ConversationModel(
          id: 'conv_${ownerUserId}_${partner.id}',
          pairKey: pairKey,
          lastMsgSeq: lastMsgSeq,
          lastReadSeq: (row['last_read_seq'] as num?)?.toInt() ?? 0,
          peerReadSeq: (row['peer_read_seq'] as num?)?.toInt() ?? 0,
          clearedSeq: (row['cleared_seq'] as num?)?.toInt() ?? 0,
          partner: partner,
          lastMessage: lastMsg,
          unreadCount: row['unread_count'] as int? ?? 0,
          updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int),
        ));
      } catch (_) {}
    }
    return result;
  }

  /// 清除指定用户的离线缓存（登出或清理私有数据时调用）
  Future<void> clearUserCache(String ownerUserId) async {
    if (!isInitialized) return;
    await db.delete('local_message',
        where: 'owner_user_id = ?', whereArgs: [ownerUserId]);
    await db.delete('local_conversation',
        where: 'owner_user_id = ?', whereArgs: [ownerUserId]);
    await db.delete('local_conversation_flag',
        where: 'owner_user_id = ?', whereArgs: [ownerUserId]);
  }

  /// 清理全部本地数据库缓存
  Future<void> clearAll() async {
    if (!isInitialized) return;
    await db.delete('local_message');
    await db.delete('local_conversation');
    await db.delete('local_conversation_flag');
  }

  // --- 会话个性化设置 (置顶 / 消息免打扰) ---

  /// 读取指定用户的全部会话设置，key 为聊天对端 ID
  Future<Map<String, ConversationFlags>> getConversationFlags(
      String ownerUserId) async {
    if (!isInitialized) return {};
    final rows = await db.query(
      'local_conversation_flag',
      where: 'owner_user_id = ?',
      whereArgs: [ownerUserId],
    );
    return {
      for (final row in rows)
        row['partner_id'] as String: ConversationFlags(
          isPinned: (row['is_pinned'] as int? ?? 0) == 1,
          isMuted: (row['is_muted'] as int? ?? 0) == 1,
        ),
    };
  }

  /// 写入或更新单个会话的设置标记（置顶 / 消息免打扰）
  Future<void> setConversationFlag(
    String ownerUserId,
    String partnerId, {
    bool? isPinned,
    bool? isMuted,
  }) async {
    if (!isInitialized) return;
    final existing = await db.query(
      'local_conversation_flag',
      where: 'owner_user_id = ? AND partner_id = ?',
      whereArgs: [ownerUserId, partnerId],
      limit: 1,
    );
    final pinned = isPinned ??
        (existing.isNotEmpty && (existing.first['is_pinned'] as int? ?? 0) == 1);
    final muted = isMuted ??
        (existing.isNotEmpty && (existing.first['is_muted'] as int? ?? 0) == 1);

    await db.insert(
      'local_conversation_flag',
      {
        'owner_user_id': ownerUserId,
        'partner_id': partnerId,
        'is_pinned': pinned ? 1 : 0,
        'is_muted': muted ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// 删除与指定联系人的全部本地消息明细
  Future<void> deleteMessages(String ownerUserId, String partnerId) async {
    if (!isInitialized) return;
    await db.delete(
      'local_message',
      where:
          'owner_user_id = ? AND ((sender_id = ? AND receiver_id = ?) OR (sender_id = ? AND receiver_id = ?))',
      whereArgs: [ownerUserId, ownerUserId, partnerId, partnerId, ownerUserId],
    );
  }

  /// 删除与指定联系人的本地会话索引与个性化设置
  Future<void> deleteConversation(String ownerUserId, String partnerId) async {
    if (!isInitialized) return;
    await db.delete(
      'local_conversation',
      where: 'owner_user_id = ? AND partner_id = ?',
      whereArgs: [ownerUserId, partnerId],
    );
    await db.delete(
      'local_conversation_flag',
      where: 'owner_user_id = ? AND partner_id = ?',
      whereArgs: [ownerUserId, partnerId],
    );
  }

  /// 关闭数据库
  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
      _isInitialized = false;
    }
  }

  // --- 辅助映射 ---

  Map<String, dynamic> _messageToMap(String ownerUserId, MessageModel msg) {
    final effectiveId = msg.id.isNotEmpty
        ? msg.id
        : (msg.clientMsgId.isNotEmpty
            ? msg.clientMsgId
            : 'tmp_${DateTime.now().microsecondsSinceEpoch}');
    return {
      'owner_user_id': ownerUserId,
      'id': effectiveId,
      'client_msg_id': msg.clientMsgId,
      'pair_key': msg.pairKey,
      'seq': msg.seq ?? 0,
      'sender_id': msg.senderId,
      'receiver_id': msg.receiverId,
      'content': msg.content,
      'msg_type': msg.msgType.name.toUpperCase(),
      'file_name': msg.fileName,
      'file_size': msg.fileSize,
      'is_read': msg.isRead ? 1 : 0,
      'recalled': msg.recalled ? 1 : 0,
      'status': msg.status.name,
      'timestamp': msg.timestamp.millisecondsSinceEpoch,
    };
  }

  MessageModel _mapToMessage(Map<String, dynamic> map) {
    final rawType = (map['msg_type'] as String?)?.toUpperCase();
    MessageType type = MessageType.text;
    if (rawType == 'IMAGE') type = MessageType.image;
    if (rawType == 'FILE') type = MessageType.file;

    final rawStatus = map['status'] as String?;
    MessageStatus status = MessageStatus.success;
    if (rawStatus == 'sending') status = MessageStatus.sending;
    if (rawStatus == 'failed') status = MessageStatus.failed;
    final rawSeq = (map['seq'] as num?)?.toInt() ?? 0;

    return MessageModel(
      id: map['id'] as String? ?? '',
      clientMsgId: map['client_msg_id'] as String? ?? '',
      pairKey: map['pair_key'] as String?,
      seq: rawSeq > 0 ? rawSeq : null,
      senderId: map['sender_id'] as String? ?? '',
      receiverId: map['receiver_id'] as String? ?? '',
      content: map['content'] as String? ?? '',
      msgType: type,
      fileName: map['file_name'] as String?,
      fileSize: map['file_size'] as int?,
      isRead: (map['is_read'] as int? ?? 0) == 1,
      recalled: (map['recalled'] as int? ?? 0) == 1,
      status: status,
      timestamp: DateTime.fromMillisecondsSinceEpoch(map['timestamp'] as int),
    );
  }
}

/// 单个会话的本地个性化设置（置顶 / 消息免打扰）
class ConversationFlags {
  final bool isPinned;
  final bool isMuted;

  const ConversationFlags({this.isPinned = false, this.isMuted = false});

  ConversationFlags copyWith({bool? isPinned, bool? isMuted}) {
    return ConversationFlags(
      isPinned: isPinned ?? this.isPinned,
      isMuted: isMuted ?? this.isMuted,
    );
  }
}
