import 'package:flutter/material.dart';
import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/feed_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/theme_viewmodel.dart';
import 'package:icephone_mobile/views/common/animated_like_button.dart';
import 'package:icephone_mobile/views/common/empty_state.dart';
import 'package:icephone_mobile/views/common/member_avatar_link.dart';
import 'package:icephone_mobile/views/common/pinned_badge.dart';
import 'package:icephone_mobile/views/common/role_badge.dart';
import 'package:icephone_mobile/views/feed/create_post_dialog.dart';
import 'package:icephone_mobile/views/feed/post_detail_view.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class FeedListView extends StatefulWidget {
  const FeedListView({super.key});

  @override
  State<FeedListView> createState() => _FeedListViewState();
}

class _FeedListViewState extends State<FeedListView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<FeedViewModel>().loadPosts();
    });
  }

  String _formatTime(DateTime time) {
    final now = DateTime.now();
    final difference = now.difference(time);
    if (difference.isNegative || difference.inMinutes < 1) {
      return '刚刚';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes}分钟前';
    } else if (difference.inHours < 24) {
      return '${difference.inHours}小时前';
    } else {
      return DateFormat('MM-dd HH:mm').format(time);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final feedVm = context.watch<FeedViewModel>();
    final authVm = context.watch<AuthViewModel>();
    final themeVm = context.watch<ThemeViewModel>();

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: Column(
          children: [
            // 顶部精致标题与发动态操作栏（避免与底部悬浮导航栏重叠）
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '组织动态',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.onSurface,
                      letterSpacing: -0.3,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        onPressed: () =>
                            themeVm.toggleDarkMode(theme.brightness),
                        tooltip: '切换深色模式',
                        iconSize: 20,
                        padding: const EdgeInsets.all(8),
                        style: IconButton.styleFrom(
                          backgroundColor:
                              theme.colorScheme.surfaceContainerHigh,
                          foregroundColor: theme.colorScheme.onSurface,
                        ),
                        icon: Icon(
                          theme.brightness == Brightness.dark
                              ? Icons.light_mode_rounded
                              : Icons.dark_mode_rounded,
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton.icon(
                        onPressed: () => CreatePostDialog.show(context),
                        icon: const Icon(Icons.edit_note_rounded, size: 18),
                        label: const Text(
                          '发动态',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: theme.colorScheme.primary,
                          foregroundColor: theme.colorScheme.onPrimary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                          elevation: 0,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => feedVm.loadPosts(),
                child: feedVm.isLoadingPosts
                    ? const Center(child: CircularProgressIndicator())
                    : feedVm.posts.isEmpty
                    ? const EmptyState(
                        title: '广场暂无动态',
                        subtitle: '点击右上角按钮，抢先发布第一条组织动态！',
                        icon: Icons.article_outlined,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                        itemCount: feedVm.posts.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final post = feedVm.posts[index];
                          return _buildPostCard(
                            context,
                            post,
                            authVm,
                            feedVm,
                            theme,
                          );
                        },
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _navigateToDetail(
    BuildContext context,
    PostModel post, {
    bool autoFocusComment = false,
  }) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            PostDetailView(post: post, autoFocusComment: autoFocusComment),
      ),
    );
  }

  Future<void> _confirmDeletePost(
    BuildContext context,
    PostModel post,
    FeedViewModel feedVm,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除动态确认'),
        content: Text(
          '教师管理操作：确认删除学生【${post.authorName}】发布的此条动态吗？\n删除后该内容及其评论将无法恢复。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
              foregroundColor: Theme.of(context).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('确认删除'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final success = await feedVm.deletePost(post.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(success ? '动态已成功删除' : '删除失败，请稍后重试'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _togglePin(
    BuildContext context,
    PostModel post,
    FeedViewModel feedVm,
  ) async {
    final pin = !post.isPinned;
    final success = await feedVm.togglePin(post.id, pin: pin);
    if (!context.mounted) return;

    final error = feedVm.lastActionError;
    if (!success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error ?? '操作失败，请稍后重试'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Widget _buildPostCard(
    BuildContext context,
    PostModel post,
    AuthViewModel authVm,
    FeedViewModel feedVm,
    ThemeData theme,
  ) {
    return Card(
      color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.90),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _navigateToDetail(context, post),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 头部：作者信息
              Row(
                children: [
                  MemberAvatarLink(
                    userId: post.authorId,
                    name: post.authorName,
                    gender: post.authorGender,
                    size: 42,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          runSpacing: 2,
                          children: [
                            Text(
                              post.authorName,
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            RoleBadge(
                              role: post.authorRole,
                              departmentLead: post.authorDepartmentLead,
                            ),
                            if (post.isPinned) const PinnedBadge(),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                post.department,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: theme.colorScheme.secondary
                                      .withValues(alpha: 0.7),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _formatTime(post.createdAt),
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.colorScheme.secondary.withValues(
                                  alpha: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (authVm.isTeacher) ...[
                    IconButton(
                      icon: Icon(
                        post.isPinned
                            ? Icons.push_pin
                            : Icons.push_pin_outlined,
                        size: 20,
                        color: theme.colorScheme.primary,
                      ),
                      tooltip: post.isPinned ? '取消置顶' : '置顶动态',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _togglePin(context, post, feedVm),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: theme.colorScheme.error.withValues(alpha: 0.8),
                      ),
                      tooltip: '删除动态',
                      visualDensity: VisualDensity.compact,
                      onPressed: () =>
                          _confirmDeletePost(context, post, feedVm),
                    ),
                  ] else
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: theme.colorScheme.secondary.withValues(alpha: 0.3),
                    ),
                ],
              ),
              const SizedBox(height: 12),

              // 帖子正文
              Text(
                post.content,
                style: TextStyle(
                  fontSize: 14.5,
                  height: 1.5,
                  color: theme.colorScheme.onSurface,
                ),
              ),

              // 图片列表展示
              if (post.images.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildImagesGrid(context, post),
              ],

              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 4),

              // 底部互动操作栏（带微动效的点赞 / 穿透评论 / 转发）
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  // 心跳微弹跳动效点赞按钮
                  AnimatedLikeButton(
                    isLiked: post.isLiked,
                    count: post.likeCount,
                    onTap: () {
                      final uid = authVm.currentUser?.id ?? '';
                      feedVm.toggleLike(post.id, uid);
                    },
                  ),

                  // 评论按钮 (点击可直接展开详情页并聚焦评论框)
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () => _navigateToDetail(
                      context,
                      post,
                      autoFocusComment: true,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.chat_bubble_outline_rounded,
                            size: 18,
                            color: theme.colorScheme.secondary.withValues(
                              alpha: 0.8,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${post.commentCount}',
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.colorScheme.secondary.withValues(
                                alpha: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 分享按钮
                  InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('已复制动态链接至剪贴板'),
                          behavior: SnackBarBehavior.floating,
                          duration: Duration(seconds: 1),
                        ),
                      );
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.share_outlined,
                            size: 18,
                            color: theme.colorScheme.secondary.withValues(
                              alpha: 0.8,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '分享',
                            style: TextStyle(
                              fontSize: 13,
                              color: theme.colorScheme.secondary.withValues(
                                alpha: 0.8,
                              ),
                            ),
                          ),
                        ],
                      ),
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

  Widget _buildImagesGrid(BuildContext context, PostModel post) {
    final images = post.images;
    if (images.length == 1) {
      final resolvedUrl = ApiClient.instance.resolveStaticUrl(images.first);
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: Image.network(
            resolvedUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
          ),
        ),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: images.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
        childAspectRatio: 1.2,
      ),
      itemBuilder: (context, index) {
        final resolvedUrl = ApiClient.instance.resolveStaticUrl(images[index]);
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.network(
            resolvedUrl,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => const Icon(Icons.broken_image),
          ),
        );
      },
    );
  }
}
