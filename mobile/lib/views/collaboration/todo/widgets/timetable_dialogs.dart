import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:icephone_mobile/data/models/timetable_models.dart';
import 'package:icephone_mobile/viewmodels/timetable_viewmodel.dart';

/// 新增 / 编辑单门课程对话框，校验失败时保留已填内容。
Future<String?> showTimetableCourseFormDialog(
  BuildContext context, {
  required TimetableViewModel viewModel,
  TimetableCourse? editing,
  String? initialDay,
  String? initialSlot,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _CourseFormDialog(
      viewModel: viewModel,
      editing: editing,
      initialDay: initialDay,
      initialSlot: initialSlot,
    ),
  );
}

class _CourseFormDialog extends StatefulWidget {
  const _CourseFormDialog({
    required this.viewModel,
    this.editing,
    this.initialDay,
    this.initialSlot,
  });

  final TimetableViewModel viewModel;
  final TimetableCourse? editing;
  final String? initialDay;
  final String? initialSlot;

  @override
  State<_CourseFormDialog> createState() => _CourseFormDialogState();
}

class _CourseFormDialogState extends State<_CourseFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _weeksCtrl;
  late final TextEditingController _placeCtrl;
  late String _day;
  late String _slot;
  bool _submitting = false;
  String? _error;

  bool get _isEditing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    final e = widget.editing;
    _nameCtrl = TextEditingController(text: e?.courseName ?? '');
    _weeksCtrl = TextEditingController(
      text: e?.weeksText ?? '${widget.viewModel.week}',
    );
    _placeCtrl = TextEditingController(text: e?.place ?? '');
    _day = e?.dayOfWeek ?? widget.initialDay ?? TimetableConstants.days.first;
    _slot = e?.slotCode ?? widget.initialSlot ?? TimetableConstants.slots.first;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _weeksCtrl.dispose();
    _placeCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final msg = await widget.viewModel.saveCourse(
        editingCourseId: widget.editing?.id,
        draft: TimetableCourseDraft(
          academicYear: widget.viewModel.year,
          courseName: _nameCtrl.text.trim(),
          dayOfWeek: _day,
          slotCode: _slot,
          weeks: _weeksCtrl.text.trim(),
          place: _placeCtrl.text.trim().isEmpty ? null : _placeCtrl.text.trim(),
        ),
      );
      if (mounted) Navigator.of(context).pop(msg);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(_isEditing ? '编辑课程' : '新增课程'),
      content: SizedBox(
        width: 380,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${widget.viewModel.year} 学年 · 当前第 ${widget.viewModel.week} 周',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameCtrl,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: '课程名称 *',
                    counterText: '',
                  ),
                  validator: (v) {
                    final t = v?.trim() ?? '';
                    if (t.isEmpty) return '请输入课程名称';
                    if (t.length > 40) return '课程名称最多 40 个字符';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _day,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '星期 *'),
                  items: TimetableConstants.days
                      .map((d) => DropdownMenuItem(value: d, child: Text(d)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _day = v);
                  },
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: _slot,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: '节次 *'),
                  items: TimetableConstants.slots
                      .map(
                        (s) => DropdownMenuItem(
                          value: s,
                          child: Text(
                            '$s 节 · ${TimetableConstants.slotRange(s)}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _slot = v);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _weeksCtrl,
                  maxLength: 120,
                  decoration: const InputDecoration(
                    labelText: '周次 *',
                    helperText: '教学周 1–30，可填 1-8,10,12',
                    counterText: '',
                  ),
                  validator: (v) {
                    try {
                      parseTimetableWeeks(v ?? '');
                      return null;
                    } on FormatException catch (e) {
                      return e.message;
                    }
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _placeCtrl,
                  maxLength: 40,
                  decoration: const InputDecoration(
                    labelText: '地点（选填）',
                    counterText: '',
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: colors.error),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: Text(_submitting ? '保存中…' : '保存课程'),
        ),
      ],
    );
  }
}

