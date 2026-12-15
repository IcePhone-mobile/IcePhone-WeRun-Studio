import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icephone_mobile/core/storage/app_preferences.dart';
import 'package:icephone_mobile/core/storage/session_token_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'token pair and pending marker use one secure entry and can be removed',
    () async {
      FlutterSecureStorage.setMockInitialValues({});
      const store = SecureSessionTokenStore();
      await store.write(
        const SessionTokens('access', 'refresh', refreshPending: true),
      );
      final tokens = await store.read();
      expect(tokens?.access, 'access');
      expect(tokens?.refresh, 'refresh');
      expect(tokens?.refreshPending, isTrue);
      await store.clear();
      expect(await store.read(), isNull);
    },
  );

  test('startup cleanup discards incompatible plaintext tokens but preserves preferences', () async {
    SharedPreferences.setMockInitialValues({
      'auth_token': 'legacy',
      'auth_access_token': 'old_access',
      'auth_refresh_token': 'old_refresh',
      'last_login_phone': 'demo',
    });
    final preferences = await AppPreferences.init();
    await preferences.discardLegacyTokens();
    final raw = await SharedPreferences.getInstance();
    expect(raw.getKeys(), {'last_login_phone'});
    expect(preferences.getLastPhone(), 'demo');
  });
}
