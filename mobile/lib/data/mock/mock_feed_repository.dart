import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/models/comment_model.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/data/repositories/feed_repository.dart';

class MockFeedRepository implements IFeedRepository {
  final List<PostModel> _posts = List.from(MockData.initialPosts);
  final List<CommentModel> _comments = List.from(MockData.initialComments);

  @override
  Future<List<PostModel>> getPosts() async {
    await Future.delayed(const Duration(milliseconds: 60));
    _posts.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List.unmodifiable(_posts);
  }

  @override
  Future<PostModel> createPost(PostModel post) async {
    await Future.delayed(const Duration(milliseconds: 120));
    _posts.insert(0, post);
    return post;
  }

  @override
  Future<PostModel> toggleLike(String postId, String userId) async {
    final index = _posts.indexWhere((p) => p.id == postId);
    if (index != -1) {
      final old = _posts[index];
      final newIsLiked = !old.isLiked;
      final newLikeCount = newIsLiked ? old.likeCount + 1 : old.likeCount - 1;
      final updated = old.copyWith(
        isLiked: newIsLiked,
        likeCount: newLikeCount < 0 ? 0 : newLikeCount,
      );
      _posts[index] = updated;
      return updated;
    }
    throw Exception('Post not found');
  }

  @override
  Future<List<CommentModel>> getComments(String postId) async {
    await Future.delayed(const Duration(milliseconds: 40));
    final list = _comments.where((c) => c.postId == postId).toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  @override
  Future<CommentModel> addComment(CommentModel comment) async {
    await Future.delayed(const Duration(milliseconds: 80));
    _comments.insert(0, comment);

    // 联动更新帖子评论计数
    final postIndex = _posts.indexWhere((p) => p.id == comment.postId);
    if (postIndex != -1) {
      _posts[postIndex] = _posts[postIndex].copyWith(
        commentCount: _posts[postIndex].commentCount + 1,
      );
    }
    return comment;
  }

  @override
  Future<bool> deletePost(String postId) async {
    await Future.delayed(const Duration(milliseconds: 60));
    _posts.removeWhere((p) => p.id == postId);
    _comments.removeWhere((c) => c.postId == postId);
    return true;
  }

  @override
  Future<String> uploadImage(String filePath) async {
    await Future.delayed(const Duration(milliseconds: 100));
    return 'https://images.unsplash.com/photo-1517694712202-14dd9538aa97?auto=format&fit=crop&w=600&q=80';
  }
}
