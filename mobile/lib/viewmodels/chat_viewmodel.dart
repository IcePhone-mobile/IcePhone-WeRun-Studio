import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/core/notifications/chat_notification_service.dart';
import 'package:icephone_mobile/core/storage/local_chat_db.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/chat_repository.dart';

class ChatViewModel extends ChangeNotifier {
  final IChatRepository _chatRepo;
  final IChatNotificationService _notificationService;

  List<ConversationModel> _recentConversations = [];
  List<UserModel> _contacts = [];
  List<MessageModel> _messages = [];

  bool _isLoadingRecent = false;
  bool _isLoadingContacts = false;
  bool _isRefreshingContacts = false;
  bool _isLoadingMessages = false;
  String? _activePartnerId;

  Timer? _realtimeTicker;
  Timer? _activeChatTimer;
  String? _syncedUserId;
  StreamSubscription<MessageModel>? _messageSubscription;
  StreamSubscription<String>? _openConversationSubscription;
  final Map<String, ConversationFlags> _conversationFlags = {};

  /// 由系统通知点击带过来的待打开会话（消费一次即清空）
  String? _pendingOpenPartnerId;

  ChatViewModel({
    required IChatRepository chatRepository,
    IChatNotificationService? notificationService,
  }) : _chatRepo = chatRepository,
       _notificationService =
           notificationService ?? LocalChatNotificationService.instance {
    _initMessageSubscription();
    _initNotificationOpenStream();
  }

  void _initMessageSubscription() {
    _messageSubscription = _chatRepo.messageStream.listen((msg) {
      if (_syncedUserId == null) return;
      final currentUserId = _syncedUserId!;
      // 对方发来的新消息：先按免打扰/当前会话/前后台规则决定是否弹系统通知
      if (msg.receiverId == currentUserId && msg.senderId != currentUserId) {
        _notifyIncomingMessage(msg);
      }
      if (msg.senderId == _syncedUserId || msg.receiverId == _syncedUserId) {
        // 如果正在单聊，则将收到的消息加入消息列表（去重与状态同步）
        if (_activePartnerId != null &&
            (msg.senderId == _activePartnerId || msg.receiverId == _activePartnerId)) {
          final existingIdx = _messages.indexWhere(
            (m) => (m.clientMsgId.isNotEmpty && m.clientMsgId == msg.clientMsgId) ||
                   (m.id.isNotEmpty && m.id == msg.id),
          );
          if (existingIdx != -1) {
            _messages[existingIdx] = msg.copyWith(status: MessageStatus.success);
          } else {
            _messages.add(msg.copyWith(status: MessageStatus.success));
          }
          // 当前处于该聊天界面，该消息即刻视为已读，同步清零本地计数并通知服务端落盘
          final idx = _recentConversations.indexWhere((c) => c.partner.id == _activePartnerId);
          if (idx != -1) {
            _recentConversations[idx] = _recentConversations[idx].copyWith(unreadCount: 0);
          }
          _chatRepo.markAsRead(_syncedUserId!, _activePartnerId!);
          notifyListeners();
        }
        // 即时静默刷新“最近”会话列表与未读数
        loadConversations(_syncedUserId!, silent: true);
      }
    });
  }

  /// 监听通知点击：App 运行中点击直接通知界面，冷启动则先暂存待登录后消费
  void _initNotificationOpenStream() {
    _pendingOpenPartnerId = _notificationService.takePendingOpenPartnerId();
    _openConversationSubscription = _notificationService.openConversationStream
        .listen((partnerId) {
          _pendingOpenPartnerId = partnerId;
          notifyListeners();
        });
  }

