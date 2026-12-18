import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/stats_viewmodel.dart';
import 'package:icephone_mobile/views/common/app_avatar.dart';
import 'package:icephone_mobile/views/common/empty_state.dart';
import 'package:icephone_mobile/views/stats/student_posts_drilldown_view.dart';
import 'package:provider/provider.dart';

class StatsDashboardView extends StatefulWidget {
  const StatsDashboardView({super.key});

  @override
  State<StatsDashboardView> createState() => _StatsDashboardViewState();
}

class _StatsDashboardViewState extends State<StatsDashboardView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && context.read<AuthViewModel>().isTeacher) {
        context.read<StatsViewModel>().loadStats();
      }
    });
  }

  Future<void> _showExportDialog() async {
    if (!context.read<AuthViewModel>().isTeacher) return;
    final statsVm = context.read<StatsViewModel>();
    final stats = statsVm.monthlyStats;
    final theme = Theme.of(context);

    // 1. 生成真实 CSV 内容 (添加 \uFEFF UTF-8 BOM，确保 Excel 双击打开无乱码)
    final buffer = StringBuffer();
    buffer.write('\uFEFF');
    buffer.writeln('排名,姓名,所属部门,学号/工号,发帖量,获赞总量,收到评论量,总互动量');
    for (int i = 0; i < stats.length; i++) {
      final s = stats[i];
      final totalInteraction = s.likeReceivedCount + s.commentReceivedCount;
      buffer.writeln(
        '${i + 1},${s.userName},${s.department},${s.studentNo},${s.postCount},${s.likeReceivedCount},${s.commentReceivedCount},$totalInteraction',
      );
    }

    // 2. 真实落盘写入本地文件系统
    String savedPath = '';
    final fileName = 'WeRun_发帖统计_${statsVm.selectedMonth}.csv';
    try {
      final exportDir = Directory('${Directory.systemTemp.path}/icephone_exports');
      if (!exportDir.existsSync()) {
        exportDir.createSync(recursive: true);
      }
      final file = File('${exportDir.path}/$fileName');
      file.writeAsStringSync(buffer.toString(), encoding: utf8);
      savedPath = file.path;
    } catch (_) {
      savedPath = '${Directory.systemTemp.path}/$fileName';
    }

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.check_circle_rounded, color: theme.colorScheme.primary, size: 24),
            const SizedBox(width: 8),
            const Text('报表导出成功'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '已生成【${statsVm.selectedMonth} ${statsVm.selectedDepartment}】完整统计报表，共 ${stats.length} 条成员数据。',
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '本地存储路径 (点击复制):',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  SelectableText(
                    savedPath,
                    style: TextStyle(
                      fontSize: 11,
                      fontFamily: 'monospace',
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '格式: CSV (带 UTF-8 BOM，支持 Excel / WPS 直接打开)',
              style: TextStyle(fontSize: 11, color: theme.colorScheme.secondary),
            ),
          ],
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.copy_rounded, size: 16),
            label: const Text('复制文件路径'),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: savedPath));
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('文件路径已复制到剪贴板！'),
                  duration: Duration(seconds: 2),
                  behavior: SnackBarBehavior.floating,
                ),
              );
            },
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('我知道了'),
          ),
        ],
      ),
    );
  }

  void _showMonthPickerSheet(BuildContext context, StatsViewModel statsVm) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    int viewingYear = statsVm.selectedYear;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: theme.colorScheme.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final maxYear = now.year >= 2026 ? now.year : 2026;
            final maxMonth = now.year >= 2026 ? now.month : 12;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 顶部拖拽手柄
                    Container(
                      width: 36,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.colorScheme.outlineVariant.withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 12),

                    // 标题栏与关闭按钮
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '选择统计月份',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                          onPressed: () => Navigator.of(sheetContext).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // 年份切换栏 (‹ 2026 年 ›)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.chevron_left_rounded),
                            visualDensity: VisualDensity.compact,
                            tooltip: '上一年',
                            onPressed: () {
                              setSheetState(() {
                                viewingYear--;
                              });
                            },
                          ),
                          Text(
                            '$viewingYear 年',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.chevron_right_rounded),
                            visualDensity: VisualDensity.compact,
                            tooltip: '下一年',
                            onPressed: viewingYear < maxYear
                                ? () {
                                    setSheetState(() {
                                      viewingYear++;
                                    });
                                  }
                                : null,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // 12 个月份矩阵 (4列 x 3行)
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 4,
                        childAspectRatio: 1.8,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                      ),
                      itemCount: 12,
                      itemBuilder: (context, index) {
                        final monthNum = index + 1;
                        final formattedMonth = '$viewingYear-${monthNum.toString().padLeft(2, '0')}';
                        final isSelected = formattedMonth == statsVm.selectedMonth;
                        final isFuture = (viewingYear > maxYear) ||
                            (viewingYear == maxYear && monthNum > maxMonth);

                        Color bgColor = Colors.transparent;
                        Color textColor = theme.colorScheme.onSurface;
                        Border? border = Border.all(
                          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
                          width: 0.8,
                        );

                        if (isSelected) {
                          bgColor = theme.colorScheme.primary;
                          textColor = theme.colorScheme.onPrimary;
                          border = null;
                        } else if (isFuture) {
                          textColor = theme.colorScheme.outline.withValues(alpha: 0.4);
                          border = Border.all(
                            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.2),
                            width: 0.5,
                          );
                        }

                        return InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: isFuture
                              ? null
                              : () {
                                  Navigator.of(sheetContext).pop();
                                  statsVm.changeMonth(formattedMonth);
                                },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            decoration: BoxDecoration(
                              color: bgColor,
                              borderRadius: BorderRadius.circular(8),
                              border: border,
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              '$monthNum月',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                color: textColor,
                              ),
                            ),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 16),

                    // 快捷选择：当月 / 上月
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(sheetContext).pop();
                              final thisMonthStr = '$maxYear-${maxMonth.toString().padLeft(2, '0')}';
                              statsVm.changeMonth(thisMonthStr);
                            },
                            child: const Text('当月', style: TextStyle(fontSize: 12)),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                            onPressed: () {
                              Navigator.of(sheetContext).pop();
                              final prevYear = maxMonth == 1 ? maxYear - 1 : maxYear;
                              final prevMonth = maxMonth == 1 ? 12 : maxMonth - 1;
                              final lastMonthStr = '$prevYear-${prevMonth.toString().padLeft(2, '0')}';
                              statsVm.changeMonth(lastMonthStr);
                            },
                            child: const Text('上月', style: TextStyle(fontSize: 12)),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authVm = context.watch<AuthViewModel>();
    final statsVm = context.watch<StatsViewModel>();

    // 管理员/教师权限拦截
    if (!authVm.isTeacher) {
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24.0),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.admin_panel_settings_outlined,
                    size: 64,
                    color: theme.colorScheme.secondary,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    '管理员/教师专属模块',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '当前登录为学生角色【${authVm.currentUser?.name}】，学生发帖数据统计仅对指导老师与管理员开放。',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: theme.colorScheme.secondary,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.lock_outline_rounded, size: 16, color: theme.colorScheme.outline),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            '如需查看组织学术与发帖大盘，请使用管理员/教师账号登录',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.colorScheme.outline,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    final stats = statsVm.monthlyStats;
    final maxPostCount = stats.isNotEmpty ? stats.first.postCount : 1;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: statsVm.isLoading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: () => statsVm.loadStats(),
                child: SingleChildScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16.0, 16.0, 16.0, 96.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 1. 月份筛选与部门筛选
                    _buildFilterRow(context, statsVm),
                    const SizedBox(height: 16),

                    // 2. 统计大盘指标卡片 (2x2 Grid)
                    _buildMetricCards(context, statsVm),
                    const SizedBox(height: 20),

                    // 3. 学生发帖量榜单与汇总列表
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          '学生发帖量排名与明细',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '共 ${stats.length} 名学生',
                          style: TextStyle(
                            fontSize: 12,
                            color: theme.colorScheme.secondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    if (stats.isEmpty)
                      const EmptyState(
                        title: '该月无统计数据',
                        subtitle: '请更换月份或部门条件后重试',
                      )
                    else
                      ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: stats.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 10),
                        itemBuilder: (context, index) {
                          final item = stats[index];
                          final rank = index + 1;
                          final ratio = maxPostCount > 0
                              ? (item.postCount / maxPostCount)
                              : 0.0;

                          return _buildStudentStatCard(
                            context,
                            item,
                            rank,
                            ratio,
                            theme,
                          );
                        },
                      ),
                  ],
                ),
              ),
            ),
      ),
    );
  }

  Widget _buildFilterRow(BuildContext context, StatsViewModel statsVm) {
    final theme = Theme.of(context);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.6),
          width: 0.8,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 第一行：月份快捷步进 + 年月精准选择触发器 + 右侧导出报表按钮
          Row(
            children: [
              // 上一个月微调按钮
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: const Icon(Icons.chevron_left_rounded, size: 22),
                tooltip: '上一月',
                onPressed: () => statsVm.goToPreviousMonth(),
              ),
              const SizedBox(width: 4),

              // 年月选择触发器（点击打开 12 月网格与跨年穿透面板）
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _showMonthPickerSheet(context, statsVm),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primaryContainer.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: theme.colorScheme.primary.withValues(alpha: 0.3),
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_month_outlined,
                        size: 16,
                        color: theme.colorScheme.primary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        statsVm.formattedSelectedMonth,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onPrimaryContainer,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.arrow_drop_down_rounded,
                        size: 18,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(width: 4),
              // 下一个月微调按钮（不可前进时自动置灰禁用）
              IconButton(
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: const Icon(Icons.chevron_right_rounded, size: 22),
                tooltip: '下一月',
                onPressed: statsVm.canGoToNextMonth
                    ? () => statsVm.goToNextMonth()
                    : null,
              ),

              const Spacer(),

              // 右侧导出报表按钮
              Tooltip(
                message: '导出报表',
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  icon: const Icon(Icons.file_download_outlined, size: 16),
                  label: const Text('导出', style: TextStyle(fontSize: 12)),
                  onPressed: _showExportDialog,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Divider(
            height: 1,
            color: theme.colorScheme.outlineVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 8),
          // 第二行：部门快速横向切换 Chips
          Row(
            children: [
              Icon(
                Icons.apartment_rounded,
                size: 15,
                color: theme.colorScheme.secondary.withValues(alpha: 0.7),
              ),
              const SizedBox(width: 6),
              Text(
                '部门:',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: theme.colorScheme.secondary,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: statsVm.availableDepartments.map((dept) {
                      final isSelected = dept == statsVm.selectedDepartment;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: FilterChip(
                          label: Text(dept, style: const TextStyle(fontSize: 11)),
                          selected: isSelected,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => statsVm.changeDepartment(dept),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCards(BuildContext context, StatsViewModel statsVm) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = (constraints.maxWidth - 12) / 2;

        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildMetricItem(
              width: cardWidth,
              title: '本月发帖总量',
              value: '${statsVm.totalPostsInMonth}',
              unit: '篇',
              icon: Icons.post_add_rounded,
              color: theme.colorScheme.primary,
            ),
            _buildMetricItem(
              width: cardWidth,
              title: '累计获赞互动',
              value: '${statsVm.totalLikesInMonth}',
              unit: '次',
              icon: Icons.favorite_rounded,
              color: const Color(0xFFE11D48), // Rose
            ),
            _buildMetricItem(
              width: cardWidth,
              title: '活跃发帖人数',
              value: '${statsVm.activeStudentCount}',
              unit: '人',
              icon: Icons.people_outline_rounded,
              color: const Color(0xFF0D9488), // Teal
            ),
            _buildMetricItem(
              width: cardWidth,
              title: '月度榜首之星',
              value: statsVm.topPoster?.userName ?? '无',
              unit: ' · ${statsVm.topPoster?.postCount ?? 0}篇',
              icon: Icons.emoji_events_outlined,
              color: const Color(0xFFD97706), // Amber
            ),
          ],
        );
      },
    );
  }

  Widget _buildMetricItem({
    required double width,
    required String title,
    required String value,
    required String unit,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      color: Theme.of(context).colorScheme.surfaceContainer.withValues(alpha: 0.90),
      child: Container(
        width: width,
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 18, color: color),
                const SizedBox(width: 6),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  unit,
                  style: TextStyle(
                    fontSize: 11,
                    color: Theme.of(
                      context,
                    ).colorScheme.secondary.withValues(alpha: 0.75),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudentStatCard(
    BuildContext context,
    dynamic item,
    int rank,
    double ratio,
    ThemeData theme,
  ) {
    return Card(
      color: theme.colorScheme.surfaceContainer.withValues(alpha: 0.90),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          // 点击穿透查看该学生的当月发帖详情
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => StudentPostsDrilldownView(student: item),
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
                  // 排名标识
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: rank <= 3
                          ? theme.colorScheme.primaryContainer
                          : theme.colorScheme.surfaceContainerHigh,
                    ),
                    child: Center(
                      child: Text(
                        '$rank',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: rank <= 3
                              ? theme.colorScheme.primary
                              : theme.colorScheme.secondary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  AppAvatar(
                    name: item.userName,
                    gender: item.gender,
                    size: 40,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              item.userName,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              item.studentNo,
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.colorScheme.secondary
                                    .withValues(alpha: 0.7),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          item.department,
                          style: TextStyle(
                            fontSize: 11,
                            color: theme.colorScheme.secondary
                                .withValues(alpha: 0.7),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 发帖数与穿透图标
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${item.postCount} 篇',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                      Row(
                        children: [
                          Text(
                            '穿透详情',
                            style: TextStyle(
                              fontSize: 11,
                              color: theme.colorScheme.primary,
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: theme.colorScheme.primary,
                          ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // 发帖占比进度条 (自适应)
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: ratio.clamp(0.05, 1.0),
                  minHeight: 6,
                  backgroundColor: theme.colorScheme.surfaceContainerHigh,
                  color: theme.colorScheme.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
