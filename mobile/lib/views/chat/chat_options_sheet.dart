import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';
import 'package:icephone_mobile/views/common/app_avatar.dart';
import 'package:icephone_mobile/views/common/role_badge.dart';
import 'package:provider/provider.dart';

/// 单聊会话设置面板（飞书 / 微信风格）
///
/// 顶部为用户名片（点击整卡或头像可查看详细个人资料），
/// 中部为可勾选的会话设置项（消息免打扰 / 置顶会话），
/// 底部为清空聊天记录入口（同时删除本地缓存与服务端数据库）。
class ChatOptionsSheet extends StatefulWidget {
  final UserModel partner;

  /// 聊天记录被清空后的回调（用于让聊天页立即清空消息区域）
  final VoidCallback? onCleared;

  const ChatOptionsSheet({
    super.key,
    required this.partner,
    this.onCleared,
  });

  @override
  State<ChatOptionsSheet> createState() => _ChatOptionsSheetState();
}

class _ChatOptionsSheetState extends State<ChatOptionsSheet> {
  bool _muted = false;
  bool _pinned = false;
  bool _initialized = false;
  bool _clearing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final chatVm = context.read<ChatViewModel>();
    _muted = chatVm.isMuted(widget.partner.id);
    _pinned = chatVm.isPinned(widget.partner.id);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authVm = context.read<AuthViewModel>();
    final currentUserId = authVm.currentUser?.id ?? '';

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 顶部拖拽指示条
            Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: theme.colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 14),

            // 1. 对端用户名片（点击查看个人资料）
            Material(
              color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => showUserProfileDialog(context, widget.partner),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      AppAvatar(
                        name: widget.partner.name,
                        gender: widget.partner.gender,
                        size: 52,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    widget.partner.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),
                                RoleBadge(
                                  role: widget.partner.role,
                                  departmentLead: widget.partner.isDepartmentLead,
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            Text(
                              '${widget.partner.department} · ${widget.partner.number?.isNotEmpty == true ? widget.partner.number : '暂无编号'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.secondary
                                    .withValues(alpha: 0.85),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: theme.colorScheme.secondary.withValues(alpha: 0.55),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 2. 会话设置项
            Material(
              color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  _buildSwitchRow(
                    context,
                    icon: Icons.notifications_off_outlined,
                    title: '消息免打扰',
                    subtitle: '开启后该会话不再弹出系统通知，也不显示未读红点',
                    value: _muted,
                    onChanged: (value) async {
                      setState(() => _muted = value);
                      await context
                          .read<ChatViewModel>()
                          .setConversationMuted(currentUserId, widget.partner.id, value);
                    },
                  ),
                  Divider(
                    height: 1,
                    indent: 54,
                    endIndent: 16,
                    color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
                  ),
                  _buildSwitchRow(
                    context,
                    icon: Icons.push_pin_outlined,
                    title: '置顶会话',
                    subtitle: '将该会话固定显示在最近列表最前方',
                    value: _pinned,
                    onChanged: (value) async {
                      setState(() => _pinned = value);
                      await context
                          .read<ChatViewModel>()
                          .setConversationPinned(currentUserId, widget.partner.id, value);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // 3. 清空聊天记录
            Material(
              color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.75),
              borderRadius: BorderRadius.circular(16),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _clearing
                    ? null
                    : () => _confirmClearHistory(context, currentUserId),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  child: Center(
                    child: _clearing
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: theme.colorScheme.error,
                            ),
                          )
                        : Text(
                            '清空聊天记录',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.error,
                            ),
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSwitchRow(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(9),
              ),
              child: Icon(icon, size: 17, color: theme.colorScheme.primary),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 11.5,
                      color: theme.colorScheme.secondary.withValues(alpha: 0.75),
                    ),
                  ),
                ],
              ),
            ),
            Switch.adaptive(
              value: value,
              activeTrackColor: theme.colorScheme.primary,
              onChanged: onChanged,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmClearHistory(
    BuildContext context,
    String currentUserId,
  ) async {
    final theme = Theme.of(context);
    final chatVm = context.read<ChatViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('清空聊天记录'),
        content: Text(
          '将同时删除本地缓存与数据库中的全部聊天记录，且不可恢复。确定清空与 ${widget.partner.name} 的聊天记录吗？',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.colorScheme.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('清空'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _clearing = true);
    final remoteSucceeded = await chatVm.clearChatHistory(
      currentUserId,
      widget.partner.id,
    );
    if (!mounted) return;
    setState(() => _clearing = false);

    navigator.pop();
    widget.onCleared?.call();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          remoteSucceeded
              ? '聊天记录已清空'
              : '本地聊天记录已清空，服务端同步失败，请稍后重试',
        ),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}

/// 展示指定成员的完整个人资料（与全局名片风格保持一致）
Future<void> showUserProfileDialog(BuildContext context, UserModel user) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => UserProfileDialog(user: user),
  );
}

class UserProfileDialog extends StatelessWidget {
  final UserModel user;

  const UserProfileDialog({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
      child: Container(
        padding: const EdgeInsets.fromLTRB(22, 24, 22, 16),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainer,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.8),
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              children: [
                AppAvatar(
                  name: user.name,
                  gender: user.gender,
                  size: 68,
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        user.name,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    RoleBadge(
                      role: user.role,
                      departmentLead: user.isDepartmentLead,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    user.department,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            Divider(color: theme.colorScheme.outlineVariant.withValues(alpha: 0.8)),
            const SizedBox(height: 6),
            _infoRow(
              context,
              icon: Icons.badge_outlined,
              label: user.role.isStudent ? '学号' : '工号',
              value: user.number,
            ),
            _infoRow(
              context,
              icon: Icons.phone_outlined,
              label: '手机号',
              value: user.phone,
            ),
            _infoRow(
              context,
              icon: Icons.mail_outline_rounded,
              label: '邮箱',
              value: user.email,
            ),
            _infoRow(
              context,
              icon: Icons.notes_rounded,
              label: '个人简介',
              value: user.bio,
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('关闭'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _infoRow(
    BuildContext context, {
    required IconData icon,
    required String label,
    required String? value,
  }) {
    final theme = Theme.of(context);
    final text = (value == null || value.trim().isEmpty) ? '未填写' : value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: theme.colorScheme.secondary.withValues(alpha: 0.7)),
          const SizedBox(width: 8),
          SizedBox(
            width: 62,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                color: theme.colorScheme.secondary.withValues(alpha: 0.8),
              ),
            ),
          ),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13,
                height: 1.35,
                color: value == null || value.trim().isEmpty
                    ? theme.colorScheme.secondary.withValues(alpha: 0.55)
                    : theme.colorScheme.onSurface,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