  /// 是否弹系统通知：正在查看该会话、免打扰会话、应用前台这三种情况都不弹
  void _notifyIncomingMessage(MessageModel msg) {
    final partnerId = msg.senderId;
    if (partnerId.isEmpty) return;
    // 界面已经能看到这条消息，无需再提醒
    if (_activePartnerId == partnerId) return;
    // 免打扰会话完全静默：不弹通知、不出声、不振动
    if (isMuted(partnerId)) return;
    // 前台只更新界面未读红点，不弹系统通知（对齐微信行为）
    if (_notificationService.isAppInForeground) return;

    unawaited(
      _notificationService.showChatMessage(
        partnerId: partnerId,
        senderName: _partnerName(partnerId),
        body: _messagePreview(msg),
      ),
    );
  }

  String _partnerName(String partnerId) {
    for (final contact in _contacts) {
      if (contact.id == partnerId) return contact.name;
    }
    for (final conversation in _recentConversations) {
      if (conversation.partner.id == partnerId) {
        return conversation.partner.name;
      }
    }
    return '新消息';
  }

  String _messagePreview(MessageModel msg) {
    switch (msg.msgType) {
      case MessageType.text:
        return msg.content;
      case MessageType.image:
        return '[图片]';
      case MessageType.file:
        final name = msg.fileName;
        return (name == null || name.isEmpty) ? '[文件]' : '[文件] $name';
    }
  }

  List<ConversationModel> get conversations => _recentConversations;
  List<ConversationModel> get recentConversations => _recentConversations;
  List<UserModel> get contacts => _contacts;

  Map<String, List<UserModel>> get contactGroups {
    final groups = <String, List<UserModel>>{
      for (final department in DepartmentConstants.studentOrganizations)
        department: [],
      DepartmentConstants.teacherDept: [],
    };
    for (final contact in _contacts) {
      groups.putIfAbsent(contact.department, () => []).add(contact);
    }
    return groups;
  }
  List<MessageModel> get messages => _messages;
  String? get activePartnerId => _activePartnerId;
  String? get syncedUserId => _syncedUserId;

  /// 通知点击后待打开的会话对端 ID（由外层消费）
  String? get pendingOpenPartnerId => _pendingOpenPartnerId;

  /// 取走待打开的会话 ID，避免重复跳转
  String? takePendingOpenPartnerId() {
    final partnerId = _pendingOpenPartnerId;
    _pendingOpenPartnerId = null;
    return partnerId;
  }

  bool get isLoadingConversations => _isLoadingRecent;
  bool get isLoadingRecent => _isLoadingRecent;
  bool get isLoadingContacts => _isLoadingContacts;
  bool get isRefreshingContacts => _isRefreshingContacts;
  bool get isLoadingMessages => _isLoadingMessages;

  /// 该会话是否被置顶
  bool isPinned(String partnerId) => _conversationFlags[partnerId]?.isPinned ?? false;

  /// 该会话是否开启消息免打扰
  bool isMuted(String partnerId) => _conversationFlags[partnerId]?.isMuted ?? false;

  int get totalUnreadCount => _recentConversations
      .where((c) => !isMuted(c.partner.id))
      .fold(0, (sum, c) => sum + c.unreadCount);

  @override
  void dispose() {
    _messageSubscription?.cancel();
    _openConversationSubscription?.cancel();
    _activeChatTimer?.cancel();
    stopRealtimeSync();
    super.dispose();
  }

  /// 彻底清空所有用户私有缓存（退出登录、会话过期、或切换账号时调用）
  void clearSession({bool notify = true, bool? clearPendingOpen}) {
    final shouldClearPending = clearPendingOpen ?? (_syncedUserId != null);
    stopRealtimeSync();
    _activeChatTimer?.cancel();
    _activeChatTimer = null;
    _recentConversations = [];
    _contacts = [];
    _messages = [];
    _conversationFlags.clear();
    _activePartnerId = null;
    // 仅冷启动尚未绑定用户时保留 _pendingOpenPartnerId，避免登录恢复前丢失目标会话；
    // 主动退出、会话过期或切换账号时清空，防止跨账号残留。
    if (shouldClearPending) {
      _pendingOpenPartnerId = null;
    }
    _isLoadingRecent = false;
    _isLoadingContacts = false;
    _isRefreshingContacts = false;
    _isLoadingMessages = false;
    _syncedUserId = null;
    // 退出登录后不应留下任何聊天通知
    unawaited(_notificationService.cancelAll());
    if (notify) {
      notifyListeners();
    }
  }

