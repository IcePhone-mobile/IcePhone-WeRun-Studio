/// 系统通知：标题与正文由服务端固定模板下发，前端只负责展示
class AppNotification {
  final String id;
  final String eventType;
  final String? objectType;
  final String? objectId;
  final String? route;
  final String title;
  final String body;
  final String status;
  final DateTime? readAt;
  final DateTime? createdAt;

  const AppNotification({
    required this.id,
    required this.eventType,
    this.objectType,
    this.objectId,
    this.route,
    required this.title,
    required this.body,
    this.status = 'pending',
    this.readAt,
    this.createdAt,
  });

  bool get isUnread => status == 'pending';

  bool get isRevoked => status == 'revoked';

  /// route 形如 meeting/mt_2，仅用于定位页面，不作为授权凭据
  String? get meetingId {
    final value = route;
    if (value == null) return null;
    if (!value.startsWith('meeting/')) return null;
    final id = value.substring('meeting/'.length);
    return id.isEmpty ? null : id;
  }

  AppNotification copyWith({String? status, DateTime? readAt}) {
    return AppNotification(
      id: id,
      eventType: eventType,
      objectType: objectType,
      objectId: objectId,
      route: route,
      title: title,
      body: body,
      status: status ?? this.status,
      readAt: readAt ?? this.readAt,
      createdAt: createdAt,
    );
  }

  factory AppNotification.fromJson(Map<String, dynamic> json) {
    return AppNotification(
      id: json['id'] as String? ?? '',
      eventType: json['eventType'] as String? ?? '',
      objectType: json['objectType'] as String?,
      objectId: json['objectId'] as String?,
      route: json['route'] as String?,
      title: json['title'] as String? ?? '系统提醒',
      body: json['body'] as String? ?? '',
      status: json['status'] as String? ?? 'pending',
      readAt: DateTime.tryParse(json['readAt'] as String? ?? ''),
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? ''),
    );
  }
}

/// 通知中心列表：未读数与知悉消息相互独立
class NotificationInbox {
  final List<AppNotification> items;
  final int unreadCount;

  const NotificationInbox({this.items = const [], this.unreadCount = 0});

  factory NotificationInbox.fromJson(Map<String, dynamic> json) {
    final raw = json['items'];
    return NotificationInbox(
      items: raw is List
          ? raw
                .whereType<Map<String, dynamic>>()
                .map(AppNotification.fromJson)
                .toList()
          : const [],
      unreadCount: (json['unreadCount'] as num?)?.toInt() ?? 0,
    );
  }
}
