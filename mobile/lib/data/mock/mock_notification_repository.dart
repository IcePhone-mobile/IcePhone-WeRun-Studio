import 'package:icephone_mobile/data/models/notification_model.dart';
import 'package:icephone_mobile/data/repositories/notification_repository.dart';

/// 离线演示：与后端固定文案模板保持一致，不携带会议名称
class MockNotificationRepository implements INotificationRepository {
  MockNotificationRepository() {
    final now = DateTime.now();
    _items = [
      AppNotification(
        id: 'nt_mock_1',
        eventType: 'MEETING_INVITED',
        objectType: 'meeting',
        objectId: 'mt_2',
        route: 'meeting/mt_2',
        title: '会议邀请',
        body: '有一场会议邀请你在开始前回应，请前往会议详情接受或请假。',
        status: 'pending',
        createdAt: now.subtract(const Duration(hours: 3)),
      ),
      AppNotification(
        id: 'nt_mock_2',
        eventType: 'MEETING_RESCHEDULED',
        objectType: 'meeting',
        objectId: 'mt_4',
        route: 'meeting/mt_4',
        title: '会议时间已变更',
        body: '有一场会议的安排已更新，请确认新的时间是否参加。',
        status: 'pending',
        createdAt: now.subtract(const Duration(days: 1)),
      ),
      AppNotification(
        id: 'nt_mock_3',
        eventType: 'MEETING_CANCELED',
        objectType: 'meeting',
        objectId: 'mt_5',
        route: 'meeting/mt_5',
        title: '会议已取消',
        body: '有一场会议已取消，本提醒无需处理。',
        status: 'read',
        readAt: now.subtract(const Duration(days: 2)),
        createdAt: now.subtract(const Duration(days: 3)),
      ),
    ];
  }

  late List<AppNotification> _items;

  @override
  Future<NotificationInbox> fetch({bool unreadOnly = false}) async {
    final visible = unreadOnly
        ? _items.where((n) => n.isUnread).toList()
        : List<AppNotification>.from(_items);
    return NotificationInbox(
      items: visible,
      unreadCount: _items.where((n) => n.isUnread).length,
    );
  }

  @override
  Future<void> markRead(String id) async {
    _items = _items
        .map(
          (n) => n.id == id && n.isUnread
              ? n.copyWith(status: 'read', readAt: DateTime.now())
              : n,
        )
        .toList();
  }

  @override
  Future<void> markAllRead() async {
    final now = DateTime.now();
    _items = _items
        .map(
          (n) => n.isUnread ? n.copyWith(status: 'read', readAt: now) : n,
        )
        .toList();
  }
}