  /// 开启即时通讯自动刷新机制 (默认启用周期轮询，每 2 秒静默拉取一次最新会话状态)
  void startRealtimeSync(String currentUserId, {bool periodic = true}) {
    if (_syncedUserId == currentUserId && (!periodic || _realtimeTicker != null)) return;

    // 若绑定的用户发生变更，先同步清空前一用户的脏数据，防止首帧出现闪烁
    if (_syncedUserId != null && _syncedUserId != currentUserId) {
      _recentConversations = [];
      _contacts = [];
      _messages = [];
      _activePartnerId = null;
    }

    _realtimeTicker?.cancel();
    _syncedUserId = currentUserId;

    // 载入本地保存的会话个性化设置（置顶 / 消息免打扰）
    _loadConversationFlags(currentUserId);

    // 立即执行一次加载
    loadConversations(currentUserId, silent: false);
    loadContacts(currentUserId);

    if (periodic) {
      _realtimeTicker = Timer.periodic(const Duration(seconds: 2), (_) {
        if (_syncedUserId != null) {
          loadConversations(_syncedUserId!, silent: true);
        }
      });
    }
  }

  /// 暂时挂起会话列表的定时轮询 (如进入单聊时)，但不清空 _syncedUserId
  void pauseListPolling() {
    _realtimeTicker?.cancel();
    _realtimeTicker = null;
  }

  /// 彻底停止即时轮询并注销绑定
  void stopRealtimeSync() {
    _realtimeTicker?.cancel();
    _realtimeTicker = null;
    _syncedUserId = null;
  }

  /// 加载“最近”会话列表 (仅发过消息的联系人)
  Future<void> loadConversations(String currentUserId, {bool silent = false}) async {
    // 优先尝试从本地 SQLite 读取离线秒开缓存
    if (!silent && _recentConversations.isEmpty && LocalChatDb.instance.isInitialized) {
      final cached = await LocalChatDb.instance.getRecentConversations(currentUserId);
      if (cached.isNotEmpty) {
        _recentConversations = cached;
        notifyListeners();
      } else {
        _isLoadingRecent = true;
        notifyListeners();
      }
    } else if (!silent && _recentConversations.isEmpty) {
      _isLoadingRecent = true;
      notifyListeners();
    }

    try {
      final list = await _chatRepo.getRecentConversations(currentUserId);
      // 若当前用户正处于某单聊中，该单聊未读数强制清零防并发误标
      if (_activePartnerId != null) {
        final activeIdx = list.indexWhere((c) => c.partner.id == _activePartnerId);
        if (activeIdx != -1) {
          list[activeIdx] = list[activeIdx].copyWith(unreadCount: 0);
        }
      }
      _recentConversations = list;
    } catch (_) {
      // 离线/弱网降级保障
      if (LocalChatDb.instance.isInitialized) {
        final cached = await LocalChatDb.instance.getRecentConversations(currentUserId);
        if (cached.isNotEmpty) {
          _recentConversations = cached;
        }
      }
    }

    if (!silent) {
      _isLoadingRecent = false;
    }
    _sortConversations();
    notifyListeners();
  }

  /// 读取本地 SQLite 中保存的会话个性化设置
  Future<void> _loadConversationFlags(String currentUserId) async {
    if (!LocalChatDb.instance.isInitialized) return;
    try {
      final flags = await LocalChatDb.instance.getConversationFlags(currentUserId);
      if (_syncedUserId != currentUserId) return;
      _conversationFlags
        ..clear()
        ..addAll(flags);
      _sortConversations();
      notifyListeners();
    } catch (_) {}
  }

