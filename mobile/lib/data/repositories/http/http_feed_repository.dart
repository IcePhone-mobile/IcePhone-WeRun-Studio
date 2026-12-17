import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/data/models/comment_model.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/data/repositories/feed_repository.dart';

/// 基于真实 HTTP 后端服务的组织动态社区仓储实现
class HttpFeedRepository implements IFeedRepository {
  final ApiClient _client;

  HttpFeedRepository({ApiClient? apiClient})
      : _client = apiClient ?? ApiClient.instance;

  @override
  Future<List<PostModel>> getPosts() async {
    final data = await _client.get('/api/feed/posts', queryParams: {
      'page': 1,
      'size': 50,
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

  @override
  Future<PostModel> createPost(PostModel post) async {
    final data = await _client.post('/api/feed/posts', body: {
      'content': post.content,
      'images': post.images,
    });

    if (data is Map<String, dynamic>) {
      return PostModel.fromJson(data);
    }
    throw Exception('动态发布失败');
  }

  @override
  Future<PostModel> toggleLike(String postId, String userId) async {
    await _client.post('/api/feed/posts/$postId/like');
    // 重新拉取该动态最新状态
    final data = await _client.get('/api/feed/posts/$postId');
    if (data is Map<String, dynamic>) {
      return PostModel.fromJson(data);
    }
    throw Exception('获取最新动态详情失败');
  }

  @override
  Future<List<CommentModel>> getComments(String postId) async {
    final data = await _client.get('/api/feed/posts/$postId/comments');
    if (data is List) {
      return data
          .map((item) => CommentModel.fromJson(item as Map<String, dynamic>))
          .toList();
    }
    return [];
  }

  @override
  Future<CommentModel> addComment(CommentModel comment) async {
    final data = await _client.post(
      '/api/feed/posts/${comment.postId}/comments',
      body: {
        'content': comment.content,
      },
    );

    if (data is Map<String, dynamic>) {
      return CommentModel.fromJson(data);
    }
    throw Exception('发表评论失败');
  }

  @override
  Future<bool> deletePost(String postId) async {
    await _client.delete('/api/feed/posts/$postId');
    return true;
  }

  @override
  Future<PostModel> pinPost(String postId) async {
    final data = await _client.post('/api/feed/posts/$postId/pin');
    if (data is Map<String, dynamic>) {
      return PostModel.fromJson(data);
    }
    throw Exception('置顶动态失败');
  }

  @override
  Future<PostModel> unpinPost(String postId) async {
    final data = await _client.delete('/api/feed/posts/$postId/pin');
    if (data is Map<String, dynamic>) {
      return PostModel.fromJson(data);
    }
    throw Exception('取消置顶动态失败');
  }

  @override
  Future<String> uploadImage(String filePath) async {
    final result = await _client.uploadMultipartFile('/api/chat/upload', filePath);
    final url = result['url'] as String?;
    if (url != null && url.isNotEmpty) {
      return _client.resolveStaticUrl(url);
    }
    throw Exception('图片上传返回地址为空');
  }
}
