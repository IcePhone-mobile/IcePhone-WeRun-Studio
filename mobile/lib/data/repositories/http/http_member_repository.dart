import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/member_repository.dart';

///成员公开资料仓储实现
class HttpMemberRepository implements IMemberRepository {
  final ApiClient _client;

  HttpMemberRepository({ApiClient? apiClient})
      : _client = apiClient ?? ApiClient.instance;

  @override
  Future<UserModel> getMemberById(String userId) async {
    final data = await _client.get('/api/user/${Uri.encodeComponent(userId)}');
    if (data is Map<String, dynamic>) {
      return UserModel.fromJson(data);
    }
    throw Exception('获取成员资料失败');
  }

  @override
  Future<List<PostModel>> getMemberPosts(String authorId) async {
    final data = await _client.get('/api/feed/posts', queryParams: {
      'page': 1,
      'size': 50,
      'authorId': authorId,
    });

    if (data is Map<String, dynamic>) {
      final records = data['records'] as List?;
      if (records != null) {
        return records
            .map((item) => PostModel.fromJson(item as Map<String, dynamic>))
            .toList();
      }
    }
    return [];
  }
}
