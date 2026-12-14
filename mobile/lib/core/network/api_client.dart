import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:icephone_mobile/core/network/api_exception.dart';
import 'package:icephone_mobile/core/storage/app_preferences.dart';

/// 全局 HTTP API 客户端封装
/// 具备：统一 Header 管理、401 自动拦截、双 Token 静默刷新、并发防重互斥锁与请求重放队列机制
class ApiClient {
  static final ApiClient _instance = ApiClient._internal();
  factory ApiClient() => _instance;
  static ApiClient get instance => _instance;

  ApiClient._internal() {
    _baseUrl = _resolveDefaultBaseUrl();
  }

  late String _baseUrl;
  String? _token;

  /// 静默刷新并发互斥锁与挂起状态
  bool _isRefreshing = false;
  Completer<bool>? _refreshCompleter;

  /// 当 Refresh Token 也过期或刷新彻底失败时的全局回调（通知 View 退出登录并跳转）
  VoidCallback? onAuthExpired;

  String get baseUrl => _baseUrl;
  String? get token => _token;
  bool get isRefreshing => _isRefreshing;

  void setBaseUrl(String url) {
    _baseUrl = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  void setToken(String? token) {
    _token = token;
  }

  void clearToken() {
    _token = null;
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

  Map<String, String> _buildHeaders([Map<String, String>? extraHeaders]) {
    final headers = <String, String>{
      'Content-Type': 'application/json; charset=UTF-8',
      'Accept': 'application/json',
    };
    if (_token != null && _token!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_token';
    }
    if (extraHeaders != null) {
      headers.addAll(extraHeaders);
    }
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

  bool _isAuthEndpoint(String path) {
    return path.startsWith('/api/auth/');
  }

  /// 执行底层 HTTP 请求并进行全局异常包装
  Future<http.Response> _executeRaw(
    String method,
    String path, {
    dynamic body,
    Map<String, dynamic>? queryParams,
    Map<String, String>? extraHeaders,
  }) async {
    try {
      final uri = _buildUri(path, queryParams);
      final headers = _buildHeaders(extraHeaders);
      final encodedBody = body != null ? jsonEncode(body) : null;

      switch (method.toUpperCase()) {
        case 'GET':
          return await http.get(uri, headers: headers);
        case 'POST':
          return await http.post(uri, headers: headers, body: encodedBody);
        case 'PUT':
          return await http.put(uri, headers: headers, body: encodedBody);
        case 'DELETE':
          return await http.delete(uri, headers: headers);
        default:
          throw UnsupportedError('不支持的 HTTP 请求方法: $method');
      }
    } on SocketException {
      throw const ApiException(503, '无法连接到后端服务，请确认端口 8088 已启动');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(500, '网络请求异常: $e');
    }
  }

  /// 带有 401 拦截与无感静默刷新重放机制的统一请求入口
  Future<dynamic> _sendRequestWithRetry(
    String method,
    String path, {
    dynamic body,
    Map<String, dynamic>? queryParams,
    Map<String, String>? extraHeaders,
  }) async {
    // 1. 若当前已有其他请求正在触发刷新，且当前非 auth 接口，则先挂起等待新 Token 就绪
    if (_isRefreshing && !_isAuthEndpoint(path)) {
      await _waitForTokenRefresh();
    }

    try {
      final response = await _executeRaw(
        method,
        path,
        body: body,
        queryParams: queryParams,
        extraHeaders: extraHeaders,
      );
      return _handleResponse(response);
    } on ApiException catch (e) {
      // 2. 捕获 401 Unauthorized：且非认证相关端点（防止循环触发刷新死锁）
      if (e.code == 401 && !_isAuthEndpoint(path)) {
        final refreshSuccess = await _trySilentRefresh();
        if (refreshSuccess) {
          // 3. 刷新成功后，使用全新的 Access Token 重新执行原请求 (Replay)
          final retryResponse = await _executeRaw(
            method,
            path,
            body: body,
            queryParams: queryParams,
            extraHeaders: extraHeaders,
          );
          return _handleResponse(retryResponse);
        }
      }
      rethrow;
    }
  }

  /// 挂起等待进行中的 Token 刷新完成
  Future<bool> _waitForTokenRefresh() async {
    if (!_isRefreshing || _refreshCompleter == null) return true;
    try {
      return await _refreshCompleter!.future;
    } catch (_) {
      return false;
    }
  }

  /// 尝试执行双 Token 静默刷新（具备互斥锁与并发防重保护）
  Future<bool> _trySilentRefresh() async {
    // 并发防重：若已有刷新任务在进行，直接复用等待其结果即可
    if (_isRefreshing) {
      return await _waitForTokenRefresh();
    }

    _isRefreshing = true;
    final completer = Completer<bool>();
    _refreshCompleter = completer;

    try {
      final refreshToken = AppPreferences.isInitialized
          ? AppPreferences.instance.getRefreshToken()
          : null;

      if (refreshToken == null || refreshToken.isEmpty) {
        _handleAuthExpired();
        completer.complete(false);
        return false;
      }

      // 发起刷新请求（独立调用 http.post，禁止附加旧 Authorization Header，防止被安全网关死锁）
      final uri = _buildUri('/api/auth/refresh');
      final response = await http.post(
        uri,
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
          'Accept': 'application/json',
        },
        body: jsonEncode({'refreshToken': refreshToken}),
      ).timeout(const Duration(seconds: 10));

      final responseBody = utf8.decode(response.bodyBytes);
      final json = jsonDecode(responseBody) as Map<String, dynamic>;
      final code = json['code'] as int? ?? response.statusCode;

      if (code == 200 && json['data'] != null) {
        final data = json['data'] as Map<String, dynamic>;
        final newAccessToken = data['accessToken'] as String?;
        final newRefreshToken = data['refreshToken'] as String?;

        if (newAccessToken != null && newAccessToken.isNotEmpty) {
          _token = newAccessToken;
          if (AppPreferences.isInitialized) {
            await AppPreferences.instance.saveTokens(
              accessToken: newAccessToken,
              refreshToken: (newRefreshToken != null && newRefreshToken.isNotEmpty)
                  ? newRefreshToken
                  : refreshToken,
            );
          }
          completer.complete(true);
          return true;
        }
      }

      // 刷新失败（Refresh Token 也过期或被服务端废除）
      _handleAuthExpired();
      completer.complete(false);
      return false;
    } catch (e) {
      completer.complete(false);
      return false;
    } finally {
      _isRefreshing = false;
      _refreshCompleter = null;
    }
  }

  void _handleAuthExpired() {
    _token = null;
    if (AppPreferences.isInitialized) {
      AppPreferences.instance.clearTokens();
      AppPreferences.instance.clearCurrentUser();
    }
    onAuthExpired?.call();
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

  /// 真实文件/图片上传 (多部件表单 Multipart/form-data)
  Future<Map<String, dynamic>> uploadMultipartFile(
    String path,
    String filePath, {
    String fieldName = 'file',
    String? customFileName,
  }) async {
    if (_isRefreshing) {
      await _waitForTokenRefresh();
    }

    try {
      final uri = _buildUri(path);
      final request = http.MultipartRequest('POST', uri);
      if (_token != null && _token!.isNotEmpty) {
        request.headers['Authorization'] = 'Bearer $_token';
      }
      request.headers['Accept'] = 'application/json';

      final multipartFile = await http.MultipartFile.fromPath(
        fieldName,
        filePath,
        filename: customFileName,
      );
      request.files.add(multipartFile);

      final streamedResponse = await request.send();
      final response = await http.Response.fromStream(streamedResponse);

      // 401 自动无感静默刷新并重试一次
      if (response.statusCode == 401) {
        final refreshed = await _trySilentRefresh();
        if (refreshed) {
          final retryRequest = http.MultipartRequest('POST', uri);
          if (_token != null && _token!.isNotEmpty) {
            retryRequest.headers['Authorization'] = 'Bearer $_token';
          }
          retryRequest.headers['Accept'] = 'application/json';
          final retryFile = await http.MultipartFile.fromPath(
            fieldName,
            filePath,
            filename: customFileName,
          );
          retryRequest.files.add(retryFile);
          final retryStreamed = await retryRequest.send();
          final retryResp = await http.Response.fromStream(retryStreamed);
          final retryData = _handleResponse(retryResp);
          if (retryData is Map<String, dynamic>) {
            return retryData;
          }
          return <String, dynamic>{};
        }
      }

      final data = _handleResponse(response);
      if (data is Map<String, dynamic>) {
        return data;
      }
      return <String, dynamic>{};
    } on SocketException {
      throw const ApiException(503, '无法连接到文件服务器，请确认端口 8088 已启动');
    } catch (e) {
      if (e is ApiException) rethrow;
      throw ApiException(500, '文件上传失败: $e');
    }
  }

  dynamic _handleResponse(http.Response response) {
    final responseBody = utf8.decode(response.bodyBytes);
    Map<String, dynamic> json;
    try {
      json = jsonDecode(responseBody) as Map<String, dynamic>;
    } catch (_) {
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return responseBody;
      }
      throw ApiException(response.statusCode, '服务端响应非 JSON: $responseBody');
    }

    final code = json['code'] as int? ?? response.statusCode;
    final message = json['message'] as String? ?? '操作失败';

    if (code == 200) {
      return json['data'];
    } else {
      throw ApiException(code, message);
    }
  }
}
