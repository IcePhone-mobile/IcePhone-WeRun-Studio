import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/storage/app_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AppPreferences Dual-Token Persistence Tests', () {
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      await AppPreferences.init();
    });

    test('saveTokens persists both access and refresh tokens correctly', () async {
      final prefs = AppPreferences.instance;
      await prefs.saveTokens(
        accessToken: 'access_token_123',
        refreshToken: 'refresh_token_456',
      );

      expect(prefs.getAccessToken(), 'access_token_123');
      expect(prefs.getRefreshToken(), 'refresh_token_456');
      expect(prefs.getToken(), 'access_token_123'); // backward-compatible
    });

    test('clearTokens removes both tokens and legacy key', () async {
      final prefs = AppPreferences.instance;
      await prefs.saveTokens(
        accessToken: 'access_token_123',
        refreshToken: 'refresh_token_456',
      );

      await prefs.clearTokens();
      expect(prefs.getAccessToken(), isNull);
      expect(prefs.getRefreshToken(), isNull);
      expect(prefs.getToken(), isNull);
    });

    test('saveAccessToken updates access token individually', () async {
      final prefs = AppPreferences.instance;
      await prefs.saveTokens(
        accessToken: 'access_old',
        refreshToken: 'refresh_keep',
      );

      await prefs.saveAccessToken('access_new');
      expect(prefs.getAccessToken(), 'access_new');
      expect(prefs.getRefreshToken(), 'refresh_keep');
    });
  });
}
