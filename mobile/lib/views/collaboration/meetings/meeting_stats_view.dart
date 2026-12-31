import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/meeting_stats_model.dart';
import 'package:icephone_mobile/data/repositories/meeting_repository.dart';
import 'package:icephone_mobile/viewmodels/meeting_viewmodel.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_detail_view.dart';
import 'package:icephone_mobile/views/collaboration/meetings/meeting_widgets.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// 协作 · 会议 · 部门统计
/// 版式与 docs/prototypes/lab-workspace 的统计区块对齐，口径见需求文档 §7
class MeetingStatsView extends StatefulWidget {
  const MeetingStatsView({
    super.key,
    required this.repository,
    required this.actor,
    this.host,
  });

  final IMeetingRepository repository;
  final MeetingActor actor;

  /// 会议页传入，用于从统计下钻到同一份详情的已加载数据
  final MeetingViewModel? host;

  @override
  State<MeetingStatsView> createState() => _MeetingStatsViewState();
}

enum _StatsRange {
  month('本月', 0),
  days90('近 90 天', 90),
  all('全部', null);

  const _StatsRange(this.label, this.days);

  final String label;
  final int? days;
}

class _MeetingStatsViewState extends State<MeetingStatsView> {
  _StatsRange _range = _StatsRange.days90;
  late String _department =
      widget.actor.isTeacher ? 'ALL' : widget.actor.department;
  MeetingStats? _stats;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  (DateTime?, DateTime?) get _window {
    final now = DateTime.now();
    switch (_range) {
      case _StatsRange.month:
        return (
          DateTime(now.year, now.month, 1),
          DateTime(now.year, now.month, now.day),
        );
      case _StatsRange.days90:
        return (
          DateTime(now.year, now.month, now.day).subtract(const Duration(days: 89)),
          DateTime(now.year, now.month, now.day),
        );
      case _StatsRange.all:
        return (null, null);
    }
  }

  Future<void> _load() async {
    setState(() {
      _isLoading = true;
      _error = null;
    });
    final (from, to) = _window;
    try {
      final stats = await widget.repository.fetchStats(
        widget.actor,
        department: _department,
        from: from,
        to: to,
      );
      if (!mounted) return;
      setState(() => _stats = stats);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: scheme.surface,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                  children: _body(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: Icon(Icons.arrow_back, size: 20, color: scheme.onSurface),
          ),
          Expanded(
            child: Text(
              '会议统计',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: scheme.onSurface,
                letterSpacing: -0.3,
              ),
            ),
          ),
          if (widget.actor.isTeacher)
            DropdownButton<String>(
              value: _department,
              underline: const SizedBox.shrink(),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: scheme.onSurfaceVariant,
              ),
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('全部')),
                DropdownMenuItem(value: 'WeRun', child: Text('WeRun')),
                DropdownMenuItem(value: 'IcePhone', child: Text('IcePhone')),
                DropdownMenuItem(value: '实验室', child: Text('实验室')),
              ],
              onChanged: (value) {
                if (value == null || value == _department) return;
                setState(() => _department = value);
                _load();
              },
            ),
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final stats = _stats;
    if (_isLoading && stats == null) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 60),
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }
    if (_error != null && stats == null) {
      return [
        MeetingNote('统计加载失败：$_error', tone: MeetingTone.amber),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton(
            onPressed: _load,
            style: meetingOutlineStyle(context),
            child: const Text('重试'),
          ),
        ),
      ];
    }
    final data = stats ?? const MeetingStats();

    return [
      _rangeChips(context),
      MeetingPanel(
        title: '部门概览',
        trailing: Text(
          data.department.isEmpty || data.department == 'ALL'
              ? '全部部门'
              : data.department,
          style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
        ),
        children: [
          Text(
            data.rangeLabel,
            style: TextStyle(fontSize: 10.5, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _metric(context, '场次', '${data.sessions}'),
              _metric(context, '已结束', '${data.finishedSessions}'),
              _metric(context, '应到人次', '${data.expectedAttendances}'),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _metric(context, '正常签到', '${data.normalCheckins}'),
              _metric(context, '补签通过', '${data.makeupCheckins}'),
              _metric(context, '出席率', data.attendanceRateLabel, strong: true),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              _metric(context, '应交产出', '${data.outputRequired}'),
              _metric(context, '已归档', '${data.outputArchived}'),
              _metric(
                context,
                '归档率',
                data.outputRequired == 0
                    ? '—'
                    : '${(data.outputArchived / data.outputRequired * 100).round()}%',
                strong: true,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '口径：取消不计场次；出席与产出只算已结束且未取消的会议；会前请假不计应到，未回应仍计入。',
            style: TextStyle(
              fontSize: 10,
              height: 1.6,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
      MeetingSectionTitle(title: '本期会议', trailing: '${data.items.length} 场'),
      if (data.items.isEmpty)
        const MeetingEmpty(title: '该区间内没有会议')
      else
        for (var i = 0; i < data.items.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          _itemTile(context, data.items[i]),
        ],
    ];
  }

  Widget _rangeChips(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          for (final range in _StatsRange.values) ...[
            Padding(
              padding: const EdgeInsets.only(right: 7),
              child: ChoiceChip(
                label: Text(range.label),
                selected: _range == range,
                showCheckmark: false,
                labelStyle: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: _range == range
                      ? scheme.onPrimary
                      : scheme.onSurfaceVariant,
                ),
                selectedColor: scheme.primary,
                backgroundColor: scheme.surfaceContainer,
                side: BorderSide(color: scheme.outlineVariant),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                onSelected: (_) {
                  if (_range == range) return;
                  setState(() => _range = range);
                  _load();
                },
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metric(
    BuildContext context,
    String label,
    String value, {
    bool strong = false,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: strong ? 19 : 16,
              height: 1.2,
              fontWeight: FontWeight.w800,
              color: strong ? scheme.primary : scheme.onSurface,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(fontSize: 10, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }

  Widget _itemTile(BuildContext context, MeetingStatsItem item) {
    final host = widget.host;
    final tone = item.canceled
        ? MeetingTone.gray
        : item.finished
        ? MeetingTone.gray
        : MeetingTone.blue;
    final tag = item.canceled
        ? '已取消'
        : item.finished
        ? (item.outputArchived ? '产出已归档' : '已结束')
        : '未开始';
    final meta = item.finished
        ? '应到 ${item.expected} · 签到 ${item.checkedIn}'
              '${item.makeup > 0 ? ' · 补签 ${item.makeup}' : ''}'
        : item.startAt == null
        ? '—'
        : DateFormat('MM-dd HH:mm').format(item.startAt!);
    return MeetingItemTile(
      tone: tone,
      title: item.title,
      source: item.department.isEmpty ? '本部门' : item.department,
      meta: meta,
      tag: tag,
      tagTone: item.outputArchived ? MeetingTone.teal : tone,
      onTap: host == null || host.meetingById(item.id) == null
          ? () {}
          : () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ChangeNotifierProvider<MeetingViewModel>.value(
                  value: host,
                  child: MeetingDetailView(meetingId: item.id),
                ),
              ),
            ),
    );
  }
}
