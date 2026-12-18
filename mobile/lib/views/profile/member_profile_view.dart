import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/member_repository.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/feed_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/member_profile_viewmodel.dart';
import 'package:icephone_mobile/views/chat/chat_detail_view.dart';
import 'package:icephone_mobile/views/common/animated_like_button.dart';
import 'package:icephone_mobile/views/common/app_avatar.dart';
import 'package:icephone_mobile/views/common/app_background.dart';
import 'package:icephone_mobile/views/common/empty_state.dart';
import 'package:icephone_mobile/views/common/role_badge.dart';
import 'package:icephone_mobile/views/feed/post_detail_view.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// 成员个人主页
/// 由动态流、评论区、会话页点击头像进入，展示该成员的公开资料与其发布的动态，
/// 非本人时提供"发消息"入口直接跳转单聊
class MemberProfileView extends StatelessWidget {
  final String memberId;

  final String? fallbackName;

  /// 是否是从该成员的单聊页点进来
  /// 为 true 时"发消息"直接返回栈中已存在的聊天页，避免同一会话叠加两层
  final bool openedFromOwnChat;

  const MemberProfileView({
    super.key,
    required this.memberId,
    this.fallbackName,
    this.openedFromOwnChat = false,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (ctx) => MemberProfileViewModel(
        memberRepository: ctx.read<IMemberRepository>(),
        memberId: memberId,
      )..load(),
      child: _MemberProfileBody(
        fallbackName: fallbackName,
        openedFromOwnChat: openedFromOwnChat,
      ),
    );
  }
}

class _MemberProfileBody extends StatelessWidget {
  final String? fallbackName;
  final bool openedFromOwnChat;

