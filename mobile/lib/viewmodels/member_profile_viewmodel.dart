import 'package:flutter/foundation.dart';
import 'package:icephone_mobile/core/network/api_exception.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/data/repositories/member_repository.dart';

/// 成员个人主页视图模型
/// 负责加载指定成员的公开资料与其发布的动态，并对外暴露加载中 / 失败 / 空数据状态
class MemberProfileViewModel extends ChangeNotifier {
  final IMemberRepository _memberRepo;

  final String memberId;

  UserModel? _member;
  List<PostModel> _posts = [];
  bool _isLoadingProfile = false;
  bool _isLoadingPosts = false;
  String? _errorMessage;
  bool _disposed = false;

  MemberProfileViewModel({
    required IMemberRepository memberRepository,
    required this.memberId,
  }) : _memberRepo = memberRepository;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  /// 异步请求可能在页面退出后才回来，此时不能再通知已销毁的监听者
  void _safeNotify() {
    if (_disposed) return;
    notifyListeners();
  }

  UserModel? get member => _member;
  List<PostModel> get posts => _posts;
  bool get isLoadingProfile => _isLoadingProfile;
  bool get isLoadingPosts => _isLoadingPosts;
  String? get errorMessage => _errorMessage;

  /// 是否正在首次加载
  bool get isInitialLoading => _isLoadingProfile && _member == null;

  /// 是否要隐藏"发消息"入口：查看自己的主页时不需要给自己发消息
  bool isSelf(String? currentUserId) =>
      currentUserId != null && currentUserId == memberId;

  /// 并行加载资料与动态，任一失败都收敛为可展示的错误文案
  Future<void> load() async {
    _errorMessage = null;
    _isLoadingProfile = true;
    _isLoadingPosts = true;
    _safeNotify();

    try {
      final results = await Future.wait([
        _memberRepo.getMemberById(memberId),
        _memberRepo.getMemberPosts(memberId),
      ]);
      _member = results[0] as UserModel;
      _posts = (results[1] as List<PostModel>).toList();
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : '加载成员主页失败，请稍后重试';
      _member = null;
      _posts = [];
    } finally {
      _isLoadingProfile = false;
      _isLoadingPosts = false;
      _safeNotify();
    }
  }

  /// 下拉刷新：保留旧内容，仅在失败时给出提示文案
  Future<void> refresh() async {
    try {
      final results = await Future.wait([
        _memberRepo.getMemberById(memberId),
        _memberRepo.getMemberPosts(memberId),
      ]);
      _member = results[0] as UserModel;
      _posts = (results[1] as List<PostModel>).toList();
      _errorMessage = null;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : '刷新失败，请稍后重试';
    }
    _safeNotify();
  }

  /// 用最新的一条动态替换列表中的同 id 项
  /// 用于点赞后的即时反馈与失败回滚，避免整页重新拉取
  void applyPost(PostModel updated) {
    final index = _posts.indexWhere((p) => p.id == updated.id);
    if (index == -1) return;
    _posts = List<PostModel>.from(_posts);
    _posts[index] = updated;
    _safeNotify();
  }
}
