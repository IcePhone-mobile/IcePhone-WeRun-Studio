import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/data/models/comment_model.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/feed_viewmodel.dart';
import 'package:icephone_mobile/views/common/animated_like_button.dart';
import 'package:icephone_mobile/views/common/app_background.dart';
import 'package:icephone_mobile/views/common/member_avatar_link.dart';
import 'package:icephone_mobile/views/common/pinned_badge.dart';
import 'package:icephone_mobile/views/common/role_badge.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// 动态详情页 (参考 Twitter/X 与 Instagram 界面美学)
/// 支持完整图文展示、大图预览、心跳微动效点赞、内嵌评论流与底部即时评论发布
class PostDetailView extends StatefulWidget {
  final PostModel post;
  final bool autoFocusComment;

  const PostDetailView({
    super.key,
    required this.post,
    this.autoFocusComment = false,
  });

  @override
  State<PostDetailView> createState() => _PostDetailViewState();
}

class _PostDetailViewState extends State<PostDetailView> {
  final TextEditingController _commentController = TextEditingController();
  final FocusNode _commentFocusNode = FocusNode();
  final ScrollController _scrollController = ScrollController();
  bool _canSubmit = false;

  @override
  void initState() {
    super.initState();
    _commentController.addListener(() {
      final hasText = _commentController.text.trim().isNotEmpty;
      if (hasText != _canSubmit) {
        setState(() {
          _canSubmit = hasText;
        });
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final feedVm = context.read<FeedViewModel>();
        if (feedVm.activeCommentPostId != widget.post.id) {
          feedVm.loadComments(widget.post.id);
        }
        if (widget.autoFocusComment) {
          _commentFocusNode.requestFocus();
        }
      }
    });
  }

