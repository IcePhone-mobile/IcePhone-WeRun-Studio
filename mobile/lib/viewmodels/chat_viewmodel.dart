import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/core/notifications/chat_notification_service.dart';
import 'package:icephone_mobile/core/storage/local_chat_db.dart';
import 'package:icephone_mobile/core/sync/chat_sync_engine.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/chat_repository.dart';

class ChatViewModel extends ChangeNotifier {
  static const int _historyPageSize = 30;

  final IChatRepository _chatRepo;
  final IChatNotificationService _notificationService;
  late final ChatSyncEngine _syncEngine;

  List<ConversationModel> _recentConversations = [];
  List<UserModel> _contacts = [];
  List<MessageModel> _messages = [];

  bool _isLoadingRecent = false;
  bool _isLoadingContacts = false;
  bool _isRefreshingContacts = false;
  bool _isLoadingMessages = false;
  bool _isLoadingMoreHistory = false;
  bool _hasMoreHistory = false;
  String? _activePartnerId;

  String? _syncedUserId;
  StreamSubscription<MessageModel>? _messageSubscription;
  StreamSubscription<String>? _openConversationSubscription;
  final Map<String, ConversationFlags> _conversationFlags = {};

  /// 由系统通知点击带过来的待打开会话（消费一次即清空）
  String? _pendingOpenPartnerId;

