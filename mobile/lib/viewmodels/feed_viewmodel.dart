import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/core/network/api_exception.dart';
import 'package:icephone_mobile/data/models/comment_model.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/feed_repository.dart';

class FeedViewModel extends ChangeNotifier {
  final IFeedRepository _feedRepo;

  List<PostModel> _posts = [];
  final Map<String, PostModel> _postOverrides = {};
  List<CommentModel> _activeComments = [];
  String? _activeCommentPostId;
  bool _isLoadingPosts = false;
  bool _isLoadingComments = false;
  bool _isPublishing = false;
  String? _lastActionError;

  FeedViewModel({required IFeedRepository feedRepository})
      : _feedRepo = feedRepository;

  List<PostModel> get posts => _posts;
  List<CommentModel> get activeComments => _activeComments;
  String? get activeCommentPostId => _activeCommentPostId;
  bool get isLoadingPosts => _isLoadingPosts;
  bool get isLoadingComments => _isLoadingComments;
  bool get isPublishing => _isPublishing;
  String? get lastActionError => _lastActionError;

  PostModel? postById(String postId) {
    final index = _posts.indexWhere((p) => p.id == postId);
    if (index != -1) return _posts[index];
    return _postOverrides[postId];
  }

  Future<void> loadPosts() async {
    _isLoadingPosts = true;
    notifyListeners();

    _posts = (await _feedRepo.getPosts()).toList();
    _sortPosts();
    _lastActionError = null;

    _isLoadingPosts = false;
    notifyListeners();
  }

  /// 切换点赞状态
  /// 返回后端确认后的最新动态，供本列表以外的页面同步同一条数据
  /// 失败返回 null，此时动态流自身已回滚
  Future<PostModel?> toggleLike(String postId, String userId) async {
    // 乐观局部更新
    final index = _posts.indexWhere((p) => p.id == postId);
    if (index != -1) {
      final old = _posts[index];
      final newIsLiked = !old.isLiked;
      final newLikeCount = newIsLiked ? old.likeCount + 1 : old.likeCount - 1;
      _posts = List<PostModel>.from(_posts);
      _posts[index] = old.copyWith(
        isLiked: newIsLiked,
        likeCount: newLikeCount < 0 ? 0 : newLikeCount,
      );
      notifyListeners();
    }

    try {
      final updated = await _feedRepo.toggleLike(postId, userId);
      final idx = _posts.indexWhere((p) => p.id == postId);
      if (idx != -1) {
        _posts = List<PostModel>.from(_posts);
        _posts[idx] = updated;
        notifyListeners();
      }
      return updated;
    } catch (_) {
      // 失败时回滚
      await loadPosts();
      return null;
    }
  }

  Future<bool> togglePin(String postId, {required bool pin}) async {
    try {
      final updated = pin
          ? await _feedRepo.pinPost(postId)
          : await _feedRepo.unpinPost(postId);
      _lastActionError = null;

      final index = _posts.indexWhere((p) => p.id == postId);
      if (index != -1) {
        _posts = List<PostModel>.from(_posts)..[index] = updated;
        _sortPosts();
      } else {
        _postOverrides[postId] = updated;
      }
      notifyListeners();
      return true;
    } catch (error) {
      _lastActionError = error is ApiException
          ? error.message
          : error.toString().replaceFirst('Exception: ', '');
      notifyListeners();
      return false;
    }
  }

  void _sortPosts() {
    _posts.sort((a, b) {
      if (a.isPinned != b.isPinned) {
        return a.isPinned ? -1 : 1;
      }
      if (a.isPinned) {
        final pinTimeCompare =
            (b.pinnedAt ?? b.createdAt).compareTo(a.pinnedAt ?? a.createdAt);
        if (pinTimeCompare != 0) return pinTimeCompare;
      }
      final createTimeCompare = b.createdAt.compareTo(a.createdAt);
      if (createTimeCompare != 0) return createTimeCompare;
      return b.id.compareTo(a.id);
    });
  }

  Future<bool> publishPost({
    required UserModel author,
    required String content,
    List<String> images = const [],
  }) async {
    if (content.trim().isEmpty) return false;

    _isPublishing = true;
    notifyListeners();

    final newPost = PostModel(
      id: 'post_${DateTime.now().millisecondsSinceEpoch}',
      authorId: author.id,
      authorName: author.name,
      authorGender: author.gender,
      authorRole: author.role,
      authorDepartmentLead: author.isDepartmentLead,
      department: author.department,
      content: content.trim(),
      images: images,
      likeCount: 0,
      isLiked: false,
      commentCount: 0,
      createdAt: DateTime.now(),
    );

    await _feedRepo.createPost(newPost);
    await loadPosts();

    _isPublishing = false;
    notifyListeners();
    return true;
  }

  /// 真实上传图片
  Future<String?> uploadImage(String filePath) async {
    try {
      return await _feedRepo.uploadImage(filePath);
    } catch (_) {
      return null;
    }
  }

  Future<void> loadComments(String postId) async {
    _activeCommentPostId = postId;
    _isLoadingComments = true;
    notifyListeners();

    _activeComments = (await _feedRepo.getComments(postId)).toList();

    _isLoadingComments = false;
    notifyListeners();
  }

  Future<bool> publishComment({
    required String postId,
    required UserModel author,
    required String content,
  }) async {
    if (content.trim().isEmpty) return false;

    final newComment = CommentModel(
      id: 'cmt_${DateTime.now().millisecondsSinceEpoch}',
      postId: postId,
      userId: author.id,
      userName: author.name,
      userGender: author.gender,
      userRole: author.role.memberLabel(departmentLead: author.isDepartmentLead),
      content: content.trim(),
      createdAt: DateTime.now(),
    );

    await _feedRepo.addComment(newComment);
    
    // 同步刷新当前评论与主贴列表中的评论计数
    _activeComments = List<CommentModel>.from(_activeComments)..insert(0, newComment);
    final postIndex = _posts.indexWhere((p) => p.id == postId);
    if (postIndex != -1) {
      _posts = List<PostModel>.from(_posts);
      _posts[postIndex] = _posts[postIndex].copyWith(
        commentCount: _posts[postIndex].commentCount + 1,
      );
    }
    notifyListeners();
    return true;
  }

  Future<bool> deletePost(String postId) async {
    try {
      final success = await _feedRepo.deletePost(postId);
      if (success) {
        _posts = List<PostModel>.from(_posts)..removeWhere((p) => p.id == postId);
        _postOverrides.remove(postId);
        if (_activeCommentPostId == postId) {
          _activeCommentPostId = null;
          _activeComments = [];
        }
        notifyListeners();
        return true;
      }
    } catch (_) {}
    return false;
  }
}
