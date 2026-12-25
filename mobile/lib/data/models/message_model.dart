import 'package:icephone_mobile/data/models/user_model.dart';

enum MessageType {
  text,
  image,
  file,
}

enum MessageStatus {
  sending,
  success,
  failed,
}

enum WsConnectionState {
  disconnected,
  connecting,
  connected,
}

DateTime _parseDateTime(dynamic raw) {
  if (raw == null) return DateTime.now();
  try {
    return DateTime.parse(raw.toString());
  } catch (_) {
    return DateTime.now();
  }
}

class MessageModel {
  final String id;
  final String clientMsgId;
  final String? pairKey;
  final int? seq;
  final String senderId;
  final String receiverId;
  final String content;
  final MessageType msgType;
  final bool isRead;
  final bool recalled;
  final DateTime timestamp;
  final String? fileName;
  final int? fileSize;
  final MessageStatus status;

  const MessageModel({
    required this.id,
    required this.clientMsgId,
    this.pairKey,
    this.seq,
    required this.senderId,
    required this.receiverId,
    required this.content,
    this.msgType = MessageType.text,
    this.isRead = false,
    this.recalled = false,
    required this.timestamp,
    this.fileName,
    this.fileSize,
    this.status = MessageStatus.success,
  });

  MessageModel copyWith({
    String? id,
    String? clientMsgId,
    String? pairKey,
    int? seq,
    String? senderId,
    String? receiverId,
    String? content,
    MessageType? msgType,
    bool? isRead,
    bool? recalled,
    DateTime? timestamp,
    String? fileName,
    int? fileSize,
    MessageStatus? status,
  }) {
    return MessageModel(
      id: id ?? this.id,
      clientMsgId: clientMsgId ?? this.clientMsgId,
      pairKey: pairKey ?? this.pairKey,
      seq: seq ?? this.seq,
      senderId: senderId ?? this.senderId,
      receiverId: receiverId ?? this.receiverId,
      content: content ?? this.content,
      msgType: msgType ?? this.msgType,
      isRead: isRead ?? this.isRead,
      recalled: recalled ?? this.recalled,
      timestamp: timestamp ?? this.timestamp,
      fileName: fileName ?? this.fileName,
      fileSize: fileSize ?? this.fileSize,
      status: status ?? this.status,
    );
  }

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    final rawType = json['msgType']?.toString().toUpperCase();
    MessageType type = MessageType.text;
    if (rawType == 'IMAGE') {
      type = MessageType.image;
    } else if (rawType == 'FILE') {
      type = MessageType.file;
    }

    return MessageModel(
      id: json['id'] as String? ?? '',
      clientMsgId: json['clientMsgId'] as String? ?? '',
      pairKey: json['pairKey'] as String?,
      seq: (json['seq'] as num?)?.toInt(),
      senderId: json['senderId'] as String? ?? '',
      receiverId: json['receiverId'] as String? ?? '',
      content: json['content'] as String? ?? '',
      msgType: type,
      isRead: json['isRead'] == true || json['isRead'] == 1,
      recalled: json['recalled'] == true || json['recalled'] == 1,
      timestamp: _parseDateTime(json['timestamp'] ?? json['createTime']),
      fileName: json['fileName'] as String?,
      fileSize: (json['fileSize'] as num?)?.toInt(),
      status: MessageStatus.success,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'clientMsgId': clientMsgId,
      'pairKey': pairKey,
      'seq': seq,
      'senderId': senderId,
      'receiverId': receiverId,
      'content': content,
      'msgType': msgType.name.toUpperCase(),
      'isRead': isRead,
      'recalled': recalled,
      'timestamp': timestamp.toIso8601String(),
      'fileName': fileName,
      'fileSize': fileSize,
      'status': status.name,
    };
  }
}

class ConversationModel {
  final String id;
  final String? pairKey;
  final int lastMsgSeq;
  final int lastReadSeq;
  final int peerReadSeq;
  final int clearedSeq;
  final UserModel partner;
  final MessageModel? lastMessage;
  final int unreadCount;
  final DateTime updatedAt;

  const ConversationModel({
    required this.id,
    this.pairKey,
    this.lastMsgSeq = 0,
    this.lastReadSeq = 0,
    this.peerReadSeq = 0,
    this.clearedSeq = 0,
    required this.partner,
    this.lastMessage,
    this.unreadCount = 0,
    required this.updatedAt,
  });