  ChatViewModel({
    required IChatRepository chatRepository,
    IChatNotificationService? notificationService,
    ChatSyncEngine? syncEngine,
  }) : _chatRepo = chatRepository,
       _notificationService =
           notificationService ?? LocalChatNotificationService.instance {
    _syncEngine = syncEngine ?? ChatSyncEngine(chatRepository: _chatRepo);
    _syncEngine.onConversationsSynced = _applySyncedConversations;
    _syncEngine.onMessagesSynced = _applySyncedMessages;
    _syncEngine.onReadReceipt = _applyReadReceipt;
    _syncEngine.onConnectionStateChanged = (_) => notifyListeners();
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

      if (msg.senderId == currentUserId || msg.receiverId == currentUserId) {
        final partnerId = msg.senderId == currentUserId
            ? msg.receiverId
            : msg.senderId;

        if (_activePartnerId != null && partnerId == _activePartnerId) {
          _upsertMessage(msg.copyWith(status: MessageStatus.success));
          _zeroConversationUnread(_activePartnerId!);
          if (msg.receiverId == currentUserId && msg.senderId != currentUserId) {
            _syncEngine.scheduleMarkRead(
              currentUserId,
              _activePartnerId!,
              upToSeq: msg.seq,
            );
          }
          notifyListeners();
        }

        // 若实时消息带 seq 且发生空洞，自动增量补齐缺失消息
        unawaited(_syncEngine.handleIncomingMessage(currentUserId, msg));

        // 实时静默刷新会话列表摘要与未读数
        unawaited(loadConversations(currentUserId, silent: true));
      }
    });
  }

  void _applySyncedConversations(
    List<ConversationModel> synced, {
    required bool incremental,
  }) {
    if (_syncedUserId == null) return;
    if (!incremental) {
      _recentConversations = List<ConversationModel>.from(synced);
    } else if (synced.isNotEmpty) {
      final byPartner = <String, ConversationModel>{
        for (final conv in _recentConversations) conv.partner.id: conv,
      };
      for (final conv in synced) {
        byPartner[conv.partner.id] = conv;
      }
      _recentConversations = byPartner.values.toList();
    }

    if (_activePartnerId != null) {
      _zeroConversationUnread(_activePartnerId!);
    }
    _sortConversations();
    notifyListeners();
  }

  void _applySyncedMessages(String partnerId, List<MessageModel> synced) {
    if (_activePartnerId != partnerId || synced.isEmpty) return;
    for (final msg in synced) {
      _upsertMessage(msg.copyWith(status: MessageStatus.success));
    }
    final userId = _syncedUserId;
    if (userId != null) {
      final incomingSeq = _maxIncomingSeq(_messages, userId);
      if (incomingSeq != null) {
        _syncEngine.scheduleMarkRead(userId, partnerId, upToSeq: incomingSeq);
      }
    }
    notifyListeners();
  }

  void _applyReadReceipt(String partnerId, int upToSeq) {
    if (_syncedUserId == null || upToSeq <= 0) return;
    final currentUserId = _syncedUserId!;
    bool changed = false;

    if (_activePartnerId == partnerId) {
      for (int i = 0; i < _messages.length; i++) {
        final msg = _messages[i];
        final seq = msg.seq;
        if (msg.senderId == currentUserId &&
            !msg.isRead &&
            seq != null &&
            seq > 0 &&
            seq <= upToSeq) {
          _messages[i] = msg.copyWith(isRead: true);
          changed = true;
        }
      }
    }

    final convIdx = _recentConversations.indexWhere(
      (c) => c.partner.id == partnerId,
    );
    if (convIdx != -1 && _recentConversations[convIdx].peerReadSeq < upToSeq) {
      _recentConversations[convIdx] = _recentConversations[convIdx].copyWith(
        peerReadSeq: upToSeq,
      );
      changed = true;
    }

    if (changed) {
      notifyListeners();
    }
  }

  void _upsertMessage(MessageModel msg) {
    final existingIdx = _messages.indexWhere(
      (m) =>
          (m.clientMsgId.isNotEmpty && m.clientMsgId == msg.clientMsgId) ||
          (m.id.isNotEmpty && m.id == msg.id),
    );
    if (existingIdx != -1) {
      _messages[existingIdx] = msg;
    } else {
      _messages.add(msg);
    }
    _sortMessages(_messages);
  }

  void _sortMessages(List<MessageModel> list) {
    list.sort((a, b) {
      final aSeq = a.seq ?? 0;
      final bSeq = b.seq ?? 0;
      if (aSeq > 0 && bSeq > 0) return aSeq.compareTo(bSeq);
      if (aSeq > 0) return -1;
      if (bSeq > 0) return 1;
      return a.timestamp.compareTo(b.timestamp);
    });
  }

  int? _maxIncomingSeq(List<MessageModel> list, String currentUserId) {
    int? maxSeq;
    for (final msg in list) {
      final seq = msg.seq;
      if (msg.receiverId == currentUserId && seq != null && seq > 0) {
        if (maxSeq == null || seq > maxSeq) {
          maxSeq = seq;
        }
      }
    }
    return maxSeq;
  }

  int? _minSeq(List<MessageModel> list) {
    int? minSeq;
    for (final msg in list) {
      final seq = msg.seq;
      if (seq != null && seq > 0) {
        if (minSeq == null || seq < minSeq) {
          minSeq = seq;
        }
      }
    }
    return minSeq;
  }

  void _zeroConversationUnread(String partnerId) {
    final idx = _recentConversations.indexWhere(
      (c) => c.partner.id == partnerId,
    );
    if (idx != -1 && _recentConversations[idx].unreadCount != 0) {
      _recentConversations[idx] = _recentConversations[idx].copyWith(
        unreadCount: 0,
      );
    }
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
    if (_activePartnerId == partnerId) return;
    if (isMuted(partnerId)) return;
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

  bool get isRealtimeSupported => _syncEngine.isRealtimeSupported;
  WsConnectionState get connectionState => _syncEngine.connectionState;
  bool get hasConnectedBefore => _syncEngine.hasConnectedBefore;
  bool get showConnectionBanner =>
      _syncEngine.isRealtimeSupported &&
      _syncEngine.connectionState != WsConnectionState.connected;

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
  bool get isLoadingMoreHistory => _isLoadingMoreHistory;
  bool get hasMoreHistory => _hasMoreHistory;

  /// 该会话是否被置顶
  bool isPinned(String partnerId) =>
      _conversationFlags[partnerId]?.isPinned ?? false;

  /// 该会话是否开启消息免打扰
  bool isMuted(String partnerId) =>
      _conversationFlags[partnerId]?.isMuted ?? false;

  int get totalUnreadCount => _recentConversations
      .where((c) => !isMuted(c.partner.id))
      .fold(0, (sum, c) => sum + c.unreadCount);

  @override
  void dispose() {
    _messageSubscription?.cancel();
    _openConversationSubscription?.cancel();
    _syncEngine.dispose();
    super.dispose();
  }

  /// 彻底清空所有用户私有缓存（退出登录、会话过期、或切换账号时调用）
  void clearSession({bool notify = true, bool? clearPendingOpen}) {
    final shouldClearPending = clearPendingOpen ?? (_syncedUserId != null);
    stopRealtimeSync();
    _syncEngine.reset();
    _recentConversations = [];
    _contacts = [];
    _messages = [];
    _conversationFlags.clear();
    _activePartnerId = null;
    _hasMoreHistory = false;
    _isLoadingMoreHistory = false;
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
    unawaited(_notificationService.cancelAll());
    if (notify) {
      notifyListeners();
    }
  }

  /// 绑定当前用户并启动事件驱动的实时同步（无周期全量轮询）。
  void startRealtimeSync(String currentUserId, {bool periodic = true}) {
    if (_syncedUserId == currentUserId) {
      _syncEngine.start(currentUserId);
      return;
    }

    if (_syncedUserId != null && _syncedUserId != currentUserId) {
      _syncEngine.reset();
      _recentConversations = [];
      _contacts = [];
      _messages = [];
      _activePartnerId = null;
      _hasMoreHistory = false;
    }

    _syncedUserId = currentUserId;
    _syncEngine.start(currentUserId);
    _loadConversationFlags(currentUserId);

    loadConversations(currentUserId, silent: false);
    loadContacts(currentUserId);
  }

  /// 应用从后台回到前台时执行一次增量补偿同步。
  Future<void> onAppResumed() => _syncEngine.onAppResumed();

  /// 注销实时同步绑定（保留方法名兼容现有生命周期调用）。
  void stopRealtimeSync() {
    _syncedUserId = null;
    _syncEngine.setActivePartner(null);
  }

  /// 加载“最近”会话列表 (仅发过消息的联系人)
  Future<void> loadConversations(
    String currentUserId, {
    bool silent = false,
  }) async {
    if (!silent &&
        _recentConversations.isEmpty &&
        LocalChatDb.instance.isInitialized) {
      final cached = await LocalChatDb.instance.getRecentConversations(
        currentUserId,
      );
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
      if (_activePartnerId != null) {
        final activeIdx = list.indexWhere(
          (c) => c.partner.id == _activePartnerId,
        );
        if (activeIdx != -1) {
          list[activeIdx] = list[activeIdx].copyWith(unreadCount: 0);
        }
      }
      _recentConversations = list;
    } catch (_) {
      if (LocalChatDb.instance.isInitialized) {
        final cached = await LocalChatDb.instance.getRecentConversations(
          currentUserId,
        );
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
      final flags = await LocalChatDb.instance.getConversationFlags(
        currentUserId,
      );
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
      await LocalChatDb.instance.setConversationFlag(
        currentUserId,
        partnerId,
        isPinned: pinned,
      );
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
      await LocalChatDb.instance.setConversationFlag(
        currentUserId,
        partnerId,
        isMuted: muted,
      );
    }
    notifyListeners();
  }

  /// 清空与指定联系人的聊天记录（服务端单向水位清空 + 本地缓存清理）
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

    _syncEngine.clearPartnerState(partnerId);
    _conversationFlags.remove(partnerId);
    if (_activePartnerId == partnerId) {
      _messages = [];
      _hasMoreHistory = false;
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

  /// 进入单聊会话：SQLite 游标秒开 + 增量补齐（或首屏游标拉取）+ 水位已读上报。
  Future<void> enterChat(String currentUserId, String partnerId) async {
    _activePartnerId = partnerId;
    _syncedUserId ??= currentUserId;
    _hasMoreHistory = false;
    _isLoadingMoreHistory = false;
    _syncEngine.start(currentUserId);
    _syncEngine.setActivePartner(partnerId);
    unawaited(_notificationService.cancelForConversation(partnerId));

    List<MessageModel> cached = const [];
    if (LocalChatDb.instance.isInitialized) {
      cached = await LocalChatDb.instance.getMessagesByCursor(
        currentUserId,
        partnerId,
        limit: _historyPageSize,
      );
      if (cached.isNotEmpty) {
        _messages = List<MessageModel>.from(cached);
        _hasMoreHistory = cached.length >= _historyPageSize;
        for (final m in cached) {
          if (m.seq != null && m.seq! > 0) {
            _syncEngine.recordKnownSeq(partnerId, m.seq!);
          }
        }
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

    try {
      if (cached.isNotEmpty && _syncEngine.isRealtimeSupported) {
        // 已有本地缓存时仅增量补齐缺口，避免全量覆盖造成抖动
        final synced = await _syncEngine.syncConversation(
          currentUserId,
          partnerId,
        );
        if (_activePartnerId == partnerId) {
          for (final msg in synced) {
            _upsertMessage(msg.copyWith(status: MessageStatus.success));
          }
        }
      } else {
        final latest = await _chatRepo.getMessagesByCursor(
          currentUserId,
          partnerId,
          limit: _historyPageSize,
        );
        if (_activePartnerId == partnerId) {
          _messages = List<MessageModel>.from(latest);
          _sortMessages(_messages);
          _hasMoreHistory = latest.length >= _historyPageSize;
          for (final m in latest) {
            if (m.seq != null && m.seq! > 0) {
              _syncEngine.recordKnownSeq(partnerId, m.seq!);
            }
          }
        }
      }
    } catch (_) {
      // 弱网或断网时保持本地离线缓存不变
    }

    if (_activePartnerId != partnerId) return;

    final maxIncomingSeq = _maxIncomingSeq(_messages, currentUserId);
    await _syncEngine.flushMarkRead(
      currentUserId,
      partnerId,
      upToSeq: maxIncomingSeq,
    );
    _zeroConversationUnread(partnerId);
    _isLoadingMessages = false;
    notifyListeners();
  }

  /// 基于 `beforeSeq` 游标加载更早的一页历史消息，返回实际前置插入的条数。
  Future<int> loadMoreHistory(String currentUserId, String partnerId) async {
    if (_activePartnerId != partnerId ||
        _isLoadingMoreHistory ||
        !_hasMoreHistory) {
      return 0;
    }

    final earliestSeq = _minSeq(_messages);
    if (earliestSeq == null || earliestSeq <= 1) {
      _hasMoreHistory = false;
      notifyListeners();
      return 0;
    }

    _isLoadingMoreHistory = true;
    notifyListeners();

    int addedCount = 0;
    try {
      final page = await _chatRepo.getMessagesByCursor(
        currentUserId,
        partnerId,
        beforeSeq: earliestSeq,
        limit: _historyPageSize,
      );
      if (_activePartnerId != partnerId) return 0;

      final existingKeys = <String>{
        for (final m in _messages)
          if (m.id.isNotEmpty) 'id:${m.id}',
        for (final m in _messages)
          if (m.clientMsgId.isNotEmpty) 'c:${m.clientMsgId}',
      };
      final uniqueOlder = <MessageModel>[];
      for (final msg in page) {
        final byId = msg.id.isNotEmpty && existingKeys.contains('id:${msg.id}');
        final byClient =
            msg.clientMsgId.isNotEmpty &&
            existingKeys.contains('c:${msg.clientMsgId}');
        if (!byId && !byClient) {
          uniqueOlder.add(msg);
          if (msg.id.isNotEmpty) existingKeys.add('id:${msg.id}');
          if (msg.clientMsgId.isNotEmpty) {
            existingKeys.add('c:${msg.clientMsgId}');
          }
        }
      }

      if (uniqueOlder.isNotEmpty) {
        _messages = [...uniqueOlder, ..._messages];
        _sortMessages(_messages);
        addedCount = uniqueOlder.length;
      }
      _hasMoreHistory = page.length >= _historyPageSize && uniqueOlder.isNotEmpty;
    } catch (_) {
      // 网络失败保持现有状态，允许用户再次上滑重试
    } finally {
      _isLoadingMoreHistory = false;
      notifyListeners();
    }
    return addedCount;
  }

  void leaveChat([String? currentUserId]) {
    final partnerId = _activePartnerId;
    final maxIncoming = currentUserId != null
        ? _maxIncomingSeq(_messages, currentUserId)
        : null;
    _activePartnerId = null;
    _messages = [];
    _hasMoreHistory = false;
    _isLoadingMoreHistory = false;
    _syncEngine.setActivePartner(null);

    if (partnerId != null) {
      _zeroConversationUnread(partnerId);
      if (currentUserId != null) {
        unawaited(
          _syncEngine.flushMarkRead(
            currentUserId,
            partnerId,
            upToSeq: maxIncoming,
          ),
        );
      }
    }
  }

  /// 统一调度发送消息（乐观上屏 -> WS 优先 / ACK 超时回退 HTTP -> 成功/失败）
  Future<bool> _dispatchSendMessage(
    MessageModel msg,
    String currentUserId,
  ) async {
    final clientMsgId = msg.clientMsgId;
    final index = _messages.indexWhere((m) => m.clientMsgId == clientMsgId);
    if (index != -1) {
      _messages[index] = msg.copyWith(status: MessageStatus.sending);
    } else {
      _messages.add(msg.copyWith(status: MessageStatus.sending));
    }
    notifyListeners();

    try {
      final savedMsg = await _syncEngine.sendMessage(msg);
      final idx = _messages.indexWhere((m) => m.clientMsgId == clientMsgId);
      if (idx != -1) {
        _messages[idx] = savedMsg.copyWith(status: MessageStatus.success);
        _sortMessages(_messages);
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
    return await _dispatchSendMessage(
      msg.copyWith(status: MessageStatus.sending),
      msg.senderId,
    );
  }

  /// 发送文本消息 (即时更新本端会话与消息列表)
  Future<void> sendTextMessage({
    required String currentUserId,
    required String partnerId,
    required String text,
  }) async {
    if (text.trim().isEmpty || currentUserId == partnerId) return;

    final ts = DateTime.now().microsecondsSinceEpoch;
    final newMsg = MessageModel(
      id: 'msg_$ts',
      clientMsgId: 'c_$ts',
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
    if (currentUserId == partnerId) return;
    final ts = DateTime.now().microsecondsSinceEpoch;
    final newMsg = MessageModel(
      id: 'msg_$ts',
      clientMsgId: 'c_$ts',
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
  Future<Map<String, dynamic>> uploadFile(
    String filePath, {
    String? customFileName,
  }) {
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
    if (currentUserId == partnerId) return;
    final ts = DateTime.now().microsecondsSinceEpoch;
    final newMsg = MessageModel(
      id: 'msg_$ts',
      clientMsgId: 'c_$ts',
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
