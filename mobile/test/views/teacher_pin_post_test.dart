import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/mock/mock_feed_repository.dart';
import 'package:icephone_mobile/data/models/post_model.dart';
import 'package:icephone_mobile/data/models/user_model.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/feed_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/theme_viewmodel.dart';
import 'package:icephone_mobile/views/common/pinned_badge.dart';
import 'package:icephone_mobile/views/feed/feed_list_view.dart';
import 'package:icephone_mobile/views/feed/post_detail_view.dart';
import 'package:provider/provider.dart';

void main() {
  group('Post pin model & viewmodel', () {
    test('PostModel parses pin fields and defaults', () {
      final json = {
        'id': 'post_1',
        'authorId': 'u_student_1',
        'authorName': '测试用户',
        'authorGender': 1,
        'authorRole': 'STUDENT',
        'department': 'WeRun · 前端',
        'content': '置顶动态解析测试',
        'createdAt': '2026-12-16T10:00:00',
        'isPinned': true,
        'pinnedAt': '2026-12-16T11:00:00',
      };

      final pinned = PostModel.fromJson(json);
      expect(pinned.isPinned, isTrue);
      expect(pinned.pinnedAt, DateTime(2026, 12, 16, 11));

      final plain = PostModel.fromJson({
        ...json,
        'isPinned': 0,
        'pinnedAt': null,
      });
      expect(plain.isPinned, isFalse);
      expect(plain.pinnedAt, isNull);
    });

    test('togglePin pins to top and unpins back to normal order', () async {
      final viewModel = FeedViewModel(feedRepository: MockFeedRepository());
      await viewModel.loadPosts();
      expect(viewModel.posts.first.id, 'post_1');
      expect(viewModel.posts.first.isPinned, isFalse);

      expect(await viewModel.togglePin('post_3', pin: true), isTrue);
      expect(viewModel.posts.first.id, 'post_3');
      expect(viewModel.posts.first.isPinned, isTrue);
      expect(viewModel.posts.first.pinnedAt, isNotNull);
      expect(viewModel.lastActionError, isNull);

      expect(await viewModel.togglePin('post_3', pin: false), isTrue);
      expect(viewModel.posts.first.id, 'post_1');
      final restored = viewModel.posts.firstWhere((p) => p.id == 'post_3');
      expect(restored.isPinned, isFalse);
      expect(restored.pinnedAt, isNull);
    });

    test('togglePin reports the limit error and keeps at most five pinned',
        () async {
      final repository = MockFeedRepository();
      final viewModel = FeedViewModel(feedRepository: repository);
      await viewModel.loadPosts();

      final base = viewModel.posts.first;
      await repository.createPost(
        base.copyWith(
          id: 'post_5',
          content: '测试动态 5',
          isPinned: false,
          clearPinnedAt: true,
          createdAt: DateTime.now(),
        ),
      );
      await repository.createPost(
        base.copyWith(
          id: 'post_6',
          content: '测试动态 6',
          isPinned: false,
          clearPinnedAt: true,
          createdAt: DateTime.now(),
        ),
      );
      await viewModel.loadPosts();

      for (final id in ['post_1', 'post_2', 'post_3', 'post_4', 'post_5']) {
        expect(await viewModel.togglePin(id, pin: true), isTrue);
      }
      expect(viewModel.posts.where((p) => p.isPinned).length, 5);

      expect(await viewModel.togglePin('post_6', pin: true), isFalse);
      expect(viewModel.lastActionError, '最多只能置顶 5 条动态');
      expect(viewModel.postById('post_6')?.isPinned, isFalse);
    });
  });

  group('Post pin UI', () {
    testWidgets('Student sees the pinned badge but no pin or delete actions',
        (tester) async {
      _usePhoneScreen(tester);
      final feedVm = FeedViewModel(feedRepository: MockFeedRepository());
      await tester.runAsync(() async {
        await feedVm.loadPosts();
        await feedVm.togglePin('post_2', pin: true);
      });

      await tester.pumpWidget(
        _buildFeedApp(userId: 'u_student_1', feedVm: feedVm),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(PinnedBadge), findsOneWidget);
      expect(find.byTooltip('置顶动态'), findsNothing);
      expect(find.byTooltip('取消置顶'), findsNothing);
      expect(find.byTooltip('删除动态'), findsNothing);
    });

    testWidgets('Teacher pins a post from the feed list', (tester) async {
      _usePhoneScreen(tester);
      final feedVm = FeedViewModel(feedRepository: MockFeedRepository());
      await tester.pumpWidget(
        _buildFeedApp(userId: 'u_teacher_1', feedVm: feedVm),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(feedVm.posts, isNotEmpty);
      final targetId = feedVm.posts.first.id;
      expect(find.byTooltip('置顶动态'), findsWidgets);

      await tester.tap(find.byTooltip('置顶动态').first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(feedVm.posts.first.id, targetId);
      expect(feedVm.posts.first.isPinned, isTrue);
      expect(find.byType(PinnedBadge), findsOneWidget);
      expect(find.text('动态已置顶'), findsOneWidget);
    });

    testWidgets('Teacher unpins a post from the feed list', (tester) async {
      _usePhoneScreen(tester);
      final feedVm = FeedViewModel(feedRepository: MockFeedRepository());
      await tester.runAsync(() async {
        await feedVm.loadPosts();
        await feedVm.togglePin('post_2', pin: true);
      });

      await tester.pumpWidget(
        _buildFeedApp(userId: 'u_teacher_1', feedVm: feedVm),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byTooltip('取消置顶'), findsOneWidget);
      await tester.tap(find.byTooltip('取消置顶'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(feedVm.posts.first.isPinned, isFalse);
      expect(feedVm.postById('post_2')?.isPinned, isFalse);
      expect(find.byType(PinnedBadge), findsNothing);
      expect(find.text('已取消置顶'), findsOneWidget);
    });

    testWidgets('Teacher toggles pin from the post detail app bar',
        (tester) async {
      _usePhoneScreen(tester);
      final feedVm = FeedViewModel(feedRepository: MockFeedRepository());
      final target = MockData.initialPosts.firstWhere((p) => p.id == 'post_2');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(
              value: _authFor('u_teacher_1'),
            ),
            ChangeNotifierProvider.value(value: feedVm),
          ],
          child: MaterialApp(
            home: PostDetailView(post: target),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byTooltip('置顶动态'), findsOneWidget);
      await tester.tap(find.byTooltip('置顶动态'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(feedVm.postById('post_2')?.isPinned, isTrue);
      expect(find.byType(PinnedBadge), findsOneWidget);
      expect(find.byTooltip('取消置顶'), findsOneWidget);
      expect(find.text('动态已置顶'), findsOneWidget);

      final scaffoldContext = tester.element(find.byType(Scaffold).first);
      ScaffoldMessenger.of(scaffoldContext).clearSnackBars();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byTooltip('取消置顶'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(feedVm.postById('post_2')?.isPinned, isFalse);
      expect(find.byType(PinnedBadge), findsNothing);
      expect(find.byTooltip('置顶动态'), findsOneWidget);
      expect(find.text('已取消置顶'), findsOneWidget);
    });

    testWidgets('Student sees the pinned badge but no actions in detail',
        (tester) async {
      _usePhoneScreen(tester);
      final feedVm = FeedViewModel(feedRepository: MockFeedRepository());
      await tester.runAsync(() async {
        await feedVm.loadPosts();
        await feedVm.togglePin('post_2', pin: true);
      });
      final target = MockData.initialPosts.firstWhere((p) => p.id == 'post_2');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(
              value: _authFor('u_student_1'),
            ),
            ChangeNotifierProvider.value(value: feedVm),
          ],
          child: MaterialApp(
            home: PostDetailView(post: target),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.byType(PinnedBadge), findsOneWidget);
      expect(find.byTooltip('置顶动态'), findsNothing);
      expect(find.byTooltip('取消置顶'), findsNothing);
      expect(find.byTooltip('删除动态'), findsNothing);
    });

    testWidgets('Long pinned student info does not overflow the feed card',
        (tester) async {
      _useNarrowPhoneScreen(tester);
      final longPost = _longStudentPost();
      final repository = MockFeedRepository();
      await tester.runAsync(() async {
        await repository.createPost(longPost);
      });
      final feedVm = FeedViewModel(feedRepository: repository);

      await tester.pumpWidget(
        _buildFeedApp(userId: 'u_teacher_1', feedVm: feedVm),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
      expect(find.byType(PinnedBadge), findsOneWidget);
      expect(find.text(longPost.authorName), findsOneWidget);
      expect(find.text(longPost.department), findsOneWidget);
    });

    testWidgets('Long pinned student info does not overflow the detail header',
        (tester) async {
      _useNarrowPhoneScreen(tester);
      final longPost = _longStudentPost();
      final feedVm = FeedViewModel(feedRepository: MockFeedRepository());

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(
              value: _authFor('u_teacher_1'),
            ),
            ChangeNotifierProvider.value(value: feedVm),
          ],
          child: MaterialApp(
            home: PostDetailView(post: longPost),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
      expect(find.byType(PinnedBadge), findsOneWidget);
      expect(find.text(longPost.authorName), findsOneWidget);
      expect(find.text(longPost.department), findsOneWidget);
    });
  });
}

void _usePhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(1080, 1920);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void _useNarrowPhoneScreen(WidgetTester tester) {
  tester.view.physicalSize = const Size(360, 800);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

PostModel _longStudentPost() {
  return PostModel(
    id: 'post_long_student_info',
    authorId: 'u_student_1',
    authorName: '欧阳娜娜欧阳娜娜欧阳娜娜欧阳娜娜',
    authorRole: UserRole.student,
    department: '哈尔滨工业大学学生组织青年志愿者协会新媒体运营中心 · 小程序端',
    content: '学生信息文案过长时的置顶动态展示测试',
    isPinned: true,
    pinnedAt: DateTime(2026, 12, 17, 10),
    createdAt: DateTime(2026, 12, 16, 10),
  );
}

AuthViewModel _authFor(String userId) {
  final user = MockData.users.firstWhere((u) => u.id == userId);
  return AuthViewModel(authRepository: MockAuthRepository(initialUser: user));
}

Widget _buildFeedApp({
  required String userId,
  required FeedViewModel feedVm,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: _authFor(userId)),
      ChangeNotifierProvider.value(value: feedVm),
      ChangeNotifierProvider(create: (_) => ThemeViewModel()),
    ],
    child: const MaterialApp(home: FeedListView()),
  );
}
