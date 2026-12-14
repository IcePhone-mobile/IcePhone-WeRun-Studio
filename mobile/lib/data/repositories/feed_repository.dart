import 'package:icephone_mobile/data/models/comment_model.dart';
import 'package:icephone_mobile/data/models/post_model.dart';

abstract class IFeedRepository {
  Future<List<PostModel>> getPosts();
  Future<PostModel> createPost(PostModel post);
  Future<PostModel> toggleLike(String postId, String userId);
  Future<List<CommentModel>> getComments(String postId);
  Future<CommentModel> addComment(CommentModel comment);
  Future<bool> deletePost(String postId);
  Future<String> uploadImage(String filePath);
}
