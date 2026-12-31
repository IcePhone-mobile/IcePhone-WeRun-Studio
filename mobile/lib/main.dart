import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/core/notifications/chat_notification_service.dart';
import 'package:icephone_mobile/core/storage/app_preferences.dart';
import 'package:icephone_mobile/core/storage/local_chat_db.dart';
import 'package:icephone_mobile/core/theme/app_theme.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/mock/mock_chat_repository.dart';
import 'package:icephone_mobile/data/mock/mock_feed_repository.dart';
import 'package:icephone_mobile/data/mock/mock_meeting_repository.dart';
import 'package:icephone_mobile/data/mock/mock_member_repository.dart';
import 'package:icephone_mobile/data/mock/mock_notification_repository.dart';
import 'package:icephone_mobile/data/mock/mock_stats_repository.dart';
import 'package:icephone_mobile/data/mock/mock_task_repository.dart';
import 'package:icephone_mobile/data/mock/mock_timetable_repository.dart';
import 'package:icephone_mobile/data/mock/mock_todo_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_auth_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_chat_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_feed_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_meeting_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_member_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_notification_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_stats_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_task_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_timetable_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_todo_repository.dart';
import 'package:icephone_mobile/data/repositories/auth_repository.dart';
import 'package:icephone_mobile/data/repositories/chat_repository.dart';
import 'package:icephone_mobile/data/repositories/feed_repository.dart';
import 'package:icephone_mobile/data/repositories/member_repository.dart';
import 'package:icephone_mobile/data/repositories/meeting_repository.dart';
import 'package:icephone_mobile/data/repositories/notification_repository.dart';
import 'package:icephone_mobile/data/repositories/stats_repository.dart';
import 'package:icephone_mobile/data/repositories/task_repository.dart';
import 'package:icephone_mobile/data/repositories/timetable_repository.dart';
import 'package:icephone_mobile/data/repositories/todo_repository.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/feed_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/notification_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/stats_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/theme_viewmodel.dart';
import 'package:icephone_mobile/views/auth/login_view.dart';
import 'package:icephone_mobile/views/main_shell_view.dart';
import 'package:provider/provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await AppPreferences.init();
  await preferences.discardLegacyTokens();
  await LocalChatDb.instance.init();
  // 初始化系统通知通道（权限在登录进入主界面后再申请，避免首次启动即打扰）
  await LocalChatNotificationService.instance.initialize();
  await ApiClient.instance.restoreSession();
  if (ApiClient.instance.token == null) {
    await preferences.clearCurrentUser();
  }
  final initialThemeMode = await ThemeViewModel.loadSavedMode();
  // 允许通过 --dart-define=USE_MOCK=true 以离线 Mock 数据启动（无需后端）
  const useMock = bool.fromEnvironment('USE_MOCK');
  runApp(IcePhoneApp(initialThemeMode: initialThemeMode, isMock: useMock));
}

class IcePhoneApp extends StatelessWidget {
  final IAuthRepository? authRepository;
  final IChatRepository? chatRepository;
  final IFeedRepository? feedRepository;
  final IStatsRepository? statsRepository;
  final IMemberRepository? memberRepository;
  final ITaskRepository? taskRepository;
  final IMeetingRepository? meetingRepository;
  final INotificationRepository? notificationRepository;
  final ITodoRepository? todoRepository;
  final ITimetableRepository? timetableRepository;
  final bool isMock;
  final ThemeMode initialThemeMode;

  const IcePhoneApp({
    super.key,
    this.authRepository,
    this.chatRepository,
    this.feedRepository,
    this.statsRepository,
    this.memberRepository,
    this.taskRepository,
    this.meetingRepository,
    this.notificationRepository,
    this.todoRepository,
    this.timetableRepository,
    this.isMock = false,
    this.initialThemeMode = ThemeMode.system,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveAuthRepo =
        authRepository ??
        (isMock ? MockAuthRepository() : HttpAuthRepository());
    final effectiveChatRepo =
        chatRepository ??
        (isMock ? MockChatRepository() : HttpChatRepository());
    final effectiveFeedRepo =
        feedRepository ??
        (isMock ? MockFeedRepository() : HttpFeedRepository());
    final effectiveStatsRepo =
        statsRepository ??
        (isMock ? MockStatsRepository() : HttpStatsRepository());
    final effectiveMemberRepo =
        memberRepository ??
        (isMock ? MockMemberRepository() : HttpMemberRepository());
    final effectiveTaskRepo =
        taskRepository ??
        (isMock ? MockTaskRepository() : HttpTaskRepository());
    final effectiveMeetingRepo = meetingRepository ??
        (isMock ? MockMeetingRepository() : HttpMeetingRepository());
    final effectiveNotificationRepo = notificationRepository ??
        (isMock ? MockNotificationRepository() : HttpNotificationRepository());
    final effectiveTodoRepo =
        todoRepository ??
        (isMock ? MockTodoRepository() : HttpTodoRepository());
    final effectiveTimetableRepo =
        timetableRepository ??
        (isMock ? MockTimetableRepository() : HttpTimetableRepository());

    return MultiProvider(
      providers: [
        Provider<IMemberRepository>.value(value: effectiveMemberRepo),
        Provider<ITaskRepository>.value(value: effectiveTaskRepo),
        Provider<IMeetingRepository>.value(value: effectiveMeetingRepo),
        Provider<ITodoRepository>.value(value: effectiveTodoRepo),
        Provider<ITimetableRepository>.value(value: effectiveTimetableRepo),
        ChangeNotifierProvider(
          create: (_) =>
              NotificationViewModel(repository: effectiveNotificationRepo),
        ),
        ChangeNotifierProvider(
          create: (_) => ThemeViewModel(initialMode: initialThemeMode),
        ),
        ChangeNotifierProvider(
          create: (_) => AuthViewModel(authRepository: effectiveAuthRepo),
        ),
        ChangeNotifierProxyProvider<AuthViewModel, ChatViewModel>(
          create: (_) => ChatViewModel(chatRepository: effectiveChatRepo),
          update: (_, authVm, chatVm) {
            final vm =
                chatVm ?? ChatViewModel(chatRepository: effectiveChatRepo);
            final currentUid = authVm.currentUser?.id;
            if (currentUid == null ||
                (vm.syncedUserId != null && vm.syncedUserId != currentUid)) {
              vm.clearSession(notify: false);
              if (effectiveChatRepo is HttpChatRepository) {
                effectiveChatRepo.closeRealtimeConnection();
              }
            }
            return vm;
          },
        ),
        ChangeNotifierProvider(
          create: (_) => FeedViewModel(feedRepository: effectiveFeedRepo),
        ),
        ChangeNotifierProvider(
          create: (_) => StatsViewModel(statsRepository: effectiveStatsRepo),
        ),
      ],
      child: Consumer<ThemeViewModel>(
        builder: (context, themeVm, _) => MaterialApp(
          title: 'IcePhone - WeRun Studio',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.lightTheme,
          darkTheme: AppTheme.darkTheme,
          themeMode: themeVm.themeMode,
          // 页面均为自定义顶栏且无 AppBar，需手动让状态栏图标跟随明暗主题
          builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
            value: Theme.of(context).brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark,
            child: child ?? const SizedBox.shrink(),
          ),
          home: Consumer<AuthViewModel>(
            builder: (context, authVm, _) {
              if (authVm.currentUser != null) {
                return const MainShellView();
              }
              if (authVm.isInitializing) {
                return const Scaffold(
                  body: Center(child: CircularProgressIndicator()),
                );
              }
              return const LoginView();
            },
          ),
        ),
      ),
    );
  }
}
