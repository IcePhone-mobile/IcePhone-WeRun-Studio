import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/monthly_stat_model.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/stats_viewmodel.dart';
import 'package:icephone_mobile/views/common/app_avatar.dart';
import 'package:icephone_mobile/views/common/app_background.dart';
import 'package:icephone_mobile/views/common/empty_state.dart';
import 'package:icephone_mobile/views/feed/post_detail_view.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class StudentPostsDrilldownView extends StatefulWidget {
  final StudentMonthlyStatModel student;

  const StudentPostsDrilldownView({super.key, required this.student});

  @override
  State<StudentPostsDrilldownView> createState() =>
      _StudentPostsDrilldownViewState();
}

class _StudentPostsDrilldownViewState extends State<StudentPostsDrilldownView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.read<AuthViewModel>().isTeacher) {
        context.read<StatsViewModel>().openDrillDown(widget.student);
      }
    });
  }

  Future<void> _confirmDeletePost(
    BuildContext context,
    PostModel post,
    StatsViewModel statsVm,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('删除动态确认'),
        content: Text(
          '教师管理操作：确认删除学生【${widget.student.userName}】发布的此条动态吗？\n删除后该内容及其评论将无法恢复，并同步扣减其月度发帖量。',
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

    if (confirmed == true &&
        context.mounted &&
        context.read<AuthViewModel>().isTeacher) {
      final success = await statsVm.deleteDrillDownPost(post.id);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(success ? '动态已成功删除并更新统计' : '删除失败，请稍后重试'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!context.watch<AuthViewModel>().isTeacher) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('管理员/教师专属模块')),
      );
    }
    final theme = Theme.of(context);
    final statsVm = context.watch<StatsViewModel>();

    return AppBackground(
      opacity: 0.12,
      scaleFactor: 0.50,
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          backgroundColor: Colors.transparent,
          elevation: 0,
          title: Text('${widget.student.userName} 的发帖明细'),
        ),
        body: Column(
          children: [
            // 头部：学生月份概览卡片
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(16),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.90),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: theme.colorScheme.outlineVariant,
              ),
            ),
            child: Row(
              children: [
                AppAvatar(
                  name: widget.student.userName,
                  gender: widget.student.gender,
                  size: 48,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            widget.student.userName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '学号: ${widget.student.studentNo}',
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.secondary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${widget.student.department} · 统计月份: ${widget.student.month}',
                        style: TextStyle(
                          fontSize: 12,
                          color: theme.colorScheme.secondary
                              .withValues(alpha: 0.8),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 12,
                        children: [
                          Text(
                            '发帖: ${widget.student.postCount} 篇',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          Text(
                            '获赞: ${widget.student.likeReceivedCount}',
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.secondary,
                            ),
                          ),
                          Text(
                            '评论: ${widget.student.commentReceivedCount}',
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
              ],
            ),
          ),

          // 帖子时间轴列表
          Expanded(
            child: statsVm.isLoadingDrillDown
                ? const Center(child: CircularProgressIndicator())
                : statsVm.drillDownPosts.isEmpty
                    ? const EmptyState(
                        title: '该月无发帖记录',
                        subtitle: '该同学在当前月份内未公开发布过组织动态',
                        icon: Icons.history_edu_outlined,
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: statsVm.drillDownPosts.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final post = statsVm.drillDownPosts[index];
                          final timeStr = DateFormat('yyyy-MM-dd HH:mm')
                              .format(post.createdAt);

                          return Card(
                            color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.90),
                            clipBehavior: Clip.antiAlias,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => PostDetailView(post: post),
                                  ),
                                );
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(14.0),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.calendar_today_rounded,
                                          size: 13,
                                          color: theme.colorScheme.secondary,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          timeStr,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: theme.colorScheme.secondary,
                                          ),
                                        ),
                                        const Spacer(),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: theme
                                                .colorScheme.surfaceContainerHigh,
                                            borderRadius:
                                                BorderRadius.circular(4),
                                          ),
                                          child: Text(
                                            '互动数: ${post.likeCount + post.commentCount}',
                                            style: TextStyle(
                                              fontSize: 11,
                                              color: theme.colorScheme.secondary,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          icon: Icon(
                                            Icons.delete_outline_rounded,
                                            size: 18,
                                            color: theme.colorScheme.error.withValues(alpha: 0.8),
                                          ),
                                          tooltip: '删除此动态',
                                          visualDensity: VisualDensity.compact,
                                          onPressed: () => _confirmDeletePost(context, post, statsVm),
                                        ),
                                        Icon(
                                          Icons.chevron_right_rounded,
                                          size: 16,
                                          color: theme.colorScheme.secondary
                                              .withValues(alpha: 0.4),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      post.content,
                                      style: TextStyle(
                                        fontSize: 14,
                                        height: 1.45,
                                        color: theme.colorScheme.onSurface,
                                      ),
                                    ),
                                    if (post.images.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      Text(
                                        '[附图 ${post.images.length} 张]',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    ),
  );
}
}
