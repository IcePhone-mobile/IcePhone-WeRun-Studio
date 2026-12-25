import 'dart:async';

import 'package:icephone_mobile/core/network/api_exception.dart';
import 'package:icephone_mobile/core/storage/local_chat_db.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/repositories/chat_repository.dart';

typedef SyncConversationsCallback = void Function(
  List<ConversationModel> conversations, {
  required bool incremental,
});
typedef SyncMessagesCallback = void Function(
  String partnerId,
  List<MessageModel> messages,
);
typedef ReadReceiptCallback = void Function(String partnerId, int upToSeq);
typedef ConnectionStateCallback = void Function(WsConnectionState state);

/// 单聊同步引擎：负责 WS 优先发送（ACK 超时回退 HTTP）、序列号空洞补偿、
/// 重连/回前台工作区增量同步以及已读水位节流上报。
class ChatSyncEngine {
  ChatSyncEngine({
    required IChatRepository chatRepository,
    IRealtimeChatRepository? realtimeRepository,
    LocalChatDb? localDb,
    this.ackTimeout = const Duration(seconds: 6),
    this.readThrottleDuration = const Duration(milliseconds: 500),
    this.syncPageLimit = 100,
    this.onConversationsSynced,
    this.onMessagesSynced,
    this.onReadReceipt,
    this.onConnectionStateChanged,
  }) : _chatRepo = chatRepository,
       _realtime =
           realtimeRepository ??
           (chatRepository is IRealtimeChatRepository
               ? chatRepository as IRealtimeChatRepository
               : null),
       _localDb = localDb ?? LocalChatDb.instance {
    _bindRealtimeStreams();
  }

  final IChatRepository _chatRepo;
  final IRealtimeChatRepository? _realtime;
  final LocalChatDb _localDb;

  final Duration ackTimeout;
  final Duration readThrottleDuration;
  final int syncPageLimit;

  SyncConversationsCallback? onConversationsSynced;
  SyncMessagesCallback? onMessagesSynced;
  ReadReceiptCallback? onReadReceipt;
  ConnectionStateCallback? onConnectionStateChanged;

  String? _userId;
  String? _activePartnerId;
  bool _hasConnectedBefore = false;
  bool _disposed = false;

  StreamSubscription<WsConnectionState>? _stateSub;
  StreamSubscription<ChatAckEvent>? _ackSub;
  StreamSubscription<ChatReadReceiptEvent>? _receiptSub;
  StreamSubscription<WsErrorEvent>? _errorSub;

  final Map<String, _PendingAck> _pendingAcks = {};
  final Map<String, int> _localMaxSeqByPartner = {};
  final Map<String, int> _pendingReadWatermark = {};
  final Map<String, int> _reportedReadWatermark = {};
  final Map<String, Timer> _readThrottleTimers = {};
  final Set<String> _syncingPartners = {};
  Future<void>? _workspaceSyncInFlight;

  bool get isRealtimeSupported => _realtime != null;
  bool get hasConnectedBefore => _hasConnectedBefore;
  WsConnectionState get connectionState =>
      _realtime?.connectionState ?? WsConnectionState.connected;