  /// 置顶会话统一排在列表最前方，其余按最近活动时间倒序
  void _sortConversations() {
    _recentConversations.sort((a, b) {
      final aPinned = isPinned(a.partner.id) ? 1 : 0;
      final bPinned = isPinned(b.partner.id) ? 1 : 0;
      if (aPinned != bPinned) return bPinned.compareTo(aPinned);
      return b.updatedAt.compareTo(a.updatedAt);
    });
  }

  /// 设置或取消置顶会话
  Future<void> setConversationPinned(
    String currentUserId,
    String partnerId,
    bool pinned,
  ) async {
    final flags = _conversationFlags[partnerId] ?? const ConversationFlags();
    _conversationFlags[partnerId] = flags.copyWith(isPinned: pinned);
    if (LocalChatDb.instance.isInitialized) {
      await LocalChatDb.instance
          .setConversationFlag(currentUserId, partnerId, isPinned: pinned);
    }
    _sortConversations();
    notifyListeners();
  }

  /// 设置或取消消息免打扰
  Future<void> setConversationMuted(
    String currentUserId,
    String partnerId,
    bool muted,
  ) async {
    final flags = _conversationFlags[partnerId] ?? const ConversationFlags();
    _conversationFlags[partnerId] = flags.copyWith(isMuted: muted);
    if (LocalChatDb.instance.isInitialized) {
      await LocalChatDb.instance
          .setConversationFlag(currentUserId, partnerId, isMuted: muted);
    }
    notifyListeners();
  }

  /// 清空与指定联系人的聊天记录（服务端数据库 + 本地缓存）
  ///
  /// 返回 false 表示服务端同步失败（本地仍已完成清理）。
  Future<bool> clearChatHistory(String currentUserId, String partnerId) async {
    bool remoteSucceeded = true;
    try {
      await _chatRepo.clearChatHistory(currentUserId, partnerId);
    } catch (_) {
      remoteSucceeded = false;
    }

    if (LocalChatDb.instance.isInitialized) {
      await LocalChatDb.instance.deleteMessages(currentUserId, partnerId);
      await LocalChatDb.instance.deleteConversation(currentUserId, partnerId);
    }

    _conversationFlags.remove(partnerId);
    if (_activePartnerId == partnerId) {
      _messages = [];
    }
    _recentConversations.removeWhere((c) => c.partner.id == partnerId);
    notifyListeners();
    return remoteSucceeded;
  }

  /// 加载联系人列表
  Future<void> loadContacts(String currentUserId) async {
    _isLoadingContacts = true;
    notifyListeners();

    try {
      _contacts = await _chatRepo.getAllContacts(currentUserId);
    } catch (_) {
      // 请求失败时保留原列表，避免联系人区永远停在加载中
    } finally {
      _isLoadingContacts = false;
      notifyListeners();
    }
  }

  /// 联系人部分专属：通过刷新按钮向后端数据库发起查询
  Future<void> refreshContactsFromDatabase(String currentUserId) async {
    _isRefreshingContacts = true;
    notifyListeners();

    try {
      _contacts = await _chatRepo.refreshContactsFromDatabase(currentUserId);
    } catch (_) {
      // 刷新失败时保留原列表，由下拉手势再次触发
    } finally {
      _isRefreshingContacts = false;
      notifyListeners();
    }
  }

  /// 按用户 ID 找到可进入会话的对端资料（优先内存，其次重新拉取联系人）
  Future<UserModel?> resolvePartner(String partnerId) async {
    for (final contact in _contacts) {
      if (contact.id == partnerId) return contact;
    }
    for (final conversation in _recentConversations) {
      if (conversation.partner.id == partnerId) return conversation.partner;
    }
    final currentUserId = _syncedUserId;
    if (currentUserId == null) return null;
    try {
      _contacts = await _chatRepo.getAllContacts(currentUserId);
      notifyListeners();
    } catch (_) {
      return null;
    }
    for (final contact in _contacts) {
      if (contact.id == partnerId) return contact;
    }
    return null;
  }

