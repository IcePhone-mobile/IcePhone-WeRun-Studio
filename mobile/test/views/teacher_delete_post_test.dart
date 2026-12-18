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
import 'package:provider/provider.dart';

void main() {
  group('Teacher Post Deletion Permissions & Flow Tests', () {
    testWidgets('Student does NOT have delete post button in FeedListView', (tester) async {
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
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      // 学生视角下不应有删除动态按钮
      expect(find.byTooltip('删除动态'), findsNothing);
    });

    testWidgets('Teacher HAS delete button in FeedListView and can delete post with confirmation', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // 教师用户（周明辉）
      final teacherUser = MockData.users.firstWhere((u) => u.id == 'u_teacher_1');
      final authRepo = MockAuthRepository(initialUser: teacherUser);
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
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      final initialCount = feedVm.posts.length;
      expect(initialCount, greaterThan(0));

      // 教师视角下应展示删除动态按钮
      final deleteButtons = find.byTooltip('删除动态');
      expect(deleteButtons, findsWidgets);

      // 点击第一个帖子的删除按钮
      await tester.tap(deleteButtons.first);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      // 验证二次确认弹窗
      expect(find.text('删除动态确认'), findsOneWidget);
      expect(find.text('确认删除'), findsOneWidget);

      // 点击确认删除
      await tester.tap(find.text('确认删除'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      // 验证帖子数减少
      expect(feedVm.posts.length, equals(initialCount - 1));
      expect(find.text('动态已成功删除'), findsOneWidget);
    });

    testWidgets('Teacher HAS delete button in PostDetailView and pops on confirmation', (tester) async {
      tester.view.physicalSize = const Size(1080, 1920);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final teacherUser = MockData.users.firstWhere((u) => u.id == 'u_teacher_1');
      final authRepo = MockAuthRepository(initialUser: teacherUser);
      final authVm = AuthViewModel(authRepository: authRepo);
      final feedRepo = MockFeedRepository();
      final feedVm = FeedViewModel(feedRepository: feedRepo);

      final targetPost = MockData.initialPosts.first;
      feedVm.loadPosts();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: authVm),
            ChangeNotifierProvider.value(value: feedVm),
            ChangeNotifierProvider(create: (_) => ThemeViewModel()),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (ctx) => Scaffold(
                body: ElevatedButton(
                  onPressed: () => Navigator.push(
                    ctx,
                    MaterialPageRoute(
                      builder: (_) => PostDetailView(post: targetPost),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));

      // 打开详情页
      await tester.tap(find.text('open'));
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pump(const Duration(milliseconds: 300));

      // 验证 AppBar 中有删除按钮
      final deleteButton = find.byTooltip('删除动态');
      expect(deleteButton, findsOneWidget);

      // 点击删除并确认
      await tester.tap(deleteButton);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('删除动态确认'), findsOneWidget);

      await tester.tap(find.text('确认删除'));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pump(const Duration(milliseconds: 400));

      // 验证 PostDetailView 已被 pop 回退 (回到原有页面)
      expect(find.byType(PostDetailView), findsNothing);
      expect(find.text('open'), findsOneWidget);
    });

    test('StatsViewModel deleteDrillDownPost removes post and updates stats', () async {
      final statsRepo = MockStatsRepository();
      final statsVm = StatsViewModel(statsRepository: statsRepo, initialMonth: '2026-10');

      await statsVm.loadStats();
      final initialStats = statsVm.monthlyStats;
      final studentWithPosts = initialStats.firstWhere((s) => s.postCount > 0);
      final prevPostCount = studentWithPosts.postCount;

      await statsVm.openDrillDown(studentWithPosts);
      expect(statsVm.drillDownPosts, isNotEmpty);
      final postIdToDelete = statsVm.drillDownPosts.first.id;

      final success = await statsVm.deleteDrillDownPost(postIdToDelete);
      expect(success, isTrue);
      expect(statsVm.drillDownPosts.any((p) => p.id == postIdToDelete), isFalse);
      expect(statsVm.drillDownStudent?.postCount, equals(prevPostCount - 1));
    });
  });
}
