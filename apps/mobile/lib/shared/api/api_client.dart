import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_error.dart';
import 'api_session.dart';
import 'api_transfer.dart';
import 'server_config.dart';

export 'api_session.dart';

final apiClientProvider = Provider<RidgeApiClient>((ref) {
  final ctx = ref.watch(authSessionContextProvider);
  return RidgeApiClient(
    readBaseUrl: () => ctx.apiBaseUrl,
    readToken: () => ctx.bearerToken,
    onUnauthorized: () => ctx.onUnauthorized?.call(),
  );
});

final serverHealthProberProvider =
    Provider<Future<ServerHealthResult> Function(String)>((ref) {
      return probeServerHealth;
    });

/// Shared Dio transport client attaching `Authorization: Bearer` and `X-Ridge-Client-Id`.
class RidgeApiClient {
  RidgeApiClient({
    required BaseUrlReader readBaseUrl,
    required TokenReader readToken,
    UnauthorizedCallback? onUnauthorized,
    String? clientId,
    Dio? dio,
  }) : clientId = clientId ?? generateRidgeClientId(),
       _readBaseUrl = readBaseUrl,
       _readToken = readToken,
       _onUnauthorized = onUnauthorized,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               connectTimeout: const Duration(seconds: 10),
               receiveTimeout: const Duration(seconds: 15),
               sendTimeout: const Duration(seconds: 15),
               headers: const {'Accept': 'application/json'},
             ),
           ) {
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          options.headers['X-Ridge-Client-Id'] = this.clientId;
          final skipAuth = options.extra['skipAuth'] == true;
          final token = _readToken();
          if (!skipAuth && token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          handler.next(options);
        },
        onError: (err, handler) {
          final notifyUnauthorized =
              err.requestOptions.extra['notifyUnauthorized'] != false;
          if (err.response?.statusCode == 401 && notifyUnauthorized) {
            _onUnauthorized?.call();
          }
          handler.next(err);
        },
      ),
    );
  }

  final String clientId;
  final BaseUrlReader _readBaseUrl;
  final TokenReader _readToken;
  final UnauthorizedCallback? _onUnauthorized;
  final Dio _dio;

  Dio get rawDio => _dio;

  /// Resolves a relative API path (e.g. `/routes/.../photos/.../thumb`) against the active server.
  String? resolveUrlOrNull(String path) {
    if (path.startsWith('http://') || path.startsWith('https://')) {
      return path;
    }
    final base = _readBaseUrl();
    if (base == null || base.isEmpty) return null;
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return '$base$normalizedPath';
  }

  /// Returns HTTP auth headers suitable for authenticated image widgets (`CachedNetworkImage`).
  Map<String, String> buildAuthHeaders() {
    final token = _readToken();
    return <String, String>{
      'X-Ridge-Client-Id': clientId,
      if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
    };
  }

  String _resolveUrl(String path, {String? baseUrlOverride}) {
    final base = baseUrlOverride ?? _readBaseUrl();
    if (base == null || base.isEmpty) {
      throw const NetworkApiError(message: 'Server URL is not configured');
    }
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return '$base$normalizedPath';
  }

  Options _requestOptions({
    String? method,
    String? contentType,
    Duration? sendTimeout,
    Duration? receiveTimeout,
    Map<String, Object?>? headers,
    bool skipAuth = false,
    bool notifyUnauthorized = true,
  }) => Options(
    method: method,
    contentType: contentType,
    sendTimeout: sendTimeout,
    receiveTimeout: receiveTimeout,
    headers: headers,
    extra: {'skipAuth': skipAuth, 'notifyUnauthorized': notifyUnauthorized},
  );

  Future<Map<String, dynamic>> getJson(
    String path, {
    Map<String, Object?>? queryParameters,
    String? baseUrlOverride,
    bool skipAuth = false,
    bool notifyUnauthorized = true,
  }) async {
    try {
      final resp = await _dio.get<Object?>(
        _resolveUrl(path, baseUrlOverride: baseUrlOverride),
        queryParameters: queryParameters,
        options: _requestOptions(
          skipAuth: skipAuth,
          notifyUnauthorized: notifyUnauthorized,
        ),
      );
      return expectJsonObjectMap(resp.data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  Future<List<dynamic>> getJsonList(
    String path, {
    Map<String, Object?>? queryParameters,
    String? baseUrlOverride,
    bool skipAuth = false,
    bool notifyUnauthorized = true,
  }) async {
    try {
      final resp = await _dio.get<Object?>(
        _resolveUrl(path, baseUrlOverride: baseUrlOverride),
        queryParameters: queryParameters,
        options: _requestOptions(
          skipAuth: skipAuth,
          notifyUnauthorized: notifyUnauthorized,
        ),
      );
      if (resp.data is List<dynamic>) return resp.data! as List<dynamic>;
      throw const InvalidResponseApiError(
        message: 'Expected JSON array response',
      );
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  Future<Map<String, dynamic>> postJson(
    String path, {
    Map<String, Object?>? body,
    Map<String, Object?>? queryParameters,
    String? baseUrlOverride,
    bool skipAuth = false,
    bool notifyUnauthorized = true,
    CancelToken? cancelToken,
  }) => _sendJson(
    'POST',
    path,
    body: body,
    queryParameters: queryParameters,
    baseUrlOverride: baseUrlOverride,
    skipAuth: skipAuth,
    notifyUnauthorized: notifyUnauthorized,
    cancelToken: cancelToken,
  );

  Future<Map<String, dynamic>> patchJson(
    String path, {
    Map<String, Object?>? body,
    String? baseUrlOverride,
    bool skipAuth = false,
    bool notifyUnauthorized = true,
  }) => _sendJson(
    'PATCH',
    path,
    body: body,
    baseUrlOverride: baseUrlOverride,
    skipAuth: skipAuth,
    notifyUnauthorized: notifyUnauthorized,
  );

  Future<Map<String, dynamic>> putJson(
    String path, {
    Map<String, Object?>? body,
    String? baseUrlOverride,
    bool skipAuth = false,
    bool notifyUnauthorized = true,
  }) => _sendJson(
    'PUT',
    path,
    body: body,
    baseUrlOverride: baseUrlOverride,
    skipAuth: skipAuth,
    notifyUnauthorized: notifyUnauthorized,
  );

  Future<Map<String, dynamic>> _sendJson(
    String method,
    String path, {
    Map<String, Object?>? body,
    Map<String, Object?>? queryParameters,
    String? baseUrlOverride,
    bool skipAuth = false,
    bool notifyUnauthorized = true,
    CancelToken? cancelToken,
  }) async {
    try {
      final resp = await _dio.request<Object?>(
        _resolveUrl(path, baseUrlOverride: baseUrlOverride),
        data: body,
        queryParameters: queryParameters,
        cancelToken: cancelToken,
        options: _requestOptions(
          method: method,
          contentType: body != null ? Headers.jsonContentType : null,
          skipAuth: skipAuth,
          notifyUnauthorized: notifyUnauthorized,
        ),
      );
      return expectJsonObjectMap(resp.data);
    } on DioException catch (err) {
      if (CancelToken.isCancel(err)) rethrow;
      throw mapDioException(err);
    }
  }

  /// Sends a `multipart/form-data` POST request (e.g. photo upload) with send progress.
  Future<Map<String, dynamic>> postMultipart(
    String path, {
    required FormData formData,
    ProgressCallback? onSendProgress,
    CancelToken? cancelToken,
    String? baseUrlOverride,
    bool skipAuth = false,
    bool notifyUnauthorized = true,
  }) => executeMultipartPost(
    dio: _dio,
    url: _resolveUrl(path, baseUrlOverride: baseUrlOverride),
    formData: formData,
    onSendProgress: onSendProgress,
    cancelToken: cancelToken,
    skipAuth: skipAuth,
    notifyUnauthorized: notifyUnauthorized,
  );

  Future<void> postNoContent(
    String path, {
    Map<String, Object?>? body,
    String? baseUrlOverride,
    bool skipAuth = false,
    bool notifyUnauthorized = true,
  }) async {
    try {
      await _dio.post<Object?>(
        _resolveUrl(path, baseUrlOverride: baseUrlOverride),
        data: body,
        options: _requestOptions(
          contentType: Headers.jsonContentType,
          skipAuth: skipAuth,
          notifyUnauthorized: notifyUnauthorized,
        ),
      );
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  Future<void> deleteNoContent(
    String path, {
    String? baseUrlOverride,
    bool skipAuth = false,
    bool notifyUnauthorized = true,
  }) async {
    try {
      await _dio.delete<Object?>(
        _resolveUrl(path, baseUrlOverride: baseUrlOverride),
        options: _requestOptions(
          skipAuth: skipAuth,
          notifyUnauthorized: notifyUnauthorized,
        ),
      );
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

  /// Streams a binary resource to [savePath] with Bearer auth and progress callback.
  Future<void> downloadFile(
    String path,
    String savePath, {
    ProgressCallback? onReceiveProgress,
    CancelToken? cancelToken,
    String? baseUrlOverride,
    bool skipAuth = false,
    bool notifyUnauthorized = true,
  }) => executeBinaryDownload(
    dio: _dio,
    url: _resolveUrl(path, baseUrlOverride: baseUrlOverride),
    savePath: savePath,
    onReceiveProgress: onReceiveProgress,
    cancelToken: cancelToken,
    skipAuth: skipAuth,
    notifyUnauthorized: notifyUnauthorized,
  );
}