  void _bindRealtimeStreams() {
    final realtime = _realtime;
    if (realtime == null) return;

    _stateSub = realtime.connectionStateStream.listen((state) {
      if (_disposed) return;
      if (state == WsConnectionState.connected) {
        _hasConnectedBefore = true;
      }
      onConnectionStateChanged?.call(state);
      if (state == WsConnectionState.connected && _userId != null) {
        unawaited(syncWorkspace(_userId!));
        final active = _activePartnerId;
        if (active != null && active.isNotEmpty) {
          unawaited(syncConversation(_userId!, active));
        }
      }
    });

    _ackSub = realtime.ackStream.listen((ack) {
      if (_disposed || ack.clientMsgId.isEmpty) return;
      final pending = _pendingAcks.remove(ack.clientMsgId);
      if (pending == null) return;
      pending.timer.cancel();
      if (ack.isSuccess && ack.id.isNotEmpty) {
        if (ack.seq != null && ack.seq! > 0) {
          recordKnownSeq(pending.message.receiverId, ack.seq!);
        }
        if (!pending.completer.isCompleted) {
          pending.completer.complete(
            pending.message.copyWith(
              id: ack.id,
              pairKey: ack.pairKey ?? pending.message.pairKey,
              seq: ack.seq ?? pending.message.seq,
              timestamp: ack.timestamp,
              status: MessageStatus.success,
            ),
          );
        }
      } else if (!pending.completer.isCompleted) {
        pending.completer.completeError(
          const ApiException(500, '服务端未确认该消息'),
        );
      }
    });

    _errorSub = realtime.errorStream.listen((err) {
      if (_disposed) return;
      final clientMsgId = err.clientMsgId;
      if (clientMsgId == null || clientMsgId.isEmpty) return;
      final pending = _pendingAcks.remove(clientMsgId);
      if (pending == null) return;
      pending.timer.cancel();
      if (!pending.completer.isCompleted) {
        pending.completer.completeError(ApiException(err.code, err.message));
      }
    });

    _receiptSub = realtime.readReceiptStream.listen((receipt) {
      if (_disposed || receipt.peerId.isEmpty || receipt.upToSeq <= 0) return;
      onReadReceipt?.call(receipt.peerId, receipt.upToSeq);
    });
  }

  /// 绑定当前登录用户并启动实时连接（切换用户时自动清理旧状态）。
  void start(String userId) {
    if (_disposed || userId.isEmpty) return;
    if (_userId != null && _userId != userId) {
      reset();
    }
    _userId = userId;
    _realtime?.bindUser(userId);
    _realtime?.connectWebSocketIfNeeded();
  }

  void setActivePartner(String? partnerId) {
    _activePartnerId = partnerId;
  }

  void recordKnownSeq(String partnerId, int seq) {
    if (partnerId.isEmpty || seq <= 0) return;
    final current = _localMaxSeqByPartner[partnerId] ?? 0;
    if (seq > current) {
      _localMaxSeqByPartner[partnerId] = seq;
    }
  }

  int knownMaxSeq(String partnerId) => _localMaxSeqByPartner[partnerId] ?? 0;

  /// 处理实时收到的消息；若检测到 seq 空洞，自动触发单会话增量补齐。
  Future<void> handleIncomingMessage(
    String userId,
    MessageModel message,
  ) async {
    if (_disposed || userId.isEmpty) return;
    final partnerId = message.senderId == userId
        ? message.receiverId
        : message.senderId;
    if (partnerId.isEmpty) return;

    final seq = message.seq;
    if (seq == null || seq <= 0) return;

    var localMax = _localMaxSeqByPartner[partnerId] ?? 0;
    if (localMax == 0 && _localDb.isInitialized) {
      localMax = await _localDb.getMaxSeq(userId, partnerId);
      if (localMax > 0) {
        _localMaxSeqByPartner[partnerId] = localMax;
      }
    }

    final hasGap = localMax > 0 && seq > localMax + 1;
    recordKnownSeq(partnerId, seq);

    if (hasGap) {
      await syncConversation(userId, partnerId, afterSeq: localMax);
    }
  }

  /// 发送消息：WS 已连接时优先走 WS + ACK 等待；超时或断开自动回退幂等 HTTP 发送。
  Future<MessageModel> sendMessage(MessageModel message) async {
    final realtime = _realtime;
    final userId = _userId ?? message.senderId;
    if (realtime == null) {
      final saved = await _chatRepo.sendMessage(message);
      if (saved.seq != null && saved.seq! > 0) {
        recordKnownSeq(saved.receiverId, saved.seq!);
      }
      return saved;
    }

    if (_localDb.isInitialized) {
      await _localDb.saveMessage(userId, message);
    }

    if (realtime.connectionState != WsConnectionState.connected) {
      return _sendViaHttpFallback(message);
    }

    final completer = Completer<MessageModel>();
    final timer = Timer(ackTimeout, () {
      final pending = _pendingAcks.remove(message.clientMsgId);
      if (pending == null || pending.completer.isCompleted) return;
      _sendViaHttpFallback(message).then(
        (saved) {
          if (!pending.completer.isCompleted) {
            pending.completer.complete(saved);
          }
        },
        onError: (Object error, StackTrace stackTrace) {
          if (!pending.completer.isCompleted) {
            pending.completer.completeError(error, stackTrace);
          }
        },
      );
    });

    _pendingAcks[message.clientMsgId] = _PendingAck(
      message: message,
      completer: completer,
      timer: timer,
    );

    final dispatched = realtime.sendMessageViaRealtime(message);
    if (!dispatched) {
      _pendingAcks.remove(message.clientMsgId);
      timer.cancel();
      return _sendViaHttpFallback(message);
    }

    try {
      return await completer.future;
    } on ApiException {
      if (_localDb.isInitialized) {
        await _localDb.updateMessageStatus(
          userId,
          message.clientMsgId,
          MessageStatus.failed,
        );
      }
      rethrow;
    }
  }

