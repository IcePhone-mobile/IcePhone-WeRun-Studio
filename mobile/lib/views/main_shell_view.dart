import 'package:flutter/material.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';
import 'package:icephone_mobile/views/chat/chat_detail_view.dart';
import 'package:icephone_mobile/views/chat/conversation_list_view.dart';
import 'package:icephone_mobile/views/collaboration/collaboration_shell.dart';
import 'package:icephone_mobile/views/common/app_background.dart';
import 'package:icephone_mobile/views/feed/feed_list_view.dart';
import 'package:icephone_mobile/views/profile/profile_view.dart';
import 'package:icephone_mobile/views/stats/stats_dashboard_view.dart';
import 'package:provider/provider.dart';

import 'package:icephone_mobile/views/common/floating_glass_nav_bar.dart';

class MainShellView extends StatefulWidget {
  const MainShellView({super.key});

  @override
  State<MainShellView> createState() => _MainShellViewState();
}

enum _Destination { chat, feed, collaboration, stats, profile }

class _MainShellViewState extends State<MainShellView> {
  _Destination _current = _Destination.chat;
  _Destination _previous = _Destination.chat;

  /// 用于在点击底部导航时清掉搜索状态
  final GlobalKey<ConversationListViewState> _chatPageKey =
      GlobalKey<ConversationListViewState>();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final chatVm = context.read<ChatViewModel>();
      // 登录进入主界面后再申请通知权限，并消费冷启动时点击通知带来的会话
      chatVm.requestNotificationPermission();
      _openConversationFromNotification();
    });
  }

  /// 从系统通知进入对应会话：切到消息页并打开该单聊
  Future<void> _openConversationFromNotification() async {
    if (!mounted) return;
    final chatVm = context.read<ChatViewModel>();
    // 只消费一次待打开标记，避免冷启动或 rebuild 期间重复跳转/丢失目标
    final partnerId = chatVm.takePendingOpenPartnerId();
    if (partnerId == null || partnerId.isEmpty) return;

    // 已经处于目标会话页时不重复压栈
    if (chatVm.activePartnerId == partnerId) return;

    // 冷启动时子页尚未绑定 _syncedUserId，先确保同步已启动再解析联系人资料
    final currentUserId = context.read<AuthViewModel>().currentUser?.id;
    if (currentUserId != null) {
      chatVm.startRealtimeSync(currentUserId, periodic: true);
    }

    final partner = await chatVm.resolvePartner(partnerId);
    if (!mounted || partner == null) return;

    // 若从通知切到另一会话，先回到根壳层再打开，避免聊天页/子页多层堆叠
    final navigator = Navigator.of(context);
    navigator.popUntil((route) => route.isFirst);
    if (!mounted) return;

    setState(() {
      _previous = _current;
      _current = _Destination.chat;
    });

    await navigator.push(
      MaterialPageRoute(builder: (_) => ChatDetailView(partner: partner)),
    );
    if (!mounted) return;
    if (currentUserId != null) {
      chatVm.startRealtimeSync(currentUserId, periodic: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final chatVm = context.watch<ChatViewModel>();
    final unreadCount = chatVm.totalUnreadCount;

    // 运行中点击通知时，由待打开会话的变化驱动跳转
    final pendingPartnerId = context.select(
      (ChatViewModel vm) => vm.pendingOpenPartnerId,
    );
    if (pendingPartnerId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openConversationFromNotification();
      });
    }

    final canViewStats = context.select((AuthViewModel vm) => vm.isTeacher);
    final destinations = [
      (
        id: _Destination.chat,
        page: ConversationListView(key: _chatPageKey),
        item: FloatingGlassNavItem(
          icon: Icons.chat_bubble_outline_rounded,
          activeIcon: Icons.chat_bubble_rounded,
          label: '消息',
          badge: unreadCount > 0
              ? Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.error,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 14,
                    minHeight: 14,
                  ),
                  child: Text(
                    unreadCount > 99 ? '99+' : '$unreadCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 8.5,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ),
                )
              : null,
        ),
      ),
      (
        id: _Destination.feed,
        page: const FeedListView(),
        item: const FloatingGlassNavItem(
          icon: Icons.article_outlined,
          activeIcon: Icons.article_rounded,
          label: '动态',
        ),
      ),
      (
        id: _Destination.collaboration,
        page: const Padding(
          padding: EdgeInsets.only(
            bottom: FloatingGlassNavBar.defaultContentClearance,
          ),
          child: CollaborationShell(),
        ),
        item: const FloatingGlassNavItem(
          icon: Icons.dashboard_outlined,
          activeIcon: Icons.dashboard_rounded,
          label: '协作',
        ),
      ),
      if (canViewStats)
        (
          id: _Destination.stats,
          page: const StatsDashboardView(),
          item: const FloatingGlassNavItem(
            icon: Icons.insights_rounded,
            activeIcon: Icons.insights_rounded,
            label: '数据看板',
          ),
        ),
      (
        id: _Destination.profile,
        page: const ProfileView(),
        item: const FloatingGlassNavItem(
          icon: Icons.person_outline_rounded,
          activeIcon: Icons.person_rounded,
          label: '我的',
        ),
      ),
    ];
    final current = !canViewStats && _current == _Destination.stats
        ? _Destination.chat
        : _current;
    final currentIndex = destinations.indexWhere(
      (destination) => destination.id == current,
    );

    return AppBackground(
      opacity: 0.12,
      scaleFactor: 0.50,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // 1. 仅在目标页与当前页之间执行丝滑平移动画，绝不穿透中间页面
            AnimatedSwitcher(
              key: ValueKey(canViewStats),
              duration: const Duration(milliseconds: 260),
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              transitionBuilder: (child, animation) {
                final isCurrentChild =
                    (child.key as ValueKey<_Destination>).value == current;
                final isForward = current.index >= _previous.index;
                final inBegin = isForward
                    ? const Offset(1.0, 0.0)
                    : const Offset(-1.0, 0.0);
                final outEnd = isForward
                    ? const Offset(-1.0, 0.0)
                    : const Offset(1.0, 0.0);

                final tween = isCurrentChild
                    ? Tween<Offset>(begin: inBegin, end: Offset.zero)
                    : Tween<Offset>(begin: outEnd, end: Offset.zero);

                return SlideTransition(
                  position: animation.drive(tween),
                  child: child,
                );
              },
              layoutBuilder: (currentChild, previousChildren) {
                return Stack(
                  fit: StackFit.expand,
                  children: <Widget>[...previousChildren, ?currentChild],
                );
              },
              child: KeyedSubtree(
                key: ValueKey<_Destination>(current),
                child: destinations[currentIndex].page,
              ),
            ),

            // 2. 悬浮于页面之上的纯透明高斯模糊毛玻璃底部导航栏（底层无任何遮罩，页面内容可直接穿透）
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: FloatingGlassNavBar(
                currentIndex: currentIndex,
                onTap: (index) {
                  // 点底部导航即视为离开搜索：连点当前所在的「消息」也要收起键盘
                  _chatPageKey.currentState?.resetSearchFromOutside();
                  final next = destinations[index].id;
                  if (current != next) {
                    setState(() {
                      _previous = current;
                      _current = next;
                    });
                  }
                },
                items: [
                  for (final destination in destinations) destination.item,
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
