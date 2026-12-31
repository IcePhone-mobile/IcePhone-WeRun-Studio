import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/data/models/notification_model.dart';
import 'package:icephone_mobile/data/repositories/notification_repository.dart';

/// 基于真实后端（/api/notifications）的通知仓储
class HttpNotificationRepository implements INotificationRepository {
  HttpNotificationRepository({ApiClient? apiClient})
    : _client = apiClient ?? ApiClient.instance;

  final ApiClient _client;

  @override
  Future<NotificationInbox> fetch({bool unreadOnly = false}) async {
    final data = await _client.get(
      '/api/notifications',
      queryParams: {'unreadOnly': unreadOnly},
    );
    if (data is Map<String, dynamic>) return NotificationInbox.fromJson(data);
    return const NotificationInbox();
  }

  @override
  Future<void> markRead(String id) async {
    await _client.post('/api/notifications/$id/read');
  }

  @override
  Future<void> markAllRead() async {
    await _client.post('/api/notifications/read-all');
  }
}