  Future<MessageModel> _sendViaHttpFallback(MessageModel message) async {
    final saved = await _chatRepo.sendMessage(message);
    if (saved.seq != null && saved.seq! > 0) {
      recordKnownSeq(saved.receiverId, saved.seq!);
    }
    return saved;
  }

  /// 分页增量同步某个单聊会话（从本地最大 seq 或指定 [afterSeq] 开始补齐）。
  Future<List<MessageModel>> syncConversation(
    String userId,
    String partnerId, {
    int? afterSeq,
  }) async {
    if (_disposed || userId.isEmpty || partnerId.isEmpty) return const [];
    final key = '$userId:$partnerId';
    if (!_syncingPartners.add(key)) return const [];

    try {
      var cursor = afterSeq ?? _localMaxSeqByPartner[partnerId] ?? 0;
      if (afterSeq == null && cursor == 0 && _localDb.isInitialized) {
        cursor = await _localDb.getMaxSeq(userId, partnerId);
      }

      final collected = <MessageModel>[];
      var guard = 0;
      while (!_disposed && guard < 20) {
        guard += 1;
        final page = await _chatRepo.syncMessages(
          userId,
          partnerId,
          afterSeq: cursor,
          limit: syncPageLimit,
        );
        if (page.messages.isNotEmpty) {
          collected.addAll(page.messages);
          for (final msg in page.messages) {
            if (msg.seq != null && msg.seq! > 0) {
              recordKnownSeq(partnerId, msg.seq!);
            }
          }
        }
        if (page.nextAfterSeq <= cursor || !page.hasMore) {
          break;
        }
        cursor = page.nextAfterSeq;
      }

      if (collected.isNotEmpty && _userId == userId) {
        onMessagesSynced?.call(partnerId, collected);
      }
      return collected;
    } catch (_) {
      return const [];
    } finally {
      _syncingPartners.remove(key);
    }
  }

  /// 增量补偿最近会话摘要（重连或回到前台时调用，合并防并发）。
  Future<void> syncWorkspace(String userId) {
    if (_disposed || userId.isEmpty) return Future.value();
    final existing = _workspaceSyncInFlight;
    if (existing != null) return existing;

    final future = () async {
      try {
        DateTime? updatedAfter;
        if (_localDb.isInitialized) {
          updatedAfter = await _localDb.getLatestConversationUpdatedAt(userId);
        }
        final sync = await _chatRepo.syncWorkspace(
          userId,
          updatedAfter: updatedAfter,
        );
        if (_disposed || _userId != userId) return;
        onConversationsSynced?.call(
          sync.conversations,
          incremental: updatedAfter != null,
        );
      } catch (_) {
        // 弱网或离线时保留本地缓存，待下次连接恢复再补偿。
      } finally {
        _workspaceSyncInFlight = null;
      }
    }();
    _workspaceSyncInFlight = future;
    return future;
  }

