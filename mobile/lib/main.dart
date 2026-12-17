import 'package:flutter/material.dart';
import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/core/storage/app_preferences.dart';
import 'package:icephone_mobile/core/storage/local_chat_db.dart';
import 'package:icephone_mobile/core/theme/app_theme.dart';
import 'package:icephone_mobile/data/mock/mock_auth_repository.dart';
import 'package:icephone_mobile/data/mock/mock_chat_repository.dart';
import 'package:icephone_mobile/data/mock/mock_feed_repository.dart';
import 'package:icephone_mobile/data/mock/mock_member_repository.dart';
import 'package:icephone_mobile/data/mock/mock_stats_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_auth_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_chat_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_feed_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_member_repository.dart';
import 'package:icephone_mobile/data/repositories/http/http_stats_repository.dart';
import 'package:icephone_mobile/data/repositories/auth_repository.dart';
import 'package:icephone_mobile/data/repositories/chat_repository.dart';
import 'package:icephone_mobile/data/repositories/feed_repository.dart';
import 'package:icephone_mobile/data/repositories/member_repository.dart';
import 'package:icephone_mobile/data/repositories/stats_repository.dart';
import 'package:icephone_mobile/viewmodels/auth_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/chat_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/feed_viewmodel.dart';
import 'package:icephone_mobile/viewmodels/stats_viewmodel.dart';
import 'package:icephone_mobile/views/auth/login_view.dart';
import 'package:icephone_mobile/views/main_shell_view.dart';
import 'package:provider/provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final preferences = await AppPreferences.init();
  await preferences.discardLegacyTokens();
  await LocalChatDb.instance.init();
  await ApiClient.instance.restoreSession();
  if (ApiClient.instance.token == null) {
    await preferences.clearCurrentUser();
  }
  runApp(const IcePhoneApp());
}

class IcePhoneApp extends StatelessWidget {
  final IAuthRepository? authRepository;
  final IChatRepository? chatRepository;
  final IFeedRepository? feedRepository;
  final IStatsRepository? statsRepository;
  final IMemberRepository? memberRepository;
  final bool isMock;

  const IcePhoneApp({
    super.key,
    this.authRepository,
    this.chatRepository,
    this.feedRepository,
    this.statsRepository,
    this.memberRepository,
    this.isMock = false,
  });

  @override
  Widget build(BuildContext context) {
    final effectiveAuthRepo = authRepository ??
        (isMock ? MockAuthRepository() : HttpAuthRepository());
    final effectiveChatRepo = chatRepository ??
        (isMock ? MockChatRepository() : HttpChatRepository());
    final effectiveFeedRepo = feedRepository ??
        (isMock ? MockFeedRepository() : HttpFeedRepository());
    final effectiveStatsRepo = statsRepository ??
        (isMock ? MockStatsRepository() : HttpStatsRepository());
    final effectiveMemberRepo = memberRepository ??
        (isMock ? MockMemberRepository() : HttpMemberRepository());

    return MultiProvider(
      providers: [
        Provider<IMemberRepository>.value(value: effectiveMemberRepo),
        ChangeNotifierProvider(
          create: (_) => AuthViewModel(authRepository: effectiveAuthRepo),
        ),
        ChangeNotifierProxyProvider<AuthViewModel, ChatViewModel>(
          create: (_) => ChatViewModel(chatRepository: effectiveChatRepo),
          update: (_, authVm, chatVm) {
            final vm = chatVm ?? ChatViewModel(chatRepository: effectiveChatRepo);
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
      child: MaterialApp(
        title: 'IcePhone - WeRun Studio',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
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
    );
  }
}
