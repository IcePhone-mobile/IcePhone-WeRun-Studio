import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:icephone_mobile/core/network/api_exception.dart';
import 'package:icephone_mobile/core/storage/session_token_store.dart';

class ApiClient {
  static final ApiClient instance = ApiClient();

  ApiClient({http.Client? httpClient, SessionTokenStore? tokenStore})
    : _http = httpClient ?? http.Client(),
      _store = tokenStore ?? const SecureSessionTokenStore();

  final http.Client _http;
  final SessionTokenStore _store;
  String _baseUrl = _resolveDefaultBaseUrl();
  SessionTokens? _tokens;
  int _generation = 0;
  Future<void> _writes = Future.value();
  Future<void>? _refresh;
  VoidCallback? onAuthExpired;

  String get baseUrl => _baseUrl;
  String? get token => _tokens?.access;
  int get sessionGeneration => _generation;

  static const _changed = ApiException(409, '登录会话已切换');
  static const _expired = ApiException(401, '登录凭证已失效，请重新登录');
  static const _uncertain = ApiException(503, '暂时无法确认登录续期结果；如持续失败，请退出后重新登录');
  static const _storageError = ApiException(500, '无法更新设备上的安全登录凭证');
  static const _authTimeout = Duration(seconds: 8);
  static const _apiTimeout = Duration(seconds: 15);

  void setBaseUrl(String url) {
    _baseUrl = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  Future<void> restoreSession() async {
    try {
      _tokens = await _store.read();
    } catch (_) {
      // Never fall back to plaintext credentials if platform storage fails.
      _tokens = null;
    }
  }

  Future<void> startSession(
    SessionTokens tokens,
    int expectedGeneration,
  ) async {
    _checkGeneration(expectedGeneration);
    final generation = ++_generation;
    _tokens = null;
    _refresh = null;
    await _persist(() => _store.write(tokens));
    _checkGeneration(generation);
    _tokens = tokens;
  }

  Future<void> clearLocalSession() => _detachSession();

  Future<void> logout() async {
    final tokens = _tokens;
    final clear = _detachSession();
    final remote = tokens == null
        ? Future<void>.value()
        : _revoke(tokens.refresh);
    await Future.wait([clear, remote]);
  }

  Future<void> _revoke(String refresh) async {
    try {
      await _sendRequestWithRetry(
        'POST',
        '/api/auth/logout',
        body: {'refreshToken': refresh},
      );
    } catch (_) {
      throw const ApiException(503, '已退出此设备，但未能确认服务端撤销会话');
    }
  }

  Future<void> _detachSession() {
    ++_generation;
    _tokens = null;
    _refresh = null;
    return _persist(_store.clear);
  }

  Future<void> _persist(Future<void> Function() operation) {
    final next = _writes.then((_) async {
      try {
        await operation();
      } catch (_) {
        throw _storageError;
      }
    });
    _writes = next.then<void>((_) {}, onError: (Object _) {});
    return next;
  }

  void _checkGeneration(int generation) {
    if (generation != _generation) throw _changed;
  }

  /// 将相对路径 URL（如 /uploads/xxx.png）转换为当前宿主平台的绝对静态资源访问地址
  String resolveStaticUrl(String? path) {
    if (path == null || path.trim().isEmpty) return '';
    final trimmed = path.trim();
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    final cleanPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$_baseUrl$cleanPath';
  }

  /// 默认本地开发自适应服务地址 (支持 --dart-define=API_URL 灵活覆盖线上/真机联调地址)
  static String _resolveDefaultBaseUrl() {
    const customUrl = String.fromEnvironment('API_URL');
    if (customUrl.isNotEmpty) {
      return customUrl.endsWith('/')
          ? customUrl.substring(0, customUrl.length - 1)
          : customUrl;
    }
    if (kIsWeb) return 'http://localhost:8088';
    if (Platform.isAndroid) return 'http://10.0.2.2:8088';
    return 'http://localhost:8088';
  }

  Map<String, String> _buildHeaders(
    String? access, [
    Map<String, String>? extraHeaders,
  ]) {
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
      'Accept': 'application/json',
    };
    if (extraHeaders != null) headers.addAll(extraHeaders);
    if (access != null) headers['Authorization'] = 'Bearer $access';
    return headers;
  }