  ConversationModel copyWith({
    String? id,
    String? pairKey,
    int? lastMsgSeq,
    int? lastReadSeq,
    int? peerReadSeq,
    int? clearedSeq,
    UserModel? partner,
    MessageModel? lastMessage,
    int? unreadCount,
    DateTime? updatedAt,
  }) {
    return ConversationModel(
      id: id ?? this.id,
      pairKey: pairKey ?? this.pairKey,
      lastMsgSeq: lastMsgSeq ?? this.lastMsgSeq,
      lastReadSeq: lastReadSeq ?? this.lastReadSeq,
      peerReadSeq: peerReadSeq ?? this.peerReadSeq,
      clearedSeq: clearedSeq ?? this.clearedSeq,
      partner: partner ?? this.partner,
      lastMessage: lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    final partnerJson = json['partner'] as Map<String, dynamic>? ?? {};
    final lastMsgJson = json['lastMessage'] as Map<String, dynamic>?;

    return ConversationModel(
      id: json['id'] as String? ?? '',
      pairKey: json['pairKey'] as String?,
      lastMsgSeq: (json['lastMsgSeq'] as num?)?.toInt() ?? 0,
      lastReadSeq: (json['lastReadSeq'] as num?)?.toInt() ?? 0,
      peerReadSeq: (json['peerReadSeq'] as num?)?.toInt() ?? 0,
      clearedSeq: (json['clearedSeq'] as num?)?.toInt() ?? 0,
      partner: UserModel.fromJson(partnerJson),
      lastMessage: lastMsgJson != null ? MessageModel.fromJson(lastMsgJson) : null,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      updatedAt: _parseDateTime(json['updatedAt'] ?? json['updateTime']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'pairKey': pairKey,
      'lastMsgSeq': lastMsgSeq,
      'lastReadSeq': lastReadSeq,
      'peerReadSeq': peerReadSeq,
      'clearedSeq': clearedSeq,
      'partner': partner.toJson(),
      'lastMessage': lastMessage?.toJson(),
      'unreadCount': unreadCount,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }
}

class MessageSyncPage {
  final String? pairKey;
  final List<MessageModel> messages;
  final bool hasMore;
  final int nextAfterSeq;
  final int latestSeq;
  final int clearedSeq;

  const MessageSyncPage({
    this.pairKey,
    required this.messages,
    required this.hasMore,
    required this.nextAfterSeq,
    required this.latestSeq,
    required this.clearedSeq,
  });

  factory MessageSyncPage.fromJson(Map<String, dynamic> json) {
    final rawList = json['messages'];
    final messages = rawList is List
        ? rawList
            .whereType<Map<String, dynamic>>()
            .map(MessageModel.fromJson)
            .toList()
        : const <MessageModel>[];

    return MessageSyncPage(
      pairKey: json['pairKey'] as String?,
      messages: messages,
      hasMore: json['hasMore'] == true,
      nextAfterSeq: (json['nextAfterSeq'] as num?)?.toInt() ?? 0,
      latestSeq: (json['latestSeq'] as num?)?.toInt() ?? 0,
      clearedSeq: (json['clearedSeq'] as num?)?.toInt() ?? 0,
    );
  }
}

class ChatWorkspaceSync {
  final DateTime serverTime;
  final List<ConversationModel> conversations;
  final int totalUnreadCount;

  const ChatWorkspaceSync({
    required this.serverTime,
    required this.conversations,
    required this.totalUnreadCount,
  });

  factory ChatWorkspaceSync.fromJson(Map<String, dynamic> json) {
    final rawList = json['conversations'];
    final conversations = rawList is List
        ? rawList
            .whereType<Map<String, dynamic>>()
            .map(ConversationModel.fromJson)
            .toList()
        : const <ConversationModel>[];

    return ChatWorkspaceSync(
      serverTime: _parseDateTime(json['serverTime']),
      conversations: conversations,
      totalUnreadCount: (json['totalUnreadCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class ChatAckEvent {
  final String clientMsgId;
  final String id;
  final String? pairKey;
  final int? seq;
  final String status;
  final DateTime timestamp;

  const ChatAckEvent({
    required this.clientMsgId,
    required this.id,
    this.pairKey,
    this.seq,
    required this.status,
    required this.timestamp,
  });

  bool get isSuccess => status.toUpperCase() == 'SUCCESS';

  factory ChatAckEvent.fromJson(Map<String, dynamic> json) {
    return ChatAckEvent(
      clientMsgId: json['clientMsgId'] as String? ?? '',
      id: json['id'] as String? ?? '',
      pairKey: json['pairKey'] as String?,
      seq: (json['seq'] as num?)?.toInt(),
      status: json['status'] as String? ?? '',
      timestamp: _parseDateTime(json['timestamp']),
    );
  }
}

class ChatReadReceiptEvent {
  final String? pairKey;
  final String peerId;
  final int upToSeq;
  final DateTime timestamp;

  const ChatReadReceiptEvent({
    this.pairKey,
    required this.peerId,
    required this.upToSeq,
    required this.timestamp,
  });

  factory ChatReadReceiptEvent.fromJson(Map<String, dynamic> json) {
    return ChatReadReceiptEvent(
      pairKey: json['pairKey'] as String?,
      peerId: json['peerId'] as String? ?? '',
      upToSeq: (json['upToSeq'] as num?)?.toInt() ?? 0,
      timestamp: _parseDateTime(json['timestamp']),
    );
  }
}

class WsErrorEvent {
  final int code;
  final String? clientMsgId;
  final String message;
  final DateTime timestamp;

  const WsErrorEvent({
    required this.code,
    this.clientMsgId,
    required this.message,
    required this.timestamp,
  });

  factory WsErrorEvent.fromJson(Map<String, dynamic> json) {
    return WsErrorEvent(
      code: (json['code'] as num?)?.toInt() ?? 500,
      clientMsgId: json['clientMsgId'] as String?,
      message: json['message'] as String? ?? '信令处理失败',
      timestamp: _parseDateTime(json['timestamp']),
    );
  }
}
