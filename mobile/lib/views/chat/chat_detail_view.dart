import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';
import 'package:icephone_mobile/views/chat/chat_options_sheet.dart';
import 'package:icephone_mobile/views/chat/widgets/chat_connection_banner.dart';
import 'package:icephone_mobile/views/common/app_background.dart';
import 'package:icephone_mobile/views/common/member_avatar_link.dart';
import 'package:icephone_mobile/views/common/role_badge.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class ChatDetailView extends StatefulWidget {
  final UserModel partner;

  const ChatDetailView({
    super.key,
    required this.partner,
  });

  @override
  State<ChatDetailView> createState() => _ChatDetailViewState();
}

class _ChatDetailViewState extends State<ChatDetailView> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  ChatViewModel? _chatVm;
  String? _currentUserId;
  String? _lastTailKey;
  bool _isRestoringHistoryScroll = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _chatVm = context.read<ChatViewModel>();
    _currentUserId = context.read<AuthViewModel>().currentUser?.id;
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final authVm = context.read<AuthViewModel>();
      if (authVm.currentUser != null) {
        context.read<ChatViewModel>().enterChat(
              authVm.currentUser!.id,
              widget.partner.id,
            );
      }
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _chatVm?.leaveChat(_currentUserId);
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_isRestoringHistoryScroll || !_scrollController.hasClients) return;
    final chatVm = _chatVm;
    final uid = _currentUserId;
    if (chatVm == null ||
        uid == null ||
        !chatVm.hasMoreHistory ||
        chatVm.isLoadingMoreHistory) {
      return;
    }
    if (_scrollController.position.pixels <= 80) {
      _loadOlderMessages(chatVm, uid);
    }
  }

  Future<void> _loadOlderMessages(ChatViewModel chatVm, String uid) async {
    if (_isRestoringHistoryScroll || !_scrollController.hasClients) return;
    _isRestoringHistoryScroll = true;
    final prevMaxExtent = _scrollController.position.maxScrollExtent;
    final prevOffset = _scrollController.position.pixels;

    try {
      final added = await chatVm.loadMoreHistory(uid, widget.partner.id);
      if (!mounted || added <= 0) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_scrollController.hasClients) return;
        final newMaxExtent = _scrollController.position.maxScrollExtent;
        final target = (prevOffset + (newMaxExtent - prevMaxExtent)).clamp(
          0.0,
          newMaxExtent,
        );
        _scrollController.jumpTo(target);
      });
    } finally {
      _isRestoringHistoryScroll = false;
    }
  }

  /// 无动画地定位到最新消息（微信式）：消息未填满屏幕时保持顶部对齐，
  /// 填满后直接跳到底部，全程没有任何滚动过渡特效。
  void _jumpToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      if (position.maxScrollExtent > 0) {
        _scrollController.jumpTo(position.maxScrollExtent);
      }
    });
  }

  /// 打开会话设置面板（用户资料 / 消息免打扰 / 置顶会话 / 清空聊天记录）
  void _showChatOptions(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.colorScheme.surfaceContainer,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => ChatOptionsSheet(
        partner: widget.partner,
        onCleared: () {
          if (mounted) setState(() {});
        },
      ),
    );
  }

  void _sendMessage() {
    final text = _textController.text.trim();
    if (text.isEmpty) return;

    final authVm = context.read<AuthViewModel>();
    final currentUserId = authVm.currentUser?.id;
    if (currentUserId == null || currentUserId == widget.partner.id) return;

    final chatVm = context.read<ChatViewModel>();
    chatVm.sendTextMessage(
      currentUserId: currentUserId,
      partnerId: widget.partner.id,
      text: text,
    );

    _textController.clear();
    _jumpToBottom();
  }

  Future<void> _pickAndSendImage(ImageSource source) async {
    final authVm = context.read<AuthViewModel>();
    final currentUserId = authVm.currentUser?.id;
    if (currentUserId == null || currentUserId == widget.partner.id) return;

    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 1920,
        imageQuality: 80,
      );
      if (picked == null) return;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('正在上传图片并发送...'),
          duration: Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
        ),
      );

      final chatVm = context.read<ChatViewModel>();
      final uploadRes = await chatVm.uploadFile(picked.path);
      final url = uploadRes['url'] as String?;
      if (url != null && url.isNotEmpty) {
        await chatVm.sendImageMessage(
          currentUserId: currentUserId,
          partnerId: widget.partner.id,
          imageUrl: url,
        );
        _jumpToBottom();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('图片上传未返回有效地址'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('发送图片失败: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _pickAndSendFile() async {
    final authVm = context.read<AuthViewModel>();
    final currentUserId = authVm.currentUser?.id;
    if (currentUserId == null || currentUserId == widget.partner.id) return;

    try {
      final result = await FilePicker.platform.pickFiles();
      if (result == null || result.files.isEmpty) return;

      final file = result.files.first;
      final path = file.path;
      if (path == null) return;

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('正在上传文档: ${file.name}...'),
          duration: const Duration(seconds: 1),
          behavior: SnackBarBehavior.floating,
        ),
      );

      final chatVm = context.read<ChatViewModel>();
      final uploadRes = await chatVm.uploadFile(path, customFileName: file.name);
      final url = uploadRes['url'] as String? ?? '';
      final fileName = uploadRes['fileName'] as String? ?? file.name;
      final fileSize = (uploadRes['fileSize'] as num?)?.toInt() ?? file.size;

      await chatVm.sendFileMessage(
        currentUserId: currentUserId,
        partnerId: widget.partner.id,
        fileUrl: url,
        fileName: fileName,
        fileSize: fileSize,
      );
      _jumpToBottom();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('发送文档失败: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authVm = context.watch<AuthViewModel>();
    final chatVm = context.watch<ChatViewModel>();
    final currentUser = authVm.currentUser;

    if (currentUser == null) {
      return const Scaffold(body: SizedBox.shrink());
    }

    final messages = chatVm.messages;
    final tailKey = messages.isEmpty
        ? null
        : '${messages.last.id}|${messages.last.clientMsgId}';
    if (tailKey != _lastTailKey) {
      _lastTailKey = tailKey;
      if (!_isRestoringHistoryScroll) {
        _jumpToBottom();
      }
    }

    return AppBackground(
      opacity: 0.12,
      scaleFactor: 0.50,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          titleSpacing: 0,
          title: Row(
            children: [
              MemberAvatarLink(
                userId: widget.partner.id,
                name: widget.partner.name,
                gender: widget.partner.gender,
                size: 36,
                openedFromOwnChat: true,
              ),
              const SizedBox(width: 10),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        widget.partner.name,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 6),
                      RoleBadge(
                        role: widget.partner.role,
                        departmentLead: widget.partner.isDepartmentLead,
                      ),
                    ],
                  ),
                  Text(
                    widget.partner.department,
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.secondary.withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ],
          ),
          actions: [
            IconButton(
              tooltip: '聊天设置',
              icon: const Icon(Icons.more_horiz_rounded),
              onPressed: () => _showChatOptions(context),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: Column(
          children: [
            if (chatVm.showConnectionBanner)
              ChatConnectionBanner(
                state: chatVm.connectionState,
                reconnecting: chatVm.hasConnectedBefore,
              ),
            // 消息气泡列表
            Expanded(
              child: chatVm.isLoadingMessages
                  ? const Center(child: CircularProgressIndicator())
                  // 微信式布局：消息从顶部开始排列，只有内容撑满窗口时才定位到最底部
                  : ListView.builder(
                      controller: _scrollController,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      itemCount:
                          messages.length + (chatVm.isLoadingMoreHistory ? 1 : 0),
                      itemBuilder: (context, index) {
                        if (chatVm.isLoadingMoreHistory && index == 0) {
                          return const Padding(
                            padding: EdgeInsets.symmetric(vertical: 8),
                            child: Center(
                              child: SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            ),
                          );
                        }
                        final msgIndex =
                            chatVm.isLoadingMoreHistory ? index - 1 : index;
                        final msg = messages[msgIndex];
                        final isMe = msg.senderId == currentUser.id;

                        return _buildMessageItem(
                          context,
                          msg,
                          isMe,
                          currentUser,
                          widget.partner,
                        );
                      },
                    ),
            ),

            // 底部输入栏（若为本人则显示拦截提示）
            if (currentUser.id == widget.partner.id)
              Container(
                width: double.infinity,
                padding: EdgeInsets.only(
                  top: 16,
                  bottom: 16 + MediaQuery.of(context).padding.bottom,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.95),
                  border: Border(
                    top: BorderSide(
                      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
                      width: 0.8,
                    ),
                  ),
                ),
                child: Center(
                  child: Text(
                    '无法向自己发送即时通讯消息',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ),
              )
            else
              // 底部现代单行输入栏与多媒体入口
              Container(
                padding: EdgeInsets.only(
                  left: 6,
                  right: 12,
                  top: 8,
                  bottom: 8 + MediaQuery.of(context).padding.bottom,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.95),
                  border: Border(
                    top: BorderSide(
                      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
                      width: 0.8,
                    ),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    IconButton(
                      icon: Icon(
                        Icons.add_circle_outline_rounded,
                        size: 26,
                        color: theme.colorScheme.primary,
                      ),
                      tooltip: '发送多媒体或文件',
                      onPressed: () => _showMediaSheet(context),
                    ),
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        maxLines: 4,
                        minLines: 1,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendMessage(),
                        decoration: InputDecoration(
                          hintText: '发送即时消息给 ${widget.partner.name}...',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 2),
                      child: IconButton.filled(
                        icon: const Icon(Icons.send_rounded, size: 20),
                        onPressed: _sendMessage,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  void _showMediaSheet(BuildContext context) {
    final theme = Theme.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: theme.colorScheme.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '发送多媒体或文件',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 20),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.of(ctx).pop(),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildMediaOption(
                      icon: Icons.photo_library_rounded,
                      label: '相册选择',
                      color: const Color(0xFF0284C7),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _pickAndSendImage(ImageSource.gallery);
                      },
                    ),
                    _buildMediaOption(
                      icon: Icons.photo_camera_rounded,
                      label: '拍摄照片',
                      color: const Color(0xFF6366F1),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _pickAndSendImage(ImageSource.camera);
                      },
                    ),
                    _buildMediaOption(
                      icon: Icons.insert_drive_file_rounded,
                      label: '文件 / 文档',
                      color: const Color(0xFF0D9488),
                      onTap: () {
                        Navigator.of(ctx).pop();
                        _pickAndSendFile();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildMediaOption({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: color.withValues(alpha: 0.2),
                  width: 1,
                ),
              ),
              child: Icon(icon, color: color, size: 28),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusIndicator(BuildContext context, MessageModel msg) {
    final theme = Theme.of(context);
    if (msg.status == MessageStatus.sending) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 2,
            color: theme.colorScheme.primary.withValues(alpha: 0.6),
          ),
        ),
      );
    }

    if (msg.status == MessageStatus.failed) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => _confirmResend(msg),
          child: Container(
            padding: const EdgeInsets.all(2),
            decoration: BoxDecoration(
              color: theme.colorScheme.error.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.error_outline_rounded,
              color: theme.colorScheme.error,
              size: 20,
            ),
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }

  Future<void> _confirmResend(MessageModel msg) async {
    final chatVm = context.read<ChatViewModel>();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('重新发送'),
        content: const Text('该消息发送失败，是否立即重新发送？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('重发'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await chatVm.resendMessage(msg.clientMsgId);
      _jumpToBottom();
    }
  }

  Widget _buildMessageItem(
    BuildContext context,
    MessageModel msg,
    bool isMe,
    UserModel currentUser,
    UserModel partner,
  ) {
    final theme = Theme.of(context);
    final timeStr = DateFormat('HH:mm').format(msg.timestamp);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6.0),
      child: Row(
        mainAxisAlignment:
            isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isMe) ...[
            MemberAvatarLink(
              userId: partner.id,
              name: partner.name,
              gender: partner.gender,
              size: 36,
              openedFromOwnChat: true,
            ),
            const SizedBox(width: 8),
          ],
          if (isMe && msg.status != MessageStatus.success) ...[
            _buildStatusIndicator(context, msg),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Column(
              crossAxisAlignment:
                  isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: isMe
                        ? theme.colorScheme.primaryContainer
                        : theme.colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.only(
                      topLeft: const Radius.circular(14),
                      topRight: const Radius.circular(14),
                      bottomLeft: Radius.circular(isMe ? 14 : 2),
                      bottomRight: Radius.circular(isMe ? 2 : 14),
                    ),
                    border: Border.all(
                      color: isMe
                          ? theme.colorScheme.primary.withValues(alpha: 0.15)
                          : theme.colorScheme.outlineVariant,
                      width: 0.8,
                    ),
                  ),
                  child: _buildBubbleContent(context, msg, isMe),
                ),
                const SizedBox(height: 3),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      timeStr,
                      style: TextStyle(
                        fontSize: 10,
                        color:
                            theme.colorScheme.secondary.withValues(alpha: 0.6),
                      ),
                    ),
                    if (isMe) ...[
                      const SizedBox(width: 4),
                      if (msg.status == MessageStatus.sending)
                        Text(
                          '发送中',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: theme.colorScheme.secondary
                                .withValues(alpha: 0.7),
                          ),
                        )
                      else if (msg.status == MessageStatus.failed)
                        Text(
                          '发送失败',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: theme.colorScheme.error,
                          ),
                        )
                      else
                        Text(
                          msg.isRead ? '已读' : '已送达',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: msg.isRead
                                ? theme.colorScheme.primary
                                : theme.colorScheme.secondary
                                    .withValues(alpha: 0.6),
                          ),
                        ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (isMe) ...[
            const SizedBox(width: 8),
            MemberAvatarLink(
              userId: currentUser.id,
              name: currentUser.name,
              gender: currentUser.gender,
              size: 36,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBubbleContent(
    BuildContext context,
    MessageModel msg,
    bool isMe,
  ) {
    final theme = Theme.of(context);
    final textColor = isMe
        ? theme.colorScheme.onPrimaryContainer
        : theme.colorScheme.onSurface;

    switch (msg.msgType) {
      case MessageType.text:
        return Text(
          msg.content,
          style: TextStyle(
            fontSize: 14,
            height: 1.4,
            color: textColor,
          ),
        );
      case MessageType.image:
        final resolvedUrl = ApiClient.instance.resolveStaticUrl(msg.content);
        return ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: Image.network(
            resolvedUrl,
            width: 200,
            height: 140,
            fit: BoxFit.cover,
            loadingBuilder: (ctx, child, progress) {
              if (progress == null) return child;
              return Container(
                width: 200,
                height: 140,
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.5),
                child: const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              );
            },
            errorBuilder: (_, _, _) => Container(
              width: 160,
              height: 100,
              color: theme.colorScheme.surfaceContainerHighest
                  .withValues(alpha: 0.5),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.broken_image_rounded,
                      color: theme.colorScheme.error, size: 28),
                  const SizedBox(height: 4),
                  Text(
                    '图片无法加载',
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.secondary
                          .withValues(alpha: 0.7),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      case MessageType.file:
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                Icons.description_rounded,
                color: theme.colorScheme.primary,
                size: 24,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  msg.fileName ?? '文档附件',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: textColor,
                  ),
                ),
                Text(
                  '${((msg.fileSize ?? 1024) / 1024).toStringAsFixed(1)} KB',
                  style: TextStyle(
                    fontSize: 11,
                    color: theme.colorScheme.secondary.withValues(alpha: 0.7),
                  ),
                ),
              ],
            ),
          ],
        );
    }
  }
}