  const _MemberProfileBody({
    this.fallbackName,
    this.openedFromOwnChat = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final profileVm = context.watch<MemberProfileViewModel>();
    // 动态流持有同一条动态的实时版本
    final feedVm = context.watch<FeedViewModel>();
    final currentUserId = context.watch<AuthViewModel>().currentUser?.id;
    final member = profileVm.member;

    return AppBackground(
      opacity: 0.12,
      scaleFactor: 0.50,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          titleSpacing: 0,
          title: Text(
            member?.name ?? fallbackName ?? '成员主页',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
        ),
        body: SafeArea(
          child: _buildBody(
            context,
            theme,
            profileVm,
            feedVm,
            currentUserId,
            member,
          ),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    ThemeData theme,
    MemberProfileViewModel profileVm,
    FeedViewModel feedVm,
    String? currentUserId,
    UserModel? member,
  ) {
    if (profileVm.isInitialLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    // 资料都没拿到且已有错误：整页错误态，带重试
    if (member == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.person_off_outlined,
                size: 56,
                color: theme.colorScheme.outline,
              ),
              const SizedBox(height: 16),
              Text(
                profileVm.errorMessage ?? '未能加载该成员的主页',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: theme.colorScheme.secondary,
                ),
              ),
              const SizedBox(height: 20),
              OutlinedButton.icon(
                onPressed: () => profileVm.load(),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: const Text('重新加载'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => profileVm.refresh(),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _buildProfileCard(context, theme, member),
          const SizedBox(height: 16),
          if (!profileVm.isSelf(currentUserId)) ...[
            _buildMessageEntry(context, theme, member),
            const SizedBox(height: 16),
          ],
          _buildInfoCard(context, theme, member),
          const SizedBox(height: 20),
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              profileVm.isSelf(currentUserId) ? '我的动态' : 'TA 发布的动态',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          if (profileVm.isLoadingPosts && profileVm.posts.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (profileVm.posts.isEmpty)
            const EmptyState(
              icon: Icons.article_outlined,
              title: '暂无发布的动态',
              subtitle: '该成员还没有在组织动态社区里发布内容',
            )
          else
            ...profileVm.posts.map(
              (post) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _buildPostTile(
                  context,
                  theme,
                  _latestPostOf(post, feedVm),
                  profileVm,
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 顶部名片
  Widget _buildProfileCard(
    BuildContext context,
    ThemeData theme,
    UserModel member,
  ) {
    return Material(
      color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.90),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                AppAvatar(
                  name: member.name,
                  gender: member.gender,
                  size: 68,
                ),
                const SizedBox(width: 18),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              member.name,
                              style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          RoleBadge(
                            role: member.role,
                            departmentLead: member.isDepartmentLead,
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.primaryContainer
                              .withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          member.department,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (member.bio != null && member.bio!.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                member.bio!,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: theme.colorScheme.secondary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 单聊
  Widget _buildMessageEntry(
    BuildContext context,
    ThemeData theme,
    UserModel member,
  ) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        onPressed: () {
          if (openedFromOwnChat) {
            Navigator.of(context).pop();
            return;
          }
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ChatDetailView(partner: member),
            ),
          );
        },
        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18),
        label: const Text(
          '发消息',
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        style: FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  /// 资料明细
  Widget _buildInfoCard(
    BuildContext context,
    ThemeData theme,
    UserModel member,
  ) {
    final rows = <Widget>[];

    if (member.number != null && member.number!.isNotEmpty) {
      rows.add(_buildInfoRow(
        theme,
        icon: Icons.badge_outlined,
        label: member.role.isStudent ? '学号' : '工号',
        value: member.number!,
      ));
    }

    if (member.email != null && member.email!.isNotEmpty) {
      if (rows.isNotEmpty) rows.add(_buildDivider(theme));
      rows.add(_buildInfoRow(
        theme,
        icon: Icons.alternate_email_rounded,
        label: '邮箱',
        value: member.email!,
      ));
    }

    if (member.organization != null && member.organization!.isNotEmpty) {
      if (rows.isNotEmpty) rows.add(_buildDivider(theme));
      rows.add(_buildInfoRow(
        theme,
        icon: Icons.apartment_rounded,
        label: '所属部门',
        value: member.department,
      ));
    }

    if (rows.isEmpty) {
      return const SizedBox.shrink();
    }

    return Material(
      color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.90),
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(children: rows),
      ),
    );
  }

  Widget _buildInfoRow(
    ThemeData theme, {
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.secondary),
          const SizedBox(width: 12),
          Text(
            label,
            style: TextStyle(
              fontSize: 13,
              color: theme.colorScheme.secondary,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider(ThemeData theme) {
    return Divider(
      height: 1,
      thickness: 0.6,
      indent: 16,
      endIndent: 16,
      color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
    );
  }

  /// 动态
  Widget _buildPostTile(
    BuildContext context,
    ThemeData theme,
    PostModel post,
    MemberProfileViewModel profileVm,
  ) {
    final timeText = DateFormat('MM-dd HH:mm').format(post.createdAt);

    return Material(
      color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.90),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => PostDetailView(post: post),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                post.content,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: theme.colorScheme.onSurface,
                ),
              ),
              if (post.images.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.image_outlined,
                      size: 15,
                      color: theme.colorScheme.secondary,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${post.images.length} 张图片',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Text(
                    timeText,
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.secondary.withValues(alpha: 0.8),
                    ),
                  ),
                  const Spacer(),
                  AnimatedLikeButton(
                    isLiked: post.isLiked,
                    count: post.likeCount,
                    iconSize: 15,
                    fontSize: 12,
                    onTap: () => _handleLikeTap(context, post, profileVm),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.mode_comment_outlined,
                    size: 14,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '${post.commentCount}',
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 取该动态的最新版本
  PostModel _latestPostOf(PostModel fallback, FeedViewModel feedVm) {
    final index = feedVm.posts.indexWhere((p) => p.id == fallback.id);
    return index == -1 ? fallback : feedVm.posts[index];
  }

  /// 主页内直接点赞
  /// 先本地翻转给出即时反馈，再交给动态流统一发请求，
  /// 请求失败时用原值回滚
  void _handleLikeTap(
    BuildContext context,
    PostModel post,
    MemberProfileViewModel profileVm,
  ) {
    final currentUserId = context.read<AuthViewModel>().currentUser?.id;
    if (currentUserId == null) return;

    final wasLiked = post.isLiked;
    profileVm.applyPost(
      post.copyWith(
        isLiked: !wasLiked,
        likeCount: wasLiked
            ? (post.likeCount > 0 ? post.likeCount - 1 : 0)
            : post.likeCount + 1,
      ),
    );

    context.read<FeedViewModel>().toggleLike(post.id, currentUserId).then(
      (updated) {
        // 拿到后端确认值就对齐，失败则退回点击前的状态
        profileVm.applyPost(updated ?? post);
      },
    );
  }
}
