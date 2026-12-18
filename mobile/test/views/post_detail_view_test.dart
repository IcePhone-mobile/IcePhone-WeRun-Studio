import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/mock/mock_data.dart';
import 'package:icephone_mobile/data/mock/mock_feed_repository.dart';
import 'package:icephone_mobile/data/mock/mock_stats_repository.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/feed_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/stats_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/theme_viewmodel.dart';
import 'package:icephone_mobile/views/feed/feed_list_view.dart';
import 'package:icephone_mobile/views/feed/post_detail_view.dart';
import 'package:icephone_mobile/views/stats/student_posts_drilldown_view.dart';
import 'package:provider/provider.dart';

void main() {
  group('PostDetailView and Feed Interaction Tests', () {
    testWidgets('Tapping post card in FeedListView navigates to PostDetailView',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final authRepo = MockAuthRepository(initialUser: MockData.users.first);
      final authVm = AuthViewModel(authRepository: authRepo);
      final feedRepo = MockFeedRepository();
      final feedVm = FeedViewModel(feedRepository: feedRepo);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider.value(value: feedVm),
            ChangeNotifierProvider(create: (_) => ThemeViewModel()),
          ],
          child: const MaterialApp(
            home: FeedListView(),
          ),
        ),
      );

      // 加载帖子
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      // 验证动态列表存在第一条帖子
      final firstPost = feedVm.posts.first;
      expect(find.text(firstPost.authorName), findsWidgets);
      expect(find.text(firstPost.content), findsOneWidget);

      // 点击帖子卡片穿透进入 PostDetailView
      await tester.tap(find.text(firstPost.content));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      // 验证已进入 PostDetailView
      expect(find.text('动态详情'), findsOneWidget);
      expect(find.text('全部评论'), findsOneWidget);
      expect(find.text('友善写评论...'), findsOneWidget);
    });

    testWidgets('PostDetailView displays details, allows liking and submitting comment',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final currentUser = MockData.users.first;
      final authRepo = MockAuthRepository(initialUser: currentUser);
      final authVm = AuthViewModel(authRepository: authRepo);
      final feedRepo = MockFeedRepository();
      final feedVm = FeedViewModel(feedRepository: feedRepo);

      final testPost = MockData.initialPosts.first;
      feedVm.loadPosts();
      feedVm.loadComments(testPost.id);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider.value(value: feedVm),
            ChangeNotifierProvider(create: (_) => ThemeViewModel()),
          ],
          child: MaterialApp(
            home: PostDetailView(post: testPost),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      // 验证标题与作者部门
      expect(find.text('动态详情'), findsOneWidget);
      expect(find.text(testPost.authorName), findsOneWidget);
      expect(find.text(testPost.department), findsOneWidget);
      expect(find.text(testPost.content), findsOneWidget);

      // 验证点赞功能：点击点赞按钮
      final initialLikes = testPost.likeCount;
      final likeIcon = find.byIcon(
        testPost.isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
      );
      expect(likeIcon, findsOneWidget);

      await tester.tap(likeIcon);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 100));

      // 验证点赞数更新
      final updatedPost = feedVm.posts.firstWhere((p) => p.id == testPost.id);
      expect(updatedPost.likeCount, equals(testPost.isLiked ? initialLikes - 1 : initialLikes + 1));

      // 验证评论发布功能
      final commentInput = find.byType(TextField);
      expect(commentInput, findsOneWidget);

      await tester.enterText(commentInput, '支持优秀的工程架构落地！');
      await tester.pump();

      // 点击发送按钮
      final sendBtn = find.byIcon(Icons.send_rounded);
      expect(sendBtn, findsOneWidget);
      await tester.tap(sendBtn);

      // 前进时钟等待网络模拟完成与 SnackBar 消失
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(seconds: 2));

      // 验证新评论出现在评论流中
      expect(find.text('支持优秀的工程架构落地！'), findsOneWidget);
      expect(feedVm.posts.firstWhere((p) => p.id == testPost.id).commentCount,
          equals(testPost.commentCount + 1));
    });

    testWidgets('Empty comment cannot be submitted and button remains disabled',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final authRepo = MockAuthRepository(initialUser: MockData.users.first);
      final authVm = AuthViewModel(authRepository: authRepo);
      final feedRepo = MockFeedRepository();
      final feedVm = FeedViewModel(feedRepository: feedRepo);

      final testPost = MockData.initialPosts.first;
      feedVm.loadPosts();
      feedVm.loadComments(testPost.id);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider.value(value: feedVm),
            ChangeNotifierProvider(create: (_) => ThemeViewModel()),
          ],
          child: MaterialApp(
            home: PostDetailView(post: testPost),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      final sendBtnFinder = find.byIcon(Icons.send_rounded);
      expect(sendBtnFinder, findsOneWidget);
      final iconButton = tester.widget<IconButton>(
        find.ancestor(of: sendBtnFinder, matching: find.byType(IconButton)),
      );
      expect(iconButton.onPressed, isNull);
    });

    testWidgets('Tapping post card in StudentPostsDrilldownView navigates to PostDetailView',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final teacher = MockData.users.firstWhere((u) => u.role.name == 'teacher');
      final authRepo = MockAuthRepository(initialUser: teacher);
      final authVm = AuthViewModel(authRepository: authRepo);
      final feedRepo = MockFeedRepository();
      final feedVm = FeedViewModel(feedRepository: feedRepo);
      final statsRepo = MockStatsRepository();
      final statsVm = StatsViewModel(statsRepository: statsRepo);

      final student = MockData.initialMonthlyStats.first;

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider.value(value: feedVm),
            ChangeNotifierProvider.value(value: statsVm),
          ],
          child: MaterialApp(
            home: StudentPostsDrilldownView(student: student),
          ),
        ),
      );

      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('${student.userName} 的发帖明细'), findsOneWidget);
      final firstPostContent = statsVm.drillDownPosts.first.content;
      expect(find.text(firstPostContent), findsOneWidget);

      await tester.tap(find.text(firstPostContent));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('动态详情'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(PostDetailView),
          matching: find.text(firstPostContent),
        ),
        findsOneWidget,
      );
    });
  });
}
