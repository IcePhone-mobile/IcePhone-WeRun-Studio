import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:icephone_mobile/core/network/api_client.dart';
import 'package:icephone_mobile/core/network/api_exception.dart';
import 'package:icephone_mobile/core/storage/session_token_store.dart';
import 'package:icephone_mobile/data/repositories/http/http_auth_repository.dart';

void main() {
  late MemoryStore store;
  const first = SessionTokens('access-a', 'refresh-a');
  const second = SessionTokens('access-b', 'refresh-b');
  final next = {'accessToken': second.access, 'refreshToken': second.refresh};
  setUp(() => store = MemoryStore(first));

  Future<ApiClient> client(
    Future<http.Response> Function(http.Request) handler,
  ) async {
    final api = ApiClient(httpClient: MockClient(handler), tokenStore: store);
    await api.restoreSession();
    return api;
  }

  test('late concurrent 401 reuses new access token without refreshing a second time', () async {
    final late = Completer<http.Response>();
    final received = Completer<void>();
    var refreshes = 0;
    final api = await client((request) async {
      if (request.url.path == '/api/auth/refresh') {
        refreshes++;
        expect(request.headers['authorization'], isNull);
        expect(jsonDecode(request.body), {'refreshToken': first.refresh});
        return response(200, next);
      }
      if (request.headers['authorization'] == 'Bearer ${first.access}') {
        if (request.url.path == '/late') {
          received.complete();
          return late.future;
        }
        return response(401);
      }
      expect(request.headers['authorization'], 'Bearer ${second.access}');
      return response(200, 'ok');
    });
    final waiting = api.get('/late');
    await received.future;
    expect(await api.get('/fast'), 'ok');
    late.complete(response(401));
    expect(await waiting, 'ok');
    expect(refreshes, 1);
    expect(store.tokens?.refresh, second.refresh);
  });

  test(
    'explicit refresh rejection clears credentials before expiry notification',
    () async {
      final api = await client((_) async => response(401));
      var notified = false;
      api.onAuthExpired = () {
        expect(store.tokens, isNull);
        notified = true;
      };
      await expectLater(api.get('/api/user/me'), throwsCode(401));
      expect(notified, isTrue);
      expect(api.token, isNull);
    },
  );

  test(
    '5xx refresh keeps local session but prevents replay after restart',
    () async {
      var refreshes = 0;
      Future<http.Response> handler(http.Request request) async {
        if (request.url.path == '/api/auth/refresh') {
          refreshes++;
          return http.Response('', 503);
        }
        return response(401);
      }

      final api = await client(handler);
      api.onAuthExpired = () =>
          fail('Temporary failure must not clear the local session');
      await expectLater(api.get('/api/user/me'), throwsCode(503));
      expect(store.tokens?.refreshPending, isTrue);
      final reopened = await client(handler);
      await expectLater(reopened.get('/api/user/me'), throwsCode(503));
      expect(refreshes, 1);
      expect(reopened.token, first.access);
    },
  );

  test(
    'logout sends refresh token and an old refresh cannot overwrite new login',
    () async {
      final inFlight = Completer<http.Response>();
      final sent = Completer<void>();
      final api = await client((request) async {
        if (request.url.path == '/api/auth/refresh') {
          sent.complete();
          return inFlight.future;
        }
        if (request.url.path == '/api/auth/logout') {
          expect(jsonDecode(request.body), {'refreshToken': first.refresh});
          expect(request.headers['authorization'], isNull);
          return response(200);
        }
        return response(401);
      });
      final stale = expectLater(api.get('/api/user/me'), throwsCode(409));
      await sent.future;
      await api.logout();
      expect(store.tokens, isNull);
      const newLogin = SessionTokens('new-access', 'new-refresh');
      await api.startSession(newLogin, api.sessionGeneration);
      inFlight.complete(response(200, next));
      await stale;
      expect(store.tokens, same(newLogin));
      expect(api.token, newLogin.access);
    },
  );

  test('password change retains session on wrong current password and clears on success', () async {
    var accepted = false;
    final api = await client((request) async {
      expect(request.method, 'PUT');
      expect(request.url.path, '/api/user/password');
      expect(request.headers['authorization'], 'Bearer ${first.access}');
      expect(jsonDecode(request.body), {
        'currentPassword': 'test-current',
        'newPassword': 'test-replacement',
      });
      return response(accepted ? 200 : 400);
    });
    final repo = HttpAuthRepository(apiClient: api);
    Future<bool> change() => repo.changePassword(
      currentPassword: 'test-current',
      newPassword: 'test-replacement',
    );
    await expectLater(change(), throwsCode(400));
    expect(store.tokens, same(first));
    accepted = true;
    expect(await change(), isTrue);
    expect(store.tokens, isNull);
    expect(api.token, isNull);
  });

  test(
    'offline logout still clears local session and reports remote outcome',
    () async {
      final api = await client(
        (_) async => throw http.ClientException('offline'),
      );
      await expectLater(api.logout(), throwsCode(503));
      expect(api.token, isNull);
      expect(store.tokens, isNull);
    },
  );
}

Matcher throwsCode(int code) =>
    throwsA(isA<ApiException>().having((e) => e.code, 'code', code));

http.Response response(int code, [Object? data]) =>
    http.Response(jsonEncode({'code': code, 'data': data}), 200);

class MemoryStore implements SessionTokenStore {
  MemoryStore(this.tokens);
  SessionTokens? tokens;

  @override
  Future<void> clear() async => tokens = null;

  @override
  Future<SessionTokens?> read() async => tokens;

  @override
  Future<void> write(SessionTokens value) async => tokens = value;
}
