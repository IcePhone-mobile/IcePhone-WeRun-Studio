import 'package:icephone_mobile/data/models/notification_model.dart';

/// 通知中心仓储：只读列表与标记已读，已读不代表已处理
abstract class INotificationRepository {
  Future<NotificationInbox> fetch({bool unreadOnly = false});

  Future<void> markRead(String id);

  Future<void> markAllRead();
}
