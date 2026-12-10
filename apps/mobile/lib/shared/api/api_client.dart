import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_error.dart';
import 'server_config.dart';

typedef TokenReader = String? Function();
typedef BaseUrlReader = String? Function();
typedef UnauthorizedCallback = void Function();

/// Mutable transport session holder populated by AuthController.
class AuthSessionContext {
  String? apiBaseUrl;
  String? bearerToken;
  UnauthorizedCallback? onUnauthorized;
}

final authSessionContextProvider = Provider<AuthSessionContext>((ref) {
  return AuthSessionContext();
});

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

/// Generates an ephemeral per-launch client identifier (`[A-Za-z0-9_-]{1,64}`)
/// sent in `X-Ridge-Client-Id` to suppress WebSocket self-echoes.
String generateRidgeClientId({Random? random}) {
  final rng = random ?? Random.secure();
  final buffer = StringBuffer('mob_');
  for (var i = 0; i < 16; i++) {
    buffer.write(rng.nextInt(256).toRadixString(16).padLeft(2, '0'));
  }
  return buffer.toString();
}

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

  String _resolveUrl(String path, {String? baseUrlOverride}) {
    final base = baseUrlOverride ?? _readBaseUrl();
    if (base == null || base.isEmpty) {
      throw const NetworkApiError(message: 'Server URL is not configured');
    }
    final normalizedPath = path.startsWith('/') ? path : '/$path';
    return '$base$normalizedPath';
  }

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
        options: Options(
          extra: {
            'skipAuth': skipAuth,
            'notifyUnauthorized': notifyUnauthorized,
          },
        ),
      );
      return _expectJsonObject(resp.data);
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
        options: Options(
          extra: {
            'skipAuth': skipAuth,
            'notifyUnauthorized': notifyUnauthorized,
          },
        ),
      );
      if (resp.data is List<dynamic>) {
        return resp.data! as List<dynamic>;
      }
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
    String? baseUrlOverride,
    bool skipAuth = false,
    bool notifyUnauthorized = true,
  }) => _sendJson(
    'POST',
    path,
    body: body,
    baseUrlOverride: baseUrlOverride,
    skipAuth: skipAuth,
    notifyUnauthorized: notifyUnauthorized,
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
    String? baseUrlOverride,
    bool skipAuth = false,
    bool notifyUnauthorized = true,
  }) async {
    try {
      final resp = await _dio.request<Object?>(
        _resolveUrl(path, baseUrlOverride: baseUrlOverride),
        data: body,
        options: Options(
          method: method,
          contentType: Headers.jsonContentType,
          extra: {
            'skipAuth': skipAuth,
            'notifyUnauthorized': notifyUnauthorized,
          },
        ),
      );
      return _expectJsonObject(resp.data);
    } on DioException catch (err) {
      throw mapDioException(err);
    }
  }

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
        options: Options(
          contentType: Headers.jsonContentType,
          extra: {
            'skipAuth': skipAuth,
            'notifyUnauthorized': notifyUnauthorized,
          },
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
        options: Options(
          extra: {
            'skipAuth': skipAuth,
            'notifyUnauthorized': notifyUnauthorized,
          },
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
  }) async {
    try {
      await _dio.download(
        _resolveUrl(path, baseUrlOverride: baseUrlOverride),
        savePath,
        onReceiveProgress: onReceiveProgress,
        cancelToken: cancelToken,
        deleteOnError: true,
        options: Options(
          receiveTimeout: const Duration(minutes: 5),
          headers: const {'Accept': '*/*'},
          extra: {
            'skipAuth': skipAuth,
            'notifyUnauthorized': notifyUnauthorized,
          },
        ),
      );
    } on DioException catch (err) {
      if (CancelToken.isCancel(err)) {
        rethrow;
      }
      throw mapDioException(err);
    }
  }

  Map<String, dynamic> _expectJsonObject(Object? data) {
    if (data is Map<String, dynamic>) {
      return data;
    }
    if (data is Map<Object?, Object?>) {
      return Map<String, dynamic>.from(data);
    }
    throw const InvalidResponseApiError(
      message: 'Expected JSON object response',
    );
  }
}
