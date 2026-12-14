import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/models/monthly_stat_model.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/data/repositories/stats_repository.dart';

class MockStatsRepository implements IStatsRepository {
  final List<StudentMonthlyStatModel> _stats = List.from(MockData.initialMonthlyStats);
  final List<PostModel> _allPosts = List.from(MockData.initialPosts);

  @override
  Future<List<StudentMonthlyStatModel>> getMonthlyStats({
    required String month,
    String? department,
  }) async {
    await Future.delayed(const Duration(milliseconds: 70));
    var result = _stats.where((s) => s.month == month).toList();
    if (department != null &&
        department.isNotEmpty &&
        department != '全部部门' &&
        department != '全部系部') {
      result = result.where((s) => s.department == department).toList();
    }
    // 默认按发帖量降序排序
    result.sort((a, b) => b.postCount.compareTo(a.postCount));
    return result;
  }

  @override
  Future<List<PostModel>> getStudentPostsByMonth({
    required String studentId,
    required String month,
  }) async {
    await Future.delayed(const Duration(milliseconds: 50));
    // 穿透提取该学生在本月发的所有帖子
    final matched = _allPosts.where((p) => p.authorId == studentId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return matched;
  }

  @override
  Future<bool> deleteStudentPost(String postId) async {
    await Future.delayed(const Duration(milliseconds: 50));
    final index = _allPosts.indexWhere((p) => p.id == postId);
    if (index != -1) {
      final post = _allPosts.removeAt(index);
      final statIdx = _stats.indexWhere((s) => s.userId == post.authorId);
      if (statIdx != -1) {
        final oldStat = _stats[statIdx];
        _stats[statIdx] = oldStat.copyWith(
          postCount: oldStat.postCount > 0 ? oldStat.postCount - 1 : 0,
        );
      }
      return true;
    }
    return false;
  }
}