  /// 登录进入主界面后申请通知权限（系统只会真正弹一次授权框）
  Future<void> requestNotificationPermission() =>
      _notificationService.requestPermission();

  /// 当前仓储是否支持模拟对方来信（仅离线 Mock 环境提供）
  bool get canSimulateIncomingMessage =>
      _chatRepo is ChatIncomingMessageSimulator;

  /// 模拟一条对方来信，便于无后端、单设备时验证提醒链路
  Future<void> simulateIncomingMessage() async {
    final currentUserId = _syncedUserId;
    final repo = _chatRepo;
    if (currentUserId == null || repo is! ChatIncomingMessageSimulator) return;
    await (repo as ChatIncomingMessageSimulator).simulateIncomingMessage(
      currentUserId,
    );
  }

  /// 进入与特定联系人的单聊会话 (断网秒开 + 后台静默增量刷新 + 双向会话实时同步)
  Future<void> enterChat(String currentUserId, String partnerId) async {
    _activePartnerId = partnerId;
    _syncedUserId ??= currentUserId;
    // 进入会话即视为看过，撤掉该会话尚未点击的系统通知
    unawaited(_notificationService.cancelForConversation(partnerId));

    // 1. 优先从本地 SQLite 数据库秒开拉取历史消息，实现 0ms 视觉直达
    if (LocalChatDb.instance.isInitialized) {
      final cached = await LocalChatDb.instance.getMessages(currentUserId, partnerId);
      if (cached.isNotEmpty) {
        _messages = cached;
        _isLoadingMessages = false;
        notifyListeners();
      } else {
        _isLoadingMessages = true;
        notifyListeners();
      }
    } else {
      _isLoadingMessages = true;
      notifyListeners();
    }

    // 2. 发起网络请求获取最新数据并同步本地数据库
    try {
      final latest = await _chatRepo.getMessages(currentUserId, partnerId);
      _messages = latest;
    } catch (_) {
      // 弱网或断网时保持本地离线缓存不变
    }

    await _chatRepo.markAsRead(currentUserId, partnerId);

    // 局部更新该会话未读计数
    final index = _recentConversations.indexWhere((c) => c.partner.id == partnerId);
    if (index != -1) {
      _recentConversations[index] = _recentConversations[index].copyWith(unreadCount: 0);
    }

    _isLoadingMessages = false;
    notifyListeners();

    // 3. 启动会话内的增量实时轮询，保证无需退出页面即可秒级同步收到对方新消息
    _startActiveChatPolling(currentUserId, partnerId);
  }

  void _startActiveChatPolling(String currentUserId, String partnerId) {
    _activeChatTimer?.cancel();
    _activeChatTimer = Timer.periodic(const Duration(seconds: 2), (_) async {
      if (_activePartnerId != partnerId) return;
      try {
        final latest = await _chatRepo.getMessages(currentUserId, partnerId);
        if (_activePartnerId == partnerId) {
          bool hasChanges = false;
          if (latest.length != _messages.length) {
            hasChanges = true;
          } else {
            for (int i = 0; i < latest.length; i++) {
              if (latest[i].id != _messages[i].id || latest[i].status != _messages[i].status) {
                hasChanges = true;
                break;
              }
            }
          }
          if (hasChanges) {
            _messages = latest;
            // 正在单聊中收到新消息，此消息即刻已读，立即向服务端提交已读并清零本地未读
            _chatRepo.markAsRead(currentUserId, partnerId);
            final idx = _recentConversations.indexWhere((c) => c.partner.id == partnerId);
            if (idx != -1) {
              _recentConversations[idx] = _recentConversations[idx].copyWith(unreadCount: 0);
            }
            notifyListeners();
          }
        }
      } catch (_) {}
    });
  }

  void leaveChat([String? currentUserId]) {
    final partnerId = _activePartnerId;
    _activeChatTimer?.cancel();
    _activeChatTimer = null;
    _activePartnerId = null;
    _messages = [];

    if (partnerId != null) {
      final index = _recentConversations.indexWhere((c) => c.partner.id == partnerId);
      if (index != -1) {
        _recentConversations[index] = _recentConversations[index].copyWith(unreadCount: 0);
      }
      if (currentUserId != null) {
        _chatRepo.markAsRead(currentUserId, partnerId);
      }
    }
  }

