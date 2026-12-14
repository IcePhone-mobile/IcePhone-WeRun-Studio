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

class MessageModel {
  final String id;
  final String clientMsgId;
  final String senderId;
  final String receiverId;
  final String content;
  final MessageType msgType;
  final bool isRead;
  final DateTime timestamp;
  final String? fileName;
  final int? fileSize;
  final MessageStatus status;

  const MessageModel({
    required this.id,
    required this.clientMsgId,
    required this.senderId,
    required this.receiverId,
    required this.content,
    this.msgType = MessageType.text,
    this.isRead = false,
    required this.timestamp,
    this.fileName,
    this.fileSize,
    this.status = MessageStatus.success,
  });

  MessageModel copyWith({
    String? id,
    String? clientMsgId,
    String? senderId,
    String? receiverId,
    String? content,
    MessageType? msgType,
    bool? isRead,
    DateTime? timestamp,
    String? fileName,
    int? fileSize,
    MessageStatus? status,
  }) {
    return MessageModel(
      id: id ?? this.id,
      clientMsgId: clientMsgId ?? this.clientMsgId,
      senderId: senderId ?? this.senderId,
      receiverId: receiverId ?? this.receiverId,
      content: content ?? this.content,
      msgType: msgType ?? this.msgType,
      isRead: isRead ?? this.isRead,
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

    DateTime parsedTime;
    final timeStr = json['timestamp'] ?? json['createTime'];
    try {
      parsedTime = timeStr != null ? DateTime.parse(timeStr.toString()) : DateTime.now();
    } catch (_) {
      parsedTime = DateTime.now();
    }

    return MessageModel(
      id: json['id'] as String? ?? '',
      clientMsgId: json['clientMsgId'] as String? ?? '',
      senderId: json['senderId'] as String? ?? '',
      receiverId: json['receiverId'] as String? ?? '',
      content: json['content'] as String? ?? '',
      msgType: type,
      isRead: json['isRead'] == true || json['isRead'] == 1,
      timestamp: parsedTime,
      fileName: json['fileName'] as String?,
      fileSize: (json['fileSize'] as num?)?.toInt(),
      status: MessageStatus.success,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'clientMsgId': clientMsgId,
      'senderId': senderId,
      'receiverId': receiverId,
      'content': content,
      'msgType': msgType.name.toUpperCase(),
      'isRead': isRead,
      'timestamp': timestamp.toIso8601String(),
      'fileName': fileName,
      'fileSize': fileSize,
      'status': status.name,
    };
  }
}

class ConversationModel {
  final String id;
  final UserModel partner;
  final MessageModel? lastMessage;
  final int unreadCount;
  final DateTime updatedAt;

  const ConversationModel({
    required this.id,
    required this.partner,
    this.lastMessage,
    this.unreadCount = 0,
    required this.updatedAt,
  });

  ConversationModel copyWith({
    String? id,
    UserModel? partner,
    MessageModel? lastMessage,
    int? unreadCount,
    DateTime? updatedAt,
  }) {
    return ConversationModel(
      id: id ?? this.id,
      partner: partner ?? this.partner,
      lastMessage: lastMessage ?? this.lastMessage,
      unreadCount: unreadCount ?? this.unreadCount,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory ConversationModel.fromJson(Map<String, dynamic> json) {
    DateTime parsedTime;
    final timeStr = json['updatedAt'] ?? json['updateTime'];
    try {
      parsedTime = timeStr != null ? DateTime.parse(timeStr.toString()) : DateTime.now();
    } catch (_) {
      parsedTime = DateTime.now();
    }

    final partnerJson = json['partner'] as Map<String, dynamic>? ?? {};
    final lastMsgJson = json['lastMessage'] as Map<String, dynamic>?;

    return ConversationModel(
      id: json['id'] as String? ?? '',
      partner: UserModel.fromJson(partnerJson),
      lastMessage: lastMsgJson != null ? MessageModel.fromJson(lastMsgJson) : null,
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
      updatedAt: parsedTime,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'partner': partner.toJson(),
      'lastMessage': lastMessage?.toJson(),
      'unreadCount': unreadCount,
      'updatedAt': updatedAt.toIso8601String(),
    };
  }
}
