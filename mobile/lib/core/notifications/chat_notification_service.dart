import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// 聊天消息系统通知能力抽象。
///
/// 把通知能力从 [ChatViewModel] 中抽离出来，既避免 ViewModel 直接依赖
/// 平台插件，也便于测试注入假实现来验证三条提醒规则：
/// 「免打扰静默 / 正在查看该会话不打扰 / 前台不弹系统通知」。
abstract class IChatNotificationService {
  /// 应用是否处于前台可见状态（前台只更新界面，不弹系统通知）
  bool get isAppInForeground;

  /// 用户点击系统通知后希望打开的会话对端 ID
  Stream<String> get openConversationStream;

  Future<void> initialize();

  /// 取走冷启动阶段由通知携带的会话 ID（只消费一次）
  String? takePendingOpenPartnerId();

  /// 申请通知运行时权限（Android 13+ / iOS）
  Future<void> requestPermission();

  /// 弹出一条聊天消息通知（同一会话复用同一通知 ID，新消息覆盖旧通知）
  Future<void> showChatMessage({
    required String partnerId,
    required String senderName,
    required String body,
  });

  /// 撤销某个会话尚未被点击的通知（进入该会话时调用）
  Future<void> cancelForConversation(String partnerId);

  /// 清空全部聊天通知（退出登录时调用）
  Future<void> cancelAll();
}

/// 基于 flutter_local_notifications 的本地通知实现。
///
/// 采用高重要性渠道，保证收到消息时能触发系统横幅（heads-up）与通知栏提醒；
/// 同一会话固定使用一个通知 ID，多条消息只保留最新一条，避免通知栏被刷屏。
class LocalChatNotificationService extends IChatNotificationService
    with WidgetsBindingObserver {
  LocalChatNotificationService._();

  static final LocalChatNotificationService instance =
      LocalChatNotificationService._();

  static const String _channelId = 'chat_messages';
  static const String _channelName = '聊天消息';
  static const String _channelDescription = '收到新的聊天消息时在系统通知栏提醒';
  static const String _icon = 'ic_stat_chat';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final StreamController<String> _openController =
      StreamController<String>.broadcast();

  bool _initialized = false;
  bool _isAppInForeground = true;
  String? _pendingOpenPartnerId;

  @override
  bool get isAppInForeground => _isAppInForeground;

  @override
  Stream<String> get openConversationStream => _openController.stream;

  @override
  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    WidgetsBinding.instance.addObserver(this);

    // 桌面 / Web 不做系统通知，仅移动端生效
    if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;

    final settings = InitializationSettings(
      android: const AndroidInitializationSettings(_icon),
      iOS: const DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      ),
    );

    await _plugin.initialize(
      settings: settings,
      onDidReceiveNotificationResponse: _handleNotificationTap,
    );

    // App 被通知冷启动时先暂存目标会话，等登录完成后再打开
    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true) {
      final payload = launchDetails?.notificationResponse?.payload;
      if (payload != null && payload.isNotEmpty) {
        _pendingOpenPartnerId = payload;
      }
    }
  }

  @override
  String? takePendingOpenPartnerId() {
    final partnerId = _pendingOpenPartnerId;
    _pendingOpenPartnerId = null;
    return partnerId;
  }

  @override
  Future<void> requestPermission() async {
    if (!_initialized || kIsWeb) return;
    try {
      if (Platform.isAndroid) {
        await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission();
      } else if (Platform.isIOS) {
        await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, badge: true, sound: true);
      }
    } catch (error) {
      debugPrint('申请通知权限失败: $error');
    }
  }

  @override
  Future<void> showChatMessage({
    required String partnerId,
    required String senderName,
    required String body,
  }) async {
    if (!_initialized || kIsWeb) return;
    if (!Platform.isAndroid && !Platform.isIOS) return;

    final androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDescription,
      icon: _icon,
      importance: Importance.max,
      priority: Priority.high,
      category: AndroidNotificationCategory.message,
      styleInformation: BigTextStyleInformation(body),
      ticker: '新消息',
      autoCancel: true,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      threadIdentifier: _channelId,
    );

    try {
      await _plugin.show(
        id: _notificationId(partnerId),
        title: senderName,
        body: body,
        notificationDetails: NotificationDetails(
          android: androidDetails,
          iOS: iosDetails,
        ),
        payload: partnerId,
      );
    } catch (error) {
      debugPrint('展示聊天消息通知失败: $error');
    }
  }

  @override
  Future<void> cancelForConversation(String partnerId) async {
    if (!_initialized || kIsWeb) return;
    try {
      await _plugin.cancel(id: _notificationId(partnerId));
    } catch (_) {}
  }

  @override
  Future<void> cancelAll() async {
    _pendingOpenPartnerId = null;
    if (!_initialized || kIsWeb) return;
    try {
      await _plugin.cancelAll();
    } catch (_) {}
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _isAppInForeground = true;
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.detached) {
      _isAppInForeground = false;
    }
  }

  void _handleNotificationTap(NotificationResponse response) {
    final partnerId = response.payload;
    if (partnerId == null || partnerId.isEmpty) return;
    _pendingOpenPartnerId = partnerId;
    _openController.add(partnerId);
  }

  /// 会话与通知 ID 的稳定映射，保证同一会话的多条消息只占一个通知槽位
  int _notificationId(String partnerId) => partnerId.hashCode & 0x7fffffff;
}