  Uri _buildUri(String path, [Map<String, dynamic>? queryParams]) {
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final fullUrl = '$_baseUrl$cleanPath';
    if (queryParams == null || queryParams.isEmpty) {
      return Uri.parse(fullUrl);
    }
    final stringParams = queryParams.map((k, v) => MapEntry(k, v.toString()));
    return Uri.parse(fullUrl).replace(queryParameters: stringParams);
  }

  bool _isPublic(String path) => const {
    '/api/auth/login',
    '/api/auth/register',
    '/api/auth/refresh',
    '/api/auth/logout',
  }.contains(path);

  Future<dynamic> _sendRequestWithRetry(
    String method,
    String path, {
    dynamic body,
    Map<String, dynamic>? queryParams,
    Map<String, String>? extraHeaders,
  }) {
    Future<dynamic> send(String? access) async {
      final request = http.Request(method, _buildUri(path, queryParams));
      request.headers.addAll(_buildHeaders(access, extraHeaders));
      if (body != null) request.body = jsonEncode(body);
      final response = _send(request);
      return _handleResponse(
        await response.timeout(
          _isPublic(path) ? _authTimeout : _apiTimeout,
          onTimeout: () => throw const ApiException(503, '请求超时，请检查网络后重试'),
        ),
      );
    }

    return _isPublic(path) ? send(null) : _withSession(send);
  }

  Future<T> _withSession<T>(Future<T> Function(String access) send) async {
    final generation = _generation;
    await _refresh;
    _checkGeneration(generation);
    final sent = _tokens;
    if (sent == null) throw _expired;

    Future<T> run(String access) async {
      final result = await send(access);
      _checkGeneration(generation);
      return result;
    }

    try {
      return await run(sent.access);
    } on ApiException catch (e) {
      _checkGeneration(generation);
      if (e.code != 401) rethrow;
      await (_refresh ??
          (identical(_tokens, sent) ? _refreshOnce(sent, generation) : null));
      _checkGeneration(generation);
      final next = _tokens;
      if (next == null || next.refreshPending) throw _uncertain;
      try {
        return await run(next.access);
      } on ApiException catch (e) {
        if (e.code == 401 &&
            generation == _generation &&
            identical(next, _tokens)) {
          await _expire(generation);
        }
        rethrow;
      }
    }
  }

  Future<void> _refreshOnce(SessionTokens sent, int generation) {
    final operation = _rotate(sent, generation);
    _refresh = operation;
    return operation.whenComplete(() {
      if (identical(_refresh, operation)) _refresh = null;
    });
  }

  Future<void> _rotate(SessionTokens sent, int generation) async {
    if (sent.refreshPending) throw _uncertain;
    final pending = SessionTokens(
      sent.access,
      sent.refresh,
      refreshPending: true,
    );
    // Persist before sending, so restarting after a lost reply still cannot replay the token.
    await _persist(() => _store.write(pending));
    _checkGeneration(generation);
    _tokens = pending;

    Object? data;
    try {
      data = await _sendRequestWithRetry(
        'POST',
        '/api/auth/refresh',
        body: {'refreshToken': sent.refresh},
      );
    } on ApiException catch (e) {
      _checkGeneration(generation);
      if (e.code == 401) await _expire(generation);
      throw _uncertain;
    }
    _checkGeneration(generation);
    final SessionTokens rotated;
    try {
      rotated = SessionTokens.fromResponse(data);
    } on FormatException {
      throw _uncertain;
    }
    await _persist(() => _store.write(rotated));
    _checkGeneration(generation);
    _tokens = rotated;
  }

  Future<Never> _expire(int generation) async {
    _checkGeneration(generation);
    final clearing = _detachSession();
    final detachedGeneration = _generation;
    try {
      await clearing;
    } finally {
      if (detachedGeneration == _generation) onAuthExpired?.call();
    }
    throw _expired;
  }

