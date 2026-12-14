import 'package:icephone_mobile/data/models/monthly_stat_model.dart';
import 'package:icephone_mobile/data/models/post_model.dart';

abstract class IStatsRepository {
  Future<List<StudentMonthlyStatModel>> getMonthlyStats({
    required String month,
    String? department,
  });

  Future<List<PostModel>> getStudentPostsByMonth({
    required String studentId,
    required String month,
  });

  Future<bool> deleteStudentPost(String postId);
}
