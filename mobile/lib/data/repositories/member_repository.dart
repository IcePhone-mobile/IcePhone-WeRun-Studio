import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';

/// 组织成员公开资料仓储
/// - IAuthRepository 只服务"当前登录用户"
/// - IMemberRepository 只读，用于查看"任意成员"的公开主页
abstract class IMemberRepository {
  /// 按成员 ID 查询公开资料
  Future<UserModel> getMemberById(String userId);

  /// 查询指定成员发布的动态
  Future<List<PostModel>> getMemberPosts(String authorId);
}
