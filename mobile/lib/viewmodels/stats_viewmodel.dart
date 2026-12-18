import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/data/models/monthly_stat_model.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/stats_repository.dart';

class StatsViewModel extends ChangeNotifier {
  final IStatsRepository _statsRepo;

  late String _selectedMonth;
  String _selectedDepartment = '全部部门';
  List<StudentMonthlyStatModel> _monthlyStats = [];
  bool _isLoading = false;

  // 穿透详情相关
  StudentMonthlyStatModel? _drillDownStudent;
  List<PostModel> _drillDownPosts = [];
  bool _isLoadingDrillDown = false;

  late List<String> availableMonths;
  final List<String> availableDepartments = const [
    '全部部门',
    ...DepartmentConstants.studentOrganizations,
  ];

  static String currentMonthString() {
    final now = DateTime.now();
    final monthStr = now.month.toString().padLeft(2, '0');
    return '${now.year}-$monthStr';
  }

  StatsViewModel({required IStatsRepository statsRepository, String? initialMonth})
      : _statsRepo = statsRepository {
    _selectedMonth = initialMonth ?? currentMonthString();
    availableMonths = _generateAvailableMonths(_selectedMonth);
  }

  static List<String> _generateAvailableMonths(String anchorMonth) {
    final months = <String>{anchorMonth, '2026-11', '2026-10', '2026-09', '2026-08'};
    final parts = anchorMonth.split('-');
    if (parts.length == 2) {
      final y = int.tryParse(parts[0]) ?? 2026;
      final m = int.tryParse(parts[1]) ?? 11;
      for (int i = 0; i < 6; i++) {
        var year = y;
        var month = m - i;
        while (month <= 0) {
          month += 12;
          year -= 1;
        }
        months.add('$year-${month.toString().padLeft(2, '0')}');
      }
    }
    final sorted = months.toList()..sort((a, b) => b.compareTo(a));
    return sorted;
  }

  String get selectedMonth => _selectedMonth;
  String get selectedDepartment => _selectedDepartment;
  List<StudentMonthlyStatModel> get monthlyStats => _monthlyStats;
  bool get isLoading => _isLoading;

  StudentMonthlyStatModel? get drillDownStudent => _drillDownStudent;
  List<PostModel> get drillDownPosts => _drillDownPosts;
  bool get isLoadingDrillDown => _isLoadingDrillDown;

  // 看板指标汇总计算
  int get totalPostsInMonth => _monthlyStats.fold(0, (sum, s) => sum + s.postCount);
  int get totalLikesInMonth => _monthlyStats.fold(0, (sum, s) => sum + s.likeReceivedCount);
  int get totalCommentsInMonth => _monthlyStats.fold(0, (sum, s) => sum + s.commentReceivedCount);
  int get activeStudentCount => _monthlyStats.where((s) => s.postCount > 0).length;
  StudentMonthlyStatModel? get topPoster =>
      _monthlyStats.isNotEmpty ? _monthlyStats.first : null;

  Future<void> loadStats() async {
    _isLoading = true;
    notifyListeners();

    _monthlyStats = await _statsRepo.getMonthlyStats(
      month: _selectedMonth,
      department: _selectedDepartment,
    );

    _isLoading = false;
    notifyListeners();
  }

  /// 解析当前选中的年份 (默认 2026)
  int get selectedYear {
    try {
      return int.parse(_selectedMonth.split('-')[0]);
    } catch (_) {
      return DateTime.now().year;
    }
  }

  /// 解析当前选中的月份数字 (1~12)
  int get selectedMonthNumber {
    try {
      return int.parse(_selectedMonth.split('-')[1]);
    } catch (_) {
      return DateTime.now().month;
    }
  }

  /// 格式化用于展示的友好文案，如 "2026年10月"
  String get formattedSelectedMonth {
    return '$selectedYear年$selectedMonthNumber月';
  }

  /// 计算上一个月的 yyyy-MM
  String get previousMonthString {
    final y = selectedYear;
    final m = selectedMonthNumber;
    if (m == 1) {
      return '${y - 1}-12';
    } else {
      final prevM = (m - 1).toString().padLeft(2, '0');
      return '$y-$prevM';
    }
  }

  /// 计算下一个月的 yyyy-MM
  String get nextMonthString {
    final y = selectedYear;
    final m = selectedMonthNumber;
    if (m == 12) {
      return '${y + 1}-01';
    } else {
      final nextM = (m + 1).toString().padLeft(2, '0');
      return '$y-$nextM';
    }
  }

  /// 是否可以前进到下一个月（不超出未来真实时间）
  bool get canGoToNextMonth {
    final now = DateTime.now();
    final maxYear = now.year >= 2026 ? now.year : 2026;
    final maxMonth = now.year >= 2026 ? now.month : 12;
    if (selectedYear < maxYear) return true;
    if (selectedYear == maxYear) return selectedMonthNumber < maxMonth;
    return false;
  }

  Future<void> goToPreviousMonth() async {
    await changeMonth(previousMonthString);
  }

  Future<void> goToNextMonth() async {
    if (!canGoToNextMonth) return;
    await changeMonth(nextMonthString);
  }

  Future<void> changeMonth(String month) async {
    if (_selectedMonth == month) return;
    _selectedMonth = month;
    await loadStats();
  }

  Future<void> changeDepartment(String department) async {
    if (_selectedDepartment == department) return;
    _selectedDepartment = department;
    await loadStats();
  }

  Future<void> openDrillDown(StudentMonthlyStatModel student) async {
    _drillDownStudent = student;
    _isLoadingDrillDown = true;
    _drillDownPosts = [];
    notifyListeners();

    _drillDownPosts = await _statsRepo.getStudentPostsByMonth(
      studentId: student.userId,
      month: _selectedMonth,
    );

    _isLoadingDrillDown = false;
    notifyListeners();
  }

  void closeDrillDown() {
    _drillDownStudent = null;
    _drillDownPosts = [];
    notifyListeners();
  }

  Future<bool> deleteDrillDownPost(String postId) async {
    try {
      final success = await _statsRepo.deleteStudentPost(postId);
      if (success) {
        _drillDownPosts = List<PostModel>.from(_drillDownPosts)..removeWhere((p) => p.id == postId);
        if (_drillDownStudent != null) {
          final newCount = _drillDownStudent!.postCount > 0 ? _drillDownStudent!.postCount - 1 : 0;
          _drillDownStudent = _drillDownStudent!.copyWith(postCount: newCount);
        }
        await loadStats();
        return true;
      }
    } catch (_) {}
    return false;
  }
}
