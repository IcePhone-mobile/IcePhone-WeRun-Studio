import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';
import 'package:icephone_mobile/views/chat/chat_detail_view.dart';
import 'package:icephone_mobile/views/common/app_avatar.dart';
import 'package:icephone_mobile/views/common/empty_state.dart';
import 'package:icephone_mobile/views/common/role_badge.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class ConversationListView extends StatefulWidget {
  const ConversationListView({super.key});

  @override
  State<ConversationListView> createState() => _ConversationListViewState();
}

class _ConversationListViewState extends State<ConversationListView>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String? _syncedUserId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final authVm = context.watch<AuthViewModel>();
    final uid = authVm.currentUser?.id;
    if (uid != null && uid != _syncedUserId) {
      _syncedUserId = uid;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          // 开启即时通讯自动实时轮询（支持无感感知新消息并点亮未读红点）
          context.read<ChatViewModel>().startRealtimeSync(uid, periodic: true);
        }
      });
    }
  }

  @override
  void deactivate() {
    // 切换页面或进入二级页时暂停列表轮询，保留全局同步状态
    context.read<ChatViewModel>().pauseListPolling();
    super.deactivate();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);
    if (difference.inDays == 0) {
      return DateFormat('HH:mm').format(time);
    } else if (difference.inDays == 1) {
      return '昨天';
    } else {
      return DateFormat('MM-dd').format(time);
    }
  }

  String _formatMessagePreview(MessageModel? msg) {
    if (msg == null) return '暂无消息';
    switch (msg.msgType) {
      case MessageType.text:
        return msg.content;
      case MessageType.image:
        return '[图片]';
      case MessageType.file:
        return '[文件] ${msg.fileName ?? "文档"}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authVm = context.watch<AuthViewModel>();
    final chatVm = context.watch<ChatViewModel>();
    final currentUser = authVm.currentUser;

    if (currentUser == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            // 顶部内嵌式对称分栏（满宽自适应，无多余突兀按钮与指示字）
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Container(
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(10),
                ),
                padding: const EdgeInsets.all(3),
                child: TabBar(
                  controller: _tabController,
                  indicatorSize: TabBarIndicatorSize.tab,
                  dividerColor: Colors.transparent,
                  indicator: BoxDecoration(
                    color: theme.colorScheme.surfaceContainer,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.04),
                        blurRadius: 4,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  labelColor: theme.colorScheme.primary,
                  unselectedLabelColor: theme.colorScheme.secondary,
                  labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                  tabs: [
                    Tab(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('最近'),
                          if (chatVm.recentConversations.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.primaryContainer,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${chatVm.recentConversations.length}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: theme.colorScheme.primary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    Tab(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Text('联系人'),
                          if (chatVm.contacts.isNotEmpty) ...[
                            const SizedBox(width: 4),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                              decoration: BoxDecoration(
                                color: theme.colorScheme.surfaceContainer,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${chatVm.contacts.length}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: theme.colorScheme.secondary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  // 栏目一：最近 (所有发过消息的人，即时刷新)
                  _buildRecentMessagesView(context, currentUser, chatVm, theme),

                  // 栏目二：联系人 (按分类列出所有联系人，支持刷新按钮向后端数据库查询)
                  _buildContactsView(context, currentUser, chatVm, theme),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建“最近”会话列表
  Widget _buildRecentMessagesView(
    BuildContext context,
    UserModel currentUser,
    ChatViewModel chatVm,
    ThemeData theme,
  ) {
    if (chatVm.isLoadingRecent && chatVm.recentConversations.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final conversations = chatVm.recentConversations;

    if (conversations.isEmpty) {
      return const EmptyState(
        title: '暂无最近会话',
        subtitle: '您尚未与成员产生消息互动\n请前往【联系人】分栏选择成员发起沟通',
        icon: Icons.chat_bubble_outline_rounded,
      );
    }

    return ListView.separated(
      physics: const AlwaysScrollableScrollPhysics(),
      itemCount: conversations.length,
      separatorBuilder: (context, index) => const Divider(
        indent: 72,
        endIndent: 16,
      ),
      itemBuilder: (context, index) {
        final conv = conversations[index];
        final partner = conv.partner;
        final lastMsg = conv.lastMessage;

        return InkWell(
          onTap: () async {
            // 点击进入会话，立即在本地将未读数归零，即刻消除未读小红点
            final idx = chatVm.recentConversations.indexWhere((c) => c.partner.id == partner.id);
            if (idx != -1) {
              chatVm.recentConversations[idx] = chatVm.recentConversations[idx].copyWith(unreadCount: 0);
            }
            await Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ChatDetailView(partner: partner),
              ),
            );
            // 返回后即时恢复实时轮询并同步最新状态
            if (context.mounted) {
              chatVm.startRealtimeSync(currentUser.id, periodic: true);
            }
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 12,
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    AppAvatar(
                      name: partner.name,
                      gender: partner.gender,
                      size: 50,
                    ),
                    if (conv.unreadCount > 0)
                      Positioned(
                        right: -2,
                        top: -2,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.error,
                            shape: BoxShape.circle,
                          ),
                          constraints: const BoxConstraints(
                            minWidth: 18,
                            minHeight: 18,
                          ),
                          child: Center(
                            child: Text(
                              conv.unreadCount > 99
                                  ? '99+'
                                  : '${conv.unreadCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            partner.name,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 6),
                          RoleBadge(role: partner.role),
                          const Spacer(),
                          Text(
                            _formatTime(conv.updatedAt),
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.secondary
                                  .withValues(alpha: 0.7),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _formatMessagePreview(lastMsg),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                color: conv.unreadCount > 0
                                    ? theme.colorScheme.onSurface
                                    : theme.colorScheme.secondary,
                                fontWeight: conv.unreadCount > 0
                                    ? FontWeight.w500
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                          Text(
                            partner.department,
                            style: TextStyle(
                              fontSize: 11,
                              color: theme.colorScheme.secondary
                                  .withValues(alpha: 0.6),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 构建“联系人”分类列表
  /// 严格按照分类标准列出：
  /// - WeRun · 前端
  /// - WeRun · 后端
  /// - IcePhone · 移动端
  /// - IcePhone · 小程序端
  /// - 教师 (老师直接分类为老师)
  Widget _buildContactsView(
    BuildContext context,
    UserModel currentUser,
    ChatViewModel chatVm,
    ThemeData theme,
  ) {
    if (chatVm.isLoadingContacts && chatVm.contacts.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final contacts = chatVm.contacts;

    // 预定义的严格分类组
    final orderedGroups = <String>[
      'WeRun · 前端',
      'WeRun · 后端',
      'IcePhone · 移动端',
      'IcePhone · 小程序端',
      '教师',
    ];

    final Map<String, List<UserModel>> groupedMap = {
      for (final g in orderedGroups) g: <UserModel>[],
    };

    for (final contact in contacts) {
      if (contact.role == UserRole.teacher) {
        groupedMap['教师']!.add(contact);
      } else {
        final key = contact.department;
        if (groupedMap.containsKey(key)) {
          groupedMap[key]!.add(contact);
        } else {
          // 若为新分类则动态加入
          groupedMap.putIfAbsent(key, () => []).add(contact);
        }
      }
    }

    return RefreshIndicator(
      onRefresh: () => chatVm.refreshContactsFromDatabase(currentUser.id),
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        itemCount: groupedMap.keys.length,
        itemBuilder: (context, index) {
          final groupName = groupedMap.keys.elementAt(index);
          final groupMembers = groupedMap[groupName]!;

          return Card(
            color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.90),
            margin: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 分类组头部
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        groupName == '教师'
                            ? Icons.school_rounded
                            : Icons.people_alt_rounded,
                        size: 16,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        groupName,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerHigh,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '${groupMembers.length}人',
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.colorScheme.secondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),

                // 组内联系人列表
                if (groupMembers.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(12.0),
                    child: Text(
                      '暂无成员',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.secondary.withValues(alpha: 0.6),
                      ),
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: groupMembers.length,
                    separatorBuilder: (_, _) => const Divider(indent: 58),
                    itemBuilder: (context, cIndex) {
                      final contact = groupMembers[cIndex];

                      return ListTile(
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 4,
                        ),
                        onTap: () async {
                          final idx = chatVm.recentConversations.indexWhere((c) => c.partner.id == contact.id);
                          if (idx != -1) {
                            chatVm.recentConversations[idx] = chatVm.recentConversations[idx].copyWith(unreadCount: 0);
                          }
                          await Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ChatDetailView(partner: contact),
                            ),
                          );
                          if (context.mounted) {
                            chatVm.startRealtimeSync(currentUser.id, periodic: true);
                          }
                        },
                        leading: AppAvatar(
                          name: contact.name,
                          gender: contact.gender,
                          size: 40,
                        ),
                        title: Row(
                          children: [
                            Text(
                              contact.name,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 6),
                            RoleBadge(role: contact.role),
                          ],
                        ),
                        subtitle: Text(
                          '${contact.number} · 手机: ${contact.phone}',
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.colorScheme.secondary.withValues(alpha: 0.8),
                          ),
                        ),
                        trailing: ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 6,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.chat_bubble_outline_rounded, size: 14),
                          label: const Text('发消息', style: TextStyle(fontSize: 12)),
                          onPressed: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ChatDetailView(partner: contact),
                              ),
                            );
                            if (context.mounted) {
                              chatVm.loadConversations(currentUser.id, silent: true);
                            }
                          },
                        ),
                      );
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
