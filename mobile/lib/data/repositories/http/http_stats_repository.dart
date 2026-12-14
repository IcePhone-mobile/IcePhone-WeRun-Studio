import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/data/models/monthly_stat_model.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/data/repositories/stats_repository.dart';

/// 基于真实 HTTP 后端服务的教师端数据看板仓储实现
class HttpStatsRepository implements IStatsRepository {
  final ApiClient _client;

  HttpStatsRepository({ApiClient? apiClient})
      : _client = apiClient ?? ApiClient.instance;

  @override
  Future<List<StudentMonthlyStatModel>> getMonthlyStats({
    required String month,
    String? department,
  }) async {
    final queryParams = <String, dynamic>{
      'month': month,
    };
    if (department != null && department.isNotEmpty && department != '全部部门') {
      queryParams['department'] = department;
    }

    final data = await _client.get('/api/stats/monthly', queryParams: queryParams);
    if (data is List) {
      return data
          .map((item) => StudentMonthlyStatModel.fromJson(item as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  @override
  Future<List<PostModel>> getStudentPostsByMonth({
    required String studentId,
    required String month,
  }) async {
    final data = await _client.get(
      '/api/stats/students/$studentId/posts',
      queryParams: {'month': month},
    );
    if (data is List) {
      return data
          .map((item) => PostModel.fromJson(item as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  @override
  Future<bool> deleteStudentPost(String postId) async {
    await _client.delete('/api/feed/posts/$postId');
    return true;
  }
}