  @override
  void dispose() {
    _commentController.dispose();
    _commentFocusNode.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  String _formatDetailTime(DateTime time) {
    return DateFormat('yyyy年MM月dd日 HH:mm').format(time);
  }

  String _formatCommentTime(DateTime time) {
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

  void _showImagePreview(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(12),
        child: Stack(
          alignment: Alignment.topRight,
          children: [
            InteractiveViewer(
              clipBehavior: Clip.none,
              minScale: 0.8,
              maxScale: 3.5,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  ApiClient.instance.resolveStaticUrl(imageUrl),
                  fit: BoxFit.contain,
                  errorBuilder: (_, _, _) => Container(
                    padding: const EdgeInsets.all(24),
                    color: Colors.black87,
                    child: const Icon(Icons.broken_image, color: Colors.white70, size: 48),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 10,
              right: 10,
              child: IconButton.filled(
                style: IconButton.styleFrom(
                  backgroundColor: Colors.black54,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.close_rounded, size: 20),
                onPressed: () => Navigator.of(ctx).pop(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _submitComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;

    final authVm = context.read<AuthViewModel>();
    final feedVm = context.read<FeedViewModel>();
    final user = authVm.currentUser;

    if (user != null) {
      final success = await feedVm.publishComment(
        postId: widget.post.id,
        author: user,
        content: text,
      );

      if (success && mounted) {
        _commentController.clear();
        _commentFocusNode.unfocus();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('评论已发布'),
            behavior: SnackBarBehavior.floating,
            duration: Duration(seconds: 1),
          ),
        );
      }
    }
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
              foregroundColor: Colors.white,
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
        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('动态已成功删除'),
              behavior: SnackBarBehavior.floating,
            ),
          );
          Navigator.of(context).pop();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('删除失败，请稍后重试'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final feedVm = context.watch<FeedViewModel>();
    final authVm = context.watch<AuthViewModel>();
    final currentUserId = authVm.currentUser?.id ?? '';

    // 从 ViewModel 中获取最新状态以保证点赞、评论与置顶状态实时同步
    final currentPost = feedVm.postById(widget.post.id) ?? widget.post;

    final comments = feedVm.activeCommentPostId == widget.post.id
        ? feedVm.activeComments
        : const <CommentModel>[];

    return AppBackground(
      opacity: 0.12,
      scaleFactor: 0.50,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: const Text('动态详情'),
          actions: [
            IconButton(
              icon: const Icon(Icons.share_outlined),
              tooltip: '分享动态',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: currentPost.content));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('动态内容已复制到剪贴板'),
                    behavior: SnackBarBehavior.floating,
                    duration: Duration(seconds: 1),
                  ),
                );
              },
            ),
            if (authVm.isTeacher)
              IconButton(
                icon: Icon(
                  currentPost.isPinned
                      ? Icons.push_pin
                      : Icons.push_pin_outlined,
                  color: theme.colorScheme.primary,
                ),
                tooltip: currentPost.isPinned ? '取消置顶' : '置顶动态',
                onPressed: () => _togglePin(context, currentPost, feedVm),
              ),
            if (authVm.isTeacher)
              IconButton(
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: theme.colorScheme.error,
                ),
                tooltip: '删除动态',
                onPressed: () => _confirmDeletePost(context, currentPost, feedVm),
              ),
          ],
        ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              controller: _scrollController,
              padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
              children: [
                // 1. 作者卡片与头部信息
                Row(
                  children: [
                    MemberAvatarLink(
                      userId: currentPost.authorId,
                      name: currentPost.authorName,
                      gender: currentPost.authorGender,
                      size: 46,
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
                                currentPost.authorName,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              RoleBadge(
                                role: currentPost.authorRole,
                                departmentLead: currentPost.authorDepartmentLead,
                              ),
                              if (currentPost.isPinned) const PinnedBadge(),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            currentPost.department,
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.secondary.withValues(alpha: 0.8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // 2. 帖子正文
                Text(
                  currentPost.content,
                  style: TextStyle(
                    fontSize: 15.5,
                    height: 1.6,
                    color: theme.colorScheme.onSurface,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 14),

                // 3. 配图展示 (Instagram/Twitter 优雅圆角相册)
                if (currentPost.images.isNotEmpty) ...[
                  _buildImagesGallery(context, currentPost.images),
                  const SizedBox(height: 14),
                ],

                // 4. 发布时间
                Text(
                  _formatDetailTime(currentPost.createdAt),
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.secondary.withValues(alpha: 0.6),
                  ),
                ),
                const SizedBox(height: 12),

                // 5. 互动统计栏 (Twitter 风格：数据概要)
                const Divider(),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8.0),
                  child: Row(
                    children: [
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: '${currentPost.likeCount} ',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            TextSpan(
                              text: '点赞',
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.secondary.withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 20),
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: '${currentPost.commentCount} ',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.onSurface,
                              ),
                            ),
                            TextSpan(
                              text: '评论',
                              style: TextStyle(
                                fontSize: 12,
                                color: theme.colorScheme.secondary.withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),

                // 6. 快捷操作栏 (心跳微动效点赞 / 评论聚焦 / 分享)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      AnimatedLikeButton(
                        isLiked: currentPost.isLiked,
                        count: currentPost.likeCount,
                        onTap: () {
                          feedVm.toggleLike(currentPost.id, currentUserId);
                        },
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () {
                          _commentFocusNode.requestFocus();
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: Row(
                            children: [
                              Icon(
                                Icons.chat_bubble_outline_rounded,
                                size: 18,
                                color: theme.colorScheme.secondary.withValues(alpha: 0.8),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '${currentPost.commentCount}',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                  color: theme.colorScheme.secondary.withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () {
                          Clipboard.setData(ClipboardData(text: currentPost.content));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('已复制动态链接至剪贴板'),
                              behavior: SnackBarBehavior.floating,
                              duration: Duration(seconds: 1),
                            ),
                          );
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          child: Row(
                            children: [
                              Icon(
                                Icons.share_outlined,
                                size: 18,
                                color: theme.colorScheme.secondary.withValues(alpha: 0.8),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                '分享',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: theme.colorScheme.secondary.withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(),
                const SizedBox(height: 10),

                // 7. 评论流标题
                Row(
                  children: [
                    const Text(
                      '全部评论',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${comments.length}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.secondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // 8. 评论列表呈现
                if (feedVm.isLoadingComments && comments.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24.0),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (comments.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 32.0),
                    child: Column(
                      children: [
                        Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 40,
                          color: theme.colorScheme.secondary.withValues(alpha: 0.3),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '还没有评论，留下你的想法吧',
                          style: TextStyle(
                            fontSize: 13,
                            color: theme.colorScheme.secondary.withValues(alpha: 0.6),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: comments.length,
                    separatorBuilder: (_, _) => const Divider(indent: 48, height: 18),
                    itemBuilder: (context, index) {
                      return _buildCommentTile(context, comments[index], theme);
                    },
                  ),
              ],
            ),
          ),

          // 9. 底部吸附式评论撰写栏 (Instagram 经典样式)
          Container(
            padding: EdgeInsets.only(
              left: 14,
              right: 14,
              top: 10,
              bottom: 10 + MediaQuery.of(context).padding.bottom,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.92),
              border: Border(
                top: BorderSide(
                  color: theme.colorScheme.outlineVariant,
                  width: 0.8,
                ),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _commentController,
                    focusNode: _commentFocusNode,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _submitComment(),
                    decoration: InputDecoration(
                      hintText: '友善写评论...',
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHigh,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide(
                          color: theme.colorScheme.primary.withValues(alpha: 0.5),
                          width: 1,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  child: IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: _canSubmit
                          ? theme.colorScheme.primary
                          : theme.colorScheme.surfaceContainerHigh,
                      foregroundColor: _canSubmit
                          ? theme.colorScheme.onPrimary
                          : theme.colorScheme.secondary.withValues(alpha: 0.4),
                    ),
                    icon: const Icon(Icons.send_rounded, size: 18),
                    onPressed: _canSubmit ? _submitComment : null,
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

  Widget _buildImagesGallery(BuildContext context, List<String> images) {
    if (images.length == 1) {
      return GestureDetector(
        onTap: () => _showImagePreview(context, images.first),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Image.network(
              ApiClient.instance.resolveStaticUrl(images.first),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: Colors.grey[200],
                child: const Icon(Icons.broken_image),
              ),
            ),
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
        childAspectRatio: 1.15,
      ),
      itemBuilder: (context, index) {
        return GestureDetector(
          onTap: () => _showImagePreview(context, images[index]),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.network(
              ApiClient.instance.resolveStaticUrl(images[index]),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: Colors.grey[200],
                child: const Icon(Icons.broken_image),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildCommentTile(BuildContext context, CommentModel comment, ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        MemberAvatarLink(
          userId: comment.userId,
          name: comment.userName,
          gender: comment.userGender,
          size: 36,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    comment.userName,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      comment.userRole,
                      style: TextStyle(
                        fontSize: 10,
                        color: theme.colorScheme.secondary,
                      ),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _formatCommentTime(comment.createdAt),
                    style: TextStyle(
                      fontSize: 11,
                      color: theme.colorScheme.secondary.withValues(alpha: 0.6),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                comment.content,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.45,
                  color: theme.colorScheme.onSurface,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