  /// 节流上报已读水位，避免连发多条消息时频繁发请求。
  void scheduleMarkRead(String userId, String partnerId, {int? upToSeq}) {
    if (_disposed || userId.isEmpty || partnerId.isEmpty) return;

    if (upToSeq != null && upToSeq > 0) {
      final reported = _reportedReadWatermark[partnerId] ?? 0;
      if (upToSeq <= reported) return;
      final pending = _pendingReadWatermark[partnerId] ?? 0;
      if (upToSeq > pending) {
        _pendingReadWatermark[partnerId] = upToSeq;
      }
    }

    if (_readThrottleTimers.containsKey(partnerId)) return;
    _readThrottleTimers[partnerId] = Timer(readThrottleDuration, () {
      _readThrottleTimers.remove(partnerId);
      unawaited(_sendMarkReadNow(userId, partnerId));
    });
  }

  /// 立即刷出待上报的已读水位（离开会话或进入会话完成首屏加载时调用）。
  Future<void> flushMarkRead(
    String userId,
    String partnerId, {
    int? upToSeq,
  }) async {
    if (_disposed || userId.isEmpty || partnerId.isEmpty) return;
    _readThrottleTimers.remove(partnerId)?.cancel();
    if (upToSeq != null && upToSeq > 0) {
      final pending = _pendingReadWatermark[partnerId] ?? 0;
      if (upToSeq > pending) {
        _pendingReadWatermark[partnerId] = upToSeq;
      }
    }
    await _sendMarkReadNow(userId, partnerId);
  }

  Future<void> _sendMarkReadNow(String userId, String partnerId) async {
    final targetSeq = _pendingReadWatermark.remove(partnerId);
    final reported = _reportedReadWatermark[partnerId] ?? 0;
    if (targetSeq != null && targetSeq > 0 && targetSeq <= reported) {
      return;
    }

    if (targetSeq != null && targetSeq > 0) {
      _reportedReadWatermark[partnerId] = targetSeq;
    }

    final realtime = _realtime;
    if (realtime != null &&
        realtime.connectionState == WsConnectionState.connected &&
        realtime.sendReadPacketSafe(partnerId, upToSeq: targetSeq)) {
      if (_localDb.isInitialized && targetSeq != null && targetSeq > 0) {
        await _localDb.markMessagesReadUpTo(
          userId,
          partnerId,
          targetSeq,
          outgoing: false,
        );
      }
      return;
    }

    await _chatRepo.markAsReadUpTo(userId, partnerId, upToSeq: targetSeq);
  }

  /// 应用从后台回到前台时触发一次轻量同步补偿。
  Future<void> onAppResumed() async {
    final userId = _userId;
    if (_disposed || userId == null || userId.isEmpty) return;
    _realtime?.connectWebSocketIfNeeded();
    await syncWorkspace(userId);
    final active = _activePartnerId;
    if (active != null && active.isNotEmpty) {
      await syncConversation(userId, active);
    }
  }

  void clearPartnerState(String partnerId) {
    _localMaxSeqByPartner.remove(partnerId);
    _pendingReadWatermark.remove(partnerId);
    _reportedReadWatermark.remove(partnerId);
    _readThrottleTimers.remove(partnerId)?.cancel();
  }

  void reset() {
    for (final pending in _pendingAcks.values) {
      pending.timer.cancel();
      if (!pending.completer.isCompleted) {
        pending.completer.completeError(
          const ApiException(409, '登录会话已切换'),
        );
      }
    }
    _pendingAcks.clear();

    for (final timer in _readThrottleTimers.values) {
      timer.cancel();
    }
    _readThrottleTimers.clear();
    _pendingReadWatermark.clear();
    _reportedReadWatermark.clear();
    _localMaxSeqByPartner.clear();
    _syncingPartners.clear();
    _workspaceSyncInFlight = null;
    _activePartnerId = null;
    _userId = null;
    _hasConnectedBefore = false;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _stateSub?.cancel();
    _ackSub?.cancel();
    _receiptSub?.cancel();
    _errorSub?.cancel();
    reset();
  }
}

class _PendingAck {
  _PendingAck({
    required this.message,
    required this.completer,
    required this.timer,
  });

  final MessageModel message;
  final Completer<MessageModel> completer;
  final Timer timer;
}

extension on IRealtimeChatRepository {
  bool sendReadPacketSafe(String peerId, {int? upToSeq}) {
    try {
      return sendReadViaRealtime(peerId, upToSeq: upToSeq);
    } catch (_) {
      return false;
    }
  }
}