/// 课程详情弹窗，提供编辑和删除入口。
Future<void> showTimetableCourseDetailDialog(
  BuildContext context, {
  required TimetableViewModel viewModel,
  required TimetableCourse course,
  required void Function(String message) onFeedback,
}) async {
  final colors = Theme.of(context).colorScheme;
  final action = await showDialog<String>(
    context: context,
    builder: (dialogCtx) => AlertDialog(
      title: Text(course.courseName),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _DetailRow(label: '学年', value: course.academicYear),
          _DetailRow(
            label: '节次',
            value: '${course.dayOfWeek} · ${course.slotCode} 节',
          ),
          _DetailRow(
            label: '上课时间',
            value: TimetableConstants.slotRange(course.slotCode),
          ),
          _DetailRow(label: '教学周', value: course.weeksText),
          _DetailRow(label: '地点', value: course.place ?? '未填写'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogCtx).pop('delete'),
          style: TextButton.styleFrom(foregroundColor: colors.error),
          child: const Text('删除'),
        ),
        OutlinedButton(
          onPressed: () => Navigator.of(dialogCtx).pop('edit'),
          child: const Text('编辑'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(dialogCtx).pop(),
          child: const Text('知道了'),
        ),
      ],
    ),
  );

  if (!context.mounted || action == null) return;
  if (action == 'edit') {
    final msg = await showTimetableCourseFormDialog(
      context,
      viewModel: viewModel,
      editing: course,
    );
    if (msg != null && context.mounted) onFeedback(msg);
  } else if (action == 'delete') {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('确认删除课程'),
        content: Text('确定删除「${course.courseName}」（${course.weeksText} 周）吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('取消'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(backgroundColor: colors.error),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      try {
        await viewModel.deleteCourse(course.id);
        if (context.mounted) onFeedback('已删除课程。');
      } catch (e) {
        if (context.mounted) {
          onFeedback(e.toString().replaceFirst('Exception: ', ''));
        }
      }
    }
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurface,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Excel 导入弹窗：支持下载标准模板、选择 `.xlsx` 文件并上传到服务端原子校验导入。
Future<String?> showTimetableImportDialog(
  BuildContext context, {
  required TimetableViewModel viewModel,
}) {
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ImportDialog(viewModel: viewModel),
  );
}

class _ImportDialog extends StatefulWidget {
  const _ImportDialog({required this.viewModel});

  final TimetableViewModel viewModel;

  @override
  State<_ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<_ImportDialog> {
  PlatformFile? _picked;
  bool _working = false;
  String? _error;
  String? _info;

  Future<void> _downloadTemplate() async {
    if (_working) return;
    setState(() {
      _working = true;
      _error = null;
      _info = null;
    });
    try {
      final bytes = await widget.viewModel.downloadTemplate();
      if (bytes.isEmpty) {
        if (mounted) {
          setState(() => _info = '当前为离线演示模式，请连接后端下载标准 .xlsx 模板。');
        }
        return;
      }
      final savePath = await FilePicker.platform.saveFile(
        dialogTitle: '保存课表导入模板',
        fileName: 'timetable-template.xlsx',
        type: FileType.custom,
        allowedExtensions: const ['xlsx'],
        bytes: bytes,
      );
      if (savePath != null && savePath.isNotEmpty) {
        // Android/iOS 的 content:// URI 已由 saveFile 直接写入，仅在普通文件系统路径下兜底
        if (!savePath.startsWith('content://')) {
          final file = File(savePath);
          if (!await file.exists()) {
            await file.writeAsBytes(bytes, flush: true);
          }
        }
        if (mounted) setState(() => _info = '模板已保存：$savePath');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['xlsx', 'csv'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;
    final file = result.files.single;
    final lower = file.name.toLowerCase();
    if (!lower.endsWith('.xlsx') && !lower.endsWith('.csv')) {
      setState(() => _error = '请选择有效的 .xlsx 或 .csv 文件。');
      return;
    }
    if (file.size > TimetableConstants.maxFileSizeBytes) {
      setState(() => _error = '文件超过 1 MB，请删减后重试。');
      return;
    }
    setState(() {
      _picked = file;
      _error = null;
      _info = null;
    });
  }

  Future<void> _upload() async {
    final file = _picked;
    if (file == null || _working) return;
    setState(() {
      _working = true;
      _error = null;
      _info = null;
    });
    try {
      final Uint8List? bytes = file.bytes;
      final res = await widget.viewModel.importExcel(
        filename: file.name,
        filePath: file.path,
        bytes: bytes,
      );
      if (mounted) {
        Navigator.of(context).pop('已导入 ${res.importedCount} 条课程安排。');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    return AlertDialog(
      title: const Text('导入课表（Excel / CSV）'),
      content: SizedBox(
        width: 380,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: colors.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '支持教务系统导出的二维矩阵课表，也兼容标准五列模板；自动添加到 ${widget.viewModel.year} 学年，不覆盖已有课程。文件 ≤1 MB、≤${TimetableConstants.maxRows} 条；任一错误或冲突整批回滚。',
                style: textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: _working ? null : _downloadTemplate,
                icon: const Icon(Icons.download_rounded, size: 17),
                label: const Text('下载标准模板 (.xlsx)'),
              ),
            ),
            const SizedBox(height: 6),
            OutlinedButton.icon(
              onPressed: _working ? null : _pickFile,
              icon: const Icon(Icons.upload_file_outlined, size: 18),
              label: Text(_picked == null ? '选择 .xlsx 或 .csv 文件' : _picked!.name),
            ),
            if (_info != null) ...[
              const SizedBox(height: 8),
              Text(
                _info!,
                style: textTheme.bodySmall?.copyWith(color: colors.tertiary),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: textTheme.bodySmall?.copyWith(color: colors.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _working ? null : () => Navigator.of(context).pop(),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: (_picked == null || _working) ? null : _upload,
          child: Text(_working ? '处理中…' : '导入课程'),
        ),
      ],
    );
  }
}
