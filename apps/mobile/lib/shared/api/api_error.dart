import 'package:dio/dio.dart';

/// Typed sealed transport/API error hierarchy mapped from Ridge `{ code, message }`.
sealed class ApiError implements Exception {
  const ApiError({required this.message, this.statusCode, this.code});

  final String message;
  final int? statusCode;
  final String? code;

  String get userMessage;

  @override
  String toString() =>
      'ApiError(status=$statusCode, code=$code, message=$message)';
}

final class NetworkApiError extends ApiError {
  const NetworkApiError({required super.message, this.isTimeout = false})
    : super(code: 'network_error');

  final bool isTimeout;

  @override
  String get userMessage => isTimeout
      ? 'Przekroczono czas oczekiwania na odpowiedź serwera.'
      : 'Brak połączenia z serwerem.';
}

final class UnauthorizedApiError extends ApiError {
  const UnauthorizedApiError({
    required super.message,
    super.code = 'unauthorized',
  }) : super(statusCode: 401);

  @override
  String get userMessage => 'Sesja wygasła. Zaloguj się ponownie.';
}

final class ForbiddenApiError extends ApiError {
  const ForbiddenApiError({required super.message, super.code = 'forbidden'})
    : super(statusCode: 403);

  @override
  String get userMessage => 'Brak dostępu.';
}

final class ClientApiError extends ApiError {
  const ClientApiError({
    required super.statusCode,
    required super.message,
    super.code,
  });

  @override
  String get userMessage {
    return switch (code) {
      'invalid_redirect_uri' =>
        'Serwer nie zezwala na logowanie z aplikacji mobilnej.',
      'invalid_pkce' => 'Błąd weryfikacji logowania. Spróbuj ponownie.',
      'invalid_issuer' => 'Błąd konfiguracji logowania po stronie serwera.',
      _ =>
        message.isNotEmpty ? message : 'Serwer odrzucił żądanie ($statusCode).',
    };
  }
}

final class ServerApiError extends ApiError {
  const ServerApiError({
    required super.statusCode,
    required super.message,
    super.code,
  });

  @override
  String get userMessage => 'Błąd serwera ($statusCode). Spróbuj za chwilę.';
}

final class InvalidResponseApiError extends ApiError {
  const InvalidResponseApiError({required super.message})
    : super(code: 'invalid_response');

  @override
  String get userMessage => 'Nieprawidłowa odpowiedź serwera.';
}

/// Extracts `{ code, message }` from a Ridge server error response body.
({String? code, String message}) parseServerErrorPayload(Object? data) {
  if (data is Map<Object?, Object?>) {
    final rawCode = data['code'];
    final rawMessage = data['message'] ?? data['error'];
    return (
      code: rawCode is String && rawCode.trim().isNotEmpty
          ? rawCode.trim()
          : null,
      message: rawMessage is String && rawMessage.trim().isNotEmpty
          ? rawMessage.trim()
          : '',
    );
  }
  if (data is String && data.trim().isNotEmpty) {
    return (code: null, message: data.trim());
  }
  return (code: null, message: '');
}

ApiError mapDioException(DioException err) {
  switch (err.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
    case DioExceptionType.transformTimeout:
      return NetworkApiError(
        message: err.message ?? 'Request timed out',
        isTimeout: true,
      );
    case DioExceptionType.connectionError:
    case DioExceptionType.badCertificate:
    case DioExceptionType.cancel:
      return NetworkApiError(
        message: err.message ?? 'Network connection failed',
      );
    case DioExceptionType.badResponse:
      final status = err.response?.statusCode ?? 0;
      final parsed = parseServerErrorPayload(err.response?.data);
      final msg = parsed.message.isNotEmpty ? parsed.message : 'HTTP $status';
      if (status == 401) {
        return UnauthorizedApiError(
          message: msg,
          code: parsed.code ?? 'unauthorized',
        );
      }
      if (status == 403) {
        return ForbiddenApiError(
          message: msg,
          code: parsed.code ?? 'forbidden',
        );
      }
      if (status >= 500) {
        return ServerApiError(
          statusCode: status,
          message: msg,
          code: parsed.code,
        );
      }
      return ClientApiError(
        statusCode: status,
        message: msg,
        code: parsed.code,
      );
    case DioExceptionType.unknown:
      return NetworkApiError(
        message: err.message ?? 'Unexpected network error',
      );
  }
}