  /// 统一调度发送消息（带状态机：发送中 -> 成功 / 失败）
  Future<bool> _dispatchSendMessage(MessageModel msg, String currentUserId) async {
    final clientMsgId = msg.clientMsgId;
    final index = _messages.indexWhere((m) => m.clientMsgId == clientMsgId);
    if (index != -1) {
      _messages[index] = msg.copyWith(status: MessageStatus.sending);
    } else {
      _messages.add(msg.copyWith(status: MessageStatus.sending));
    }
    notifyListeners();

    try {
      final savedMsg = await _chatRepo.sendMessage(msg);
      final idx = _messages.indexWhere((m) => m.clientMsgId == clientMsgId);
      if (idx != -1) {
        _messages[idx] = savedMsg.copyWith(status: MessageStatus.success);
      }
      notifyListeners();
      await loadConversations(currentUserId, silent: true);
      return true;
    } catch (_) {
      final idx = _messages.indexWhere((m) => m.clientMsgId == clientMsgId);
      if (idx != -1) {
        _messages[idx] = _messages[idx].copyWith(status: MessageStatus.failed);
      }
      notifyListeners();
      return false;
    }
  }

  /// 重新发送失败的消息
  Future<bool> resendMessage(String clientMsgId) async {
    final idx = _messages.indexWhere((m) => m.clientMsgId == clientMsgId);
    if (idx == -1) return false;
    final msg = _messages[idx];
    return await _dispatchSendMessage(msg.copyWith(status: MessageStatus.sending), msg.senderId);
  }

  /// 发送文本消息 (即时更新本端会话与消息列表)
  Future<void> sendTextMessage({
    required String currentUserId,
    required String partnerId,
    required String text,
  }) async {
    if (text.trim().isEmpty) return;

    final newMsg = MessageModel(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      clientMsgId: 'c_${DateTime.now().millisecondsSinceEpoch}',
      senderId: currentUserId,
      receiverId: partnerId,
      content: text.trim(),
      msgType: MessageType.text,
      status: MessageStatus.sending,
      isRead: false,
      timestamp: DateTime.now(),
    );

    await _dispatchSendMessage(newMsg, currentUserId);
  }

  /// 发送图片消息
  Future<void> sendImageMessage({
    required String currentUserId,
    required String partnerId,
    required String imageUrl,
  }) async {
    final newMsg = MessageModel(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      clientMsgId: 'c_${DateTime.now().millisecondsSinceEpoch}',
      senderId: currentUserId,
      receiverId: partnerId,
      content: imageUrl,
      msgType: MessageType.image,
      status: MessageStatus.sending,
      isRead: false,
      timestamp: DateTime.now(),
    );

    await _dispatchSendMessage(newMsg, currentUserId);
  }

  /// 上传聊天多媒体文件
  Future<Map<String, dynamic>> uploadFile(String filePath, {String? customFileName}) {
    return _chatRepo.uploadFile(filePath, customFileName: customFileName);
  }

  /// 发送文件消息
  Future<void> sendFileMessage({
    required String currentUserId,
    required String partnerId,
    required String fileUrl,
    required String fileName,
    required int fileSize,
  }) async {
    final newMsg = MessageModel(
      id: 'msg_${DateTime.now().millisecondsSinceEpoch}',
      clientMsgId: 'c_${DateTime.now().millisecondsSinceEpoch}',
      senderId: currentUserId,
      receiverId: partnerId,
      content: fileUrl,
      msgType: MessageType.file,
      fileName: fileName,
      fileSize: fileSize,
      status: MessageStatus.sending,
      isRead: false,
      timestamp: DateTime.now(),
    );

    await _dispatchSendMessage(newMsg, currentUserId);
  }
}
