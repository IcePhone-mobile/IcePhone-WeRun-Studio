import 'dart:convert';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SessionTokens {
  const SessionTokens(this.access, this.refresh, {this.refreshPending = false});

  final String access;
  final String refresh;
  // A lost response may already have consumed this refresh token.
  final bool refreshPending;

  static SessionTokens fromResponse(Object? data) {
    if (data
        case {
          'accessToken': final String access,
          'refreshToken': final String refresh,
        }
        when access.isNotEmpty && refresh.isNotEmpty) {
      return SessionTokens(access, refresh);
    }
    throw const FormatException('认证响应缺少令牌');
  }
}

abstract interface class SessionTokenStore {
  Future<SessionTokens?> read();
  Future<void> write(SessionTokens tokens);
  Future<void> clear();
}

class SecureSessionTokenStore implements SessionTokenStore {
  const SecureSessionTokenStore([
    this._storage = const FlutterSecureStorage(
      iOptions: IOSOptions(
        accessibility: KeychainAccessibility.first_unlock_this_device,
      ),
    ),
  ]);

  static const _key = 'icephone_auth_session';
  final FlutterSecureStorage _storage;

  @override
  Future<SessionTokens?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null) return null;
    final data = jsonDecode(raw);
    final tokens = SessionTokens.fromResponse(data);
    return SessionTokens(
      tokens.access,
      tokens.refresh,
      refreshPending: data['refreshPending'] == true,
    );
  }

  @override
  Future<void> write(SessionTokens tokens) => _storage.write(
    key: _key,
    value: jsonEncode({
      'accessToken': tokens.access,
      'refreshToken': tokens.refresh,
      'refreshPending': tokens.refreshPending,
    }),
  );

  @override
  Future<void> clear() => _storage.delete(key: _key);
}