  Future<http.Response> _send(http.BaseRequest request) async {
    try {
      return await http.Response.fromStream(await _http.send(request));
    } catch (_) {
      throw const ApiException(503, '无法连接到服务器，请检查网络');
    }
  }

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParams,
    Map<String, String>? extraHeaders,
  }) {
    return _sendRequestWithRetry(
      'GET',
      path,
      queryParams: queryParams,
      extraHeaders: extraHeaders,
    );
  }

  Future<dynamic> post(
    String path, {
    dynamic body,
    Map<String, String>? extraHeaders,
  }) {
    return _sendRequestWithRetry(
      'POST',
      path,
      body: body,
      extraHeaders: extraHeaders,
    );
  }

  Future<dynamic> put(
    String path, {
    dynamic body,
    Map<String, String>? extraHeaders,
  }) {
    return _sendRequestWithRetry(
      'PUT',
      path,
      body: body,
      extraHeaders: extraHeaders,
    );
  }

  Future<dynamic> delete(
    String path, {
    Map<String, dynamic>? queryParams,
    Map<String, String>? extraHeaders,
  }) {
    return _sendRequestWithRetry(
      'DELETE',
      path,
      queryParams: queryParams,
      extraHeaders: extraHeaders,
    );
  }

  Future<Map<String, dynamic>> uploadMultipartFile(
    String path,
    String filePath, {
    String fieldName = 'file',
    String? customFileName,
    Map<String, String>? fields,
  }) {
    return _withSession((access) async {
      final request = http.MultipartRequest('POST', _buildUri(path));
      request.headers['Authorization'] = 'Bearer $access';
      request.headers['Accept'] = 'application/json';
      if (fields != null) request.fields.addAll(fields);
      try {
        request.files.add(
          await http.MultipartFile.fromPath(
            fieldName,
            filePath,
            filename: customFileName,
          ),
        );
      } on FileSystemException {
        throw const ApiException(400, '无法读取待上传的文件');
      }
      final data = _handleResponse(await _send(request));
      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    });
  }

  Future<Map<String, dynamic>> uploadMultipartBytes(
    String path,
    Uint8List bytes, {
    String fieldName = 'file',
    required String filename,
    Map<String, String>? fields,
  }) {
    return _withSession((access) async {
      final request = http.MultipartRequest('POST', _buildUri(path));
      request.headers['Authorization'] = 'Bearer $access';
      request.headers['Accept'] = 'application/json';
      if (fields != null) request.fields.addAll(fields);
      request.files.add(
        http.MultipartFile.fromBytes(fieldName, bytes, filename: filename),
      );
      final data = _handleResponse(await _send(request));
      return data is Map<String, dynamic> ? data : <String, dynamic>{};
    });
  }

  Future<Uint8List> getBytes(String path) {
    return _withSession((access) async {
      final request = http.Request('GET', _buildUri(path));
      request.headers['Authorization'] = 'Bearer $access';
      final response = await _send(request).timeout(
        _apiTimeout,
        onTimeout: () => throw const ApiException(503, '请求超时，请检查网络后重试'),
      );
      if (response.statusCode == 401) throw _expired;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw ApiException(response.statusCode, '下载失败，请稍后重试');
      }
      return response.bodyBytes;
    });
  }

  dynamic _handleResponse(http.Response response) {
    final status = response.statusCode;
    if (status == 401) throw _expired;
    if (status >= 500) throw const ApiException(503, '服务器暂不可用，请稍后再试');
    Object? decoded;
    try {
      decoded = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const ApiException(502, '服务器响应格式无效');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const ApiException(502, '服务器响应格式无效');
    }
    final code = decoded['code'] is int ? decoded['code'] as int : status;
    if (code != 200 || status < 200 || status >= 300) {
      throw ApiException(
        code == 200 ? status : code,
        decoded['message'] is String ? decoded['message'] as String : '操作失败',
      );
    }
    return decoded['data'];
  }
}
