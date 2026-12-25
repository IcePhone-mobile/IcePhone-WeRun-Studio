import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:icephone_mobile/data/models/message_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';
import 'package:icephone_mobile/views/chat/chat_detail_view.dart';
import 'package:icephone_mobile/views/chat/widgets/chat_connection_banner.dart';
import 'package:icephone_mobile/views/common/app_avatar.dart';
import 'package:icephone_mobile/views/common/empty_state.dart';
import 'package:icephone_mobile/views/common/member_avatar_link.dart';
import 'package:icephone_mobile/views/common/role_badge.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class ConversationListView extends StatefulWidget {
  const ConversationListView({super.key});

  @override
  State<ConversationListView> createState() => ConversationListViewState();
}

/// 公开 State，便于外层在点回「消息」时清掉残留的搜索状态
class ConversationListViewState extends State<ConversationListView>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  /// 悬浮毛玻璃底部导航栏占用的高度（导航栏 64 + 上下外边距 20 + 视觉间距 12）
  static const double _navBarInset = 96;

  late TabController _tabController;
  String? _syncedUserId;

  /// 联系人搜索：未聚焦时提示「搜索」，聚焦后提示「请输入学号」
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  String _searchKeyword = '';

  /// 记录键盘上一帧是否弹出，用于识别"键盘被收起"这个动作
  bool _keyboardVisible = false;

  /// Mock 模拟来信的延迟定时器，便于重复触发或销毁时取消
  Timer? _mockIncomingTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (!mounted) return;
      // 切换「最近 / 联系人」时一并退出搜索态，避免留下上一次的搜索状态
      _resetSearch();
    });
    _searchFocus.addListener(() {
      if (!mounted) return;
      // 失焦即结束搜索：按返回键收键盘、点到输入框外都走这里
      if (!_searchFocus.hasFocus && _searchKeyword.isNotEmpty) {
        setState(_clearSearchSilently);
        return;
      }
      setState(() {});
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
    // 离开「消息」页就清空搜索，免得回来还停在搜索结果里
    _clearSearchSilently();
    super.deactivate();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    super.didChangeAppLifecycleState(state);
    if (state == AppLifecycleState.resumed && mounted) {
      context.read<ChatViewModel>().onAppResumed();
    }
  }

  /// 清空搜索并收起键盘
  void _resetSearch() {
    if (!mounted) return;
    // 即使没输入，点空白处也要收起键盘并退出聚焦态
    final wasFocused = _searchFocus.hasFocus;
    _searchFocus.unfocus();
    if (_searchKeyword.isEmpty && _searchController.text.isEmpty) {
      if (wasFocused) setState(() {});
      return;
    }
    setState(_clearSearchSilently);
  }

  /// 供外部调用，退出搜索并收起键盘
  void resetSearchFromOutside() {
    if (!mounted) return;
    _resetSearch();
  }

  /// 只改状态不触发重建，供 deactivate 这类不能在帧内 setState 的时机使用
  void _clearSearchSilently() {
    if (_searchController.text.isNotEmpty) {
      _searchController.clear();
    }
    _searchKeyword = '';
  }

  @override
  void dispose() {
    _mockIncomingTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _tabController.dispose();
    _searchController.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// 键盘收起即视为结束搜索
  /// 按返回键时 Android 会先交给输入法收键盘，PopScope 那一次收不到，只能从这里兜住
  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (!mounted) return;

    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty) return;
    final keyboardVisible = views.first.viewInsets.bottom > 0;
    final wasVisible = _keyboardVisible;
    _keyboardVisible = keyboardVisible;

    if (wasVisible && !keyboardVisible && (_searchKeyword.isNotEmpty || _searchFocus.hasFocus)) {
      _searchFocus.unfocus();
      setState(_clearSearchSilently);
    }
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

    // 有搜索词时，整块内容换成搜索结果；清空后恢复两个标签页
    final searching = _searchKeyword.trim().isNotEmpty;
    // 只要还在搜索态就拦一次返回键，先退出搜索
    final inSearchMode = searching || _searchFocus.hasFocus;

    return PopScope(
      canPop: !inSearchMode,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _resetSearch();
      },
      child: Scaffold(
      backgroundColor: Colors.transparent,
      // 点页面内任何非交互区域即结束搜索；子组件会先消费点击
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _resetSearch,
        child: SafeArea(
          child: Column(
          children: [
            _buildMemberSearchField(theme, chatVm),
            if (chatVm.showConnectionBanner)
              ChatConnectionBanner(
                state: chatVm.connectionState,
                reconnecting: chatVm.hasConnectedBefore,
              ),
            if (searching)
              Expanded(
                child: _buildSearchResultView(
                  context,
                  currentUser,
                  chatVm,
                  theme,
                ),
              )
            else ...[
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
          ],
          ),
        ),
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
      // 底部留白，避免最后一条会话被悬浮导航栏遮挡
      padding: const EdgeInsets.only(top: 4, bottom: _navBarInset),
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
            // 从会话退回时结束搜索，别停在聚焦态里
            _resetSearch();
          },
          child: Container(
            color: chatVm.isPinned(partner.id)
                ? theme.colorScheme.primary.withValues(alpha: 0.04)
                : Colors.transparent,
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
                    if (conv.unreadCount > 0 && !chatVm.isMuted(partner.id))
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
                          RoleBadge(
                            role: partner.role,
                            departmentLead: partner.isDepartmentLead,
                          ),
                          if (chatVm.isPinned(partner.id)) ...[
                            const SizedBox(width: 4),
                            Icon(
                              Icons.push_pin_rounded,
                              size: 13,
                              color: theme.colorScheme.primary
                                  .withValues(alpha: 0.75),
                            ),
                          ],
                          const Spacer(),
                          if (chatVm.isMuted(partner.id)) ...[
                            Icon(
                              Icons.notifications_off_rounded,
                              size: 13,
                              color: theme.colorScheme.secondary
                                  .withValues(alpha: 0.5),
                            ),
                            const SizedBox(width: 4),
                          ],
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
          ),
        );
      },
    );
  }

  /// 构建按一级部门分组的联系人列表。
  Widget _buildContactsView(
    BuildContext context,
    UserModel currentUser,
    ChatViewModel chatVm,
    ThemeData theme,
  ) {
    if (chatVm.isLoadingContacts && chatVm.contacts.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final groupedMap = chatVm.contactGroups;

    return RefreshIndicator(
      onRefresh: () => chatVm.refreshContactsFromDatabase(currentUser.id),
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, _navBarInset),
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
                        groupName == DepartmentConstants.teacherDept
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
                          _resetSearch();
                        },
                        leading: MemberAvatarLink(
                          userId: contact.id,
                          name: contact.name,
                          gender: contact.gender,
                          size: 40,
                          onReturn: _resetSearch,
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
                            RoleBadge(
                              role: contact.role,
                              departmentLead: contact.isDepartmentLead,
                            ),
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
                            _resetSearch();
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

  /// 顶部搜索框：未聚焦显示「搜索」，聚焦后显示「请输入学号或姓名」
  /// 有输入就把下面整块换成搜索结果，清空后回到「最近 / 联系人」两个标签页
  Widget _buildMemberSearchField(ThemeData theme, ChatViewModel chatVm) {
    final hasKeyword = _searchKeyword.isNotEmpty;

    final searchField = TextField(
      controller: _searchController,
      focusNode: _searchFocus,
      textInputAction: TextInputAction.search,
      keyboardType: TextInputType.text,
      // 只允许汉字、字母和数字，拼音连打时非法的候选也会被挡在框外
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9\u4e00-\u9fa5]')),
      ],
      style: const TextStyle(fontSize: 14),
      onChanged: (value) => setState(() => _searchKeyword = value),
      decoration: InputDecoration(
        isDense: true,
        hintText: _searchFocus.hasFocus ? '请输入学号或姓名' : '搜索',
        hintStyle: TextStyle(
          fontSize: 14,
          color: theme.colorScheme.secondary.withValues(alpha: 0.7),
        ),
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 20,
          color: theme.colorScheme.secondary.withValues(alpha: 0.8),
        ),
        prefixIconConstraints: const BoxConstraints(minWidth: 40),
        suffixIcon: hasKeyword
            ? IconButton(
                icon: const Icon(Icons.close_rounded, size: 18),
                tooltip: '清空',
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchKeyword = '');
                },
              )
            : null,
        filled: true,
        fillColor:
            theme.colorScheme.surfaceContainer.withValues(alpha: 0.90),
        contentPadding: const EdgeInsets.symmetric(vertical: 11),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(22),
          borderSide: BorderSide.none,
        ),
      ),
    );

    // 离线 Mock 环境才提供演示入口：模拟对方来信以验证系统通知
    if (!chatVm.canSimulateIncomingMessage) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
        child: searchField,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
      child: Row(
        children: [
          Expanded(child: searchField),
          const SizedBox(width: 6),
          IconButton(
            tooltip: '模拟对方来信（Mock 演示）',
            icon: Icon(
              Icons.notifications_active_outlined,
              size: 20,
              color: theme.colorScheme.primary,
            ),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('3 秒后收到模拟来信，请切到后台查看系统通知'),
                  behavior: SnackBarBehavior.floating,
                ),
              );
              // 延迟发送，给演示者留出切到后台的时间；重复点击或页面销毁时取消旧定时器
              _mockIncomingTimer?.cancel();
              _mockIncomingTimer = Timer(const Duration(seconds: 3), () {
                if (!mounted || chatVm.syncedUserId == null) return;
                chatVm.simulateIncomingMessage();
              });
            },
          ),
        ],
      ),
    );
  }

  /// 搜索结果：按学号片段或姓名匹配，平铺展示，不分组
  /// 点头像进个人主页，点整行或「发消息」进单聊
  Widget _buildSearchResultView(
    BuildContext context,
    UserModel currentUser,
    ChatViewModel chatVm,
    ThemeData theme,
  ) {
    if (chatVm.isLoadingContacts && chatVm.contacts.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    final keyword = _searchKeyword.trim().toLowerCase();
    final matched = chatVm.contacts
        .where((c) =>
            (c.number ?? '').toLowerCase().contains(keyword) ||
            c.name.toLowerCase().contains(keyword))
        .toList();

    if (matched.isEmpty) {
      return const EmptyState(
        icon: Icons.search_off_rounded,
        title: '没有找到相关成员',
        subtitle: '换一段学号或姓名再试试',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
      itemCount: matched.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final contact = matched[index];

        return Card(
          color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.90),
          margin: EdgeInsets.zero,
          child: ListTile(
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            leading: MemberAvatarLink(
              userId: contact.id,
              name: contact.name,
              gender: contact.gender,
              size: 40,
              // 从主页回来就清掉搜索，不要停在只有一个人的结果里
              onReturn: _resetSearch,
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
                RoleBadge(
                  role: contact.role,
                  departmentLead: contact.isDepartmentLead,
                ),
              ],
            ),
            subtitle: Text(
              '${contact.number} · ${contact.department}',
              style: TextStyle(
                fontSize: 11,
                color: theme.colorScheme.secondary.withValues(alpha: 0.8),
              ),
            ),
            trailing: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                visualDensity: VisualDensity.compact,
              ),
              icon: const Icon(Icons.chat_bubble_outline_rounded, size: 14),
              label: const Text('发消息', style: TextStyle(fontSize: 12)),
              onPressed: () => _openChat(context, currentUser, chatVm, contact),
            ),
            onTap: () => _openChat(context, currentUser, chatVm, contact),
          ),
        );
      },
    );
  }

  /// 打开与某个成员的单聊，返回后恢复实时轮询并清空搜索
  Future<void> _openChat(
    BuildContext context,
    UserModel currentUser,
    ChatViewModel chatVm,
    UserModel contact,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => ChatDetailView(partner: contact)),
    );
    if (!mounted) return;
    chatVm.startRealtimeSync(currentUser.id, periodic: true);
    // 从聊天页退回时结束搜索，回到完整列表
    _resetSearch();
  }
}
