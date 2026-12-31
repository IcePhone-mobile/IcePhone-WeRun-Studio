import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/data/models/notification_model.dart';
import 'package:icephone_mobile/data/repositories/notification_repository.dart';

/// 通知中心状态：列表、未读数与标记已读
class NotificationViewModel extends ChangeNotifier {
  NotificationViewModel({required this.repository});

  final INotificationRepository repository;

  List<AppNotification> _items = const [];
  int _unreadCount = 0;
  bool _isLoading = false;
  bool _unreadOnly = false;
  String? _errorMessage;
  bool _disposed = false;

  List<AppNotification> get items => _items;

  int get unreadCount => _unreadCount;

  bool get isLoading => _isLoading;

  bool get unreadOnly => _unreadOnly;

  String? get errorMessage => _errorMessage;

  /// 进入会议页时拉一次未读数，失败不阻塞主流程
  Future<void> refreshUnreadCount() async {
    try {
      final inbox = await repository.fetch();
      _unreadCount = inbox.unreadCount;
      _items = inbox.items;
      _safeNotify();
    } catch (_) {
      // 未读数失败保持原值，不弹错误
    }
  }

  Future<void> load({bool? unreadOnly}) async {
    if (unreadOnly != null) _unreadOnly = unreadOnly;
    _isLoading = true;
    _errorMessage = null;
    _safeNotify();
    try {
      final inbox = await repository.fetch(unreadOnly: _unreadOnly);
      _items = inbox.items;
      _unreadCount = inbox.unreadCount;
    } catch (error) {
      _errorMessage = error.toString();
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  Future<bool> markRead(String id) async {
    final index = _items.indexWhere((n) => n.id == id);
    if (index < 0) return true;
    final target = _items[index];
    if (!target.isUnread) return true;
    try {
      await repository.markRead(id);
      if (_unreadOnly) {
        _items = _items.where((item) => item.id != id).toList();
      } else {
        final now = DateTime.now();
        _items = [
          for (final item in _items)
            item.id == id ? item.copyWith(status: 'read', readAt: now) : item,
        ];
      }
      _unreadCount = _unreadCount > 0 ? _unreadCount - 1 : 0;
      _errorMessage = null;
      _safeNotify();
      return true;
    } catch (error) {
      _errorMessage = error.toString();
      _safeNotify();
      return false;
    }
  }

  /// 调用后端批量已读接口，避免逐条请求
  Future<bool> markAllRead() async {
    if (_unreadCount == 0 && !_items.any((n) => n.isUnread)) return true;
    try {
      await repository.markAllRead();
      if (_unreadOnly) {
        _items = const [];
      } else {
        final now = DateTime.now();
        _items = [
          for (final item in _items)
            item.isUnread ? item.copyWith(status: 'read', readAt: now) : item,
        ];
      }
      _unreadCount = 0;
      _errorMessage = null;
      _safeNotify();
      return true;
    } catch (error) {
      _errorMessage = error.toString();
      _safeNotify();
      return false;
    }
  }

  void _safeNotify() {
    if (_disposed) return;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
