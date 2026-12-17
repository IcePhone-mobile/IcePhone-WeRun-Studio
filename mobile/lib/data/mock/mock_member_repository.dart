import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/member_repository.dart';

/// 离线成员公开资料仓储实现
class MockMemberRepository implements IMemberRepository {
  @override
  Future<UserModel> getMemberById(String userId) async {
    final matched = MockData.users.where((u) => u.id == userId).toList();
    if (matched.isEmpty) {
      throw Exception('未找到该成员');
    }
    return matched.first;
  }

  @override
  Future<List<PostModel>> getMemberPosts(String authorId) async {
    final posts = MockData.initialPosts
        .where((p) => p.authorId == authorId)
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return posts;
  }
}
