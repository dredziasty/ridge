import 'package:dio/dio.dart';

import 'api_error.dart';

/// Executes a `multipart/form-data` POST via [dio] and returns the parsed JSON object.
Future<Map<String, dynamic>> executeMultipartPost({
  required Dio dio,
  required String url,
  required FormData formData,
  ProgressCallback? onSendProgress,
  CancelToken? cancelToken,
  bool skipAuth = false,
  bool notifyUnauthorized = true,
}) async {
  try {
    final resp = await dio.post<Object?>(
      url,
      data: formData,
      onSendProgress: onSendProgress,
      cancelToken: cancelToken,
      options: Options(
        sendTimeout: const Duration(minutes: 2),
        receiveTimeout: const Duration(minutes: 2),
        extra: {'skipAuth': skipAuth, 'notifyUnauthorized': notifyUnauthorized},
      ),
    );
    return expectJsonObjectMap(resp.data);
  } on DioException catch (err) {
    if (CancelToken.isCancel(err)) rethrow;
    throw mapDioException(err);
  }
}

/// Streams a binary resource to [savePath] via [dio] with progress callback.
Future<void> executeBinaryDownload({
  required Dio dio,
  required String url,
  required String savePath,
  ProgressCallback? onReceiveProgress,
  CancelToken? cancelToken,
  bool skipAuth = false,
  bool notifyUnauthorized = true,
}) async {
  try {
    await dio.download(
      url,
      savePath,
      onReceiveProgress: onReceiveProgress,
      cancelToken: cancelToken,
      deleteOnError: true,
      options: Options(
        receiveTimeout: const Duration(minutes: 5),
        headers: const {'Accept': '*/*'},
        extra: {'skipAuth': skipAuth, 'notifyUnauthorized': notifyUnauthorized},
      ),
    );
  } on DioException catch (err) {
    if (CancelToken.isCancel(err)) rethrow;
    throw mapDioException(err);
  }
}

/// Validates and normalizes a decoded JSON object response map.
Map<String, dynamic> expectJsonObjectMap(Object? data) {
  if (data is Map<String, dynamic>) return data;
  if (data is Map<Object?, Object?>) return Map<String, dynamic>.from(data);
  throw const InvalidResponseApiError(message: 'Expected JSON object response');
}
