import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/shared/api/api_client.dart';
import 'package:ridge_mobile/shared/api/api_error.dart';
import 'package:ridge_mobile/shared/api/server_config.dart';

typedef _AdapterHandler = Future<ResponseBody> Function(RequestOptions options);

class _FakeHttpClientAdapter implements HttpClientAdapter {
  _FakeHttpClientAdapter(this.handler);

  final _AdapterHandler handler;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) {
    return handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonResponse(int statusCode, Object body) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: const {
      Headers.contentTypeHeader: ['application/json'],
    },
  );
}

void main() {
  group('normalizeServerUrl', () {
    test('normalizes valid HTTPS and HTTP server URLs', () {
      expect(
        normalizeServerUrl('ridge.example.com/').normalized,
        'https://ridge.example.com',
      );
      expect(
        normalizeServerUrl('HTTPS://Ridge.Example.com///').normalized,
        'https://ridge.example.com',
      );
      expect(
        normalizeServerUrl('http://10.0.2.2:3001/').normalized,
        'http://10.0.2.2:3001',
      );
    });

    test('rejects empty, whitespace, query, fragment, or userinfo URLs', () {
      expect(normalizeServerUrl('').normalized, isNull);
      expect(
        normalizeServerUrl('https://ridge example.com').normalized,
        isNull,
      );
      expect(
        normalizeServerUrl('https://ridge.example.com?a=1').normalized,
        isNull,
      );
      expect(
        normalizeServerUrl('https://ridge.example.com#frag').normalized,
        isNull,
      );
      expect(
        normalizeServerUrl('https://u:p@ridge.example.com').normalized,
        isNull,
      );
      expect(normalizeServerUrl('ftp://ridge.example.com').normalized, isNull);
    });
  });

  group('probeServerHealth', () {
    test('succeeds directly on /health when server responds ok', () async {
      final dio = Dio()
        ..httpClientAdapter = _FakeHttpClientAdapter((options) async {
          if (options.uri.toString() == 'http://10.0.2.2:3001/health') {
            return _jsonResponse(200, {'status': 'ok'});
          }
          return _jsonResponse(404, {'code': 'not_found'});
        });

      final res = await probeServerHealth('http://10.0.2.2:3001', dio: dio);
      expect(res.ok, isTrue);
      expect(res.config?.displayUrl, 'http://10.0.2.2:3001');
      expect(res.config?.apiBaseUrl, 'http://10.0.2.2:3001');
      expect(res.config?.showsCleartextWarning, isFalse);
    });

    test('falls back to /api/health when behind nginx SPA proxy', () async {
      final dio = Dio()
        ..httpClientAdapter = _FakeHttpClientAdapter((options) async {
          if (options.uri.toString() == 'https://ridge.example.com/health') {
            return ResponseBody.fromString(
              '<!doctype html><html></html>',
              200,
              headers: const {
                Headers.contentTypeHeader: ['text/html'],
              },
            );
          }
          if (options.uri.toString() ==
              'https://ridge.example.com/api/health') {
            return _jsonResponse(200, {'status': 'ok'});
          }
          return _jsonResponse(404, {'code': 'not_found'});
        });

      final res = await probeServerHealth('ridge.example.com', dio: dio);
      expect(res.ok, isTrue);
      expect(res.config?.displayUrl, 'https://ridge.example.com');
      expect(res.config?.apiBaseUrl, 'https://ridge.example.com/api');
    });
  });

  group('RidgeApiClient interceptors and error mapping', () {
    test('attaches Bearer token and X-Ridge-Client-Id headers', () async {
      RequestOptions? captured;
      final dio = Dio()
        ..httpClientAdapter = _FakeHttpClientAdapter((options) async {
          captured = options;
          return _jsonResponse(200, {'ok': true});
        });

      final client = RidgeApiClient(
        readBaseUrl: () => 'https://ridge.example.com/api',
        readToken: () => 'bearer_tok_xyz',
        dio: dio,
      );

      final result = await client.getJson('/auth/me');
      expect(result['ok'], isTrue);
      expect(captured?.headers['Authorization'], 'Bearer bearer_tok_xyz');
      final clientId = captured?.headers['X-Ridge-Client-Id'] as String?;
      expect(clientId, isNotNull);
      expect(RegExp(r'^[A-Za-z0-9_-]{1,64}$').hasMatch(clientId!), isTrue);
    });

    test(
      'skips Authorization when skipAuth is true and maps 401/403/500 ApiError',
      () async {
        var unauthorizedCalls = 0;
        RequestOptions? lastOptions;
        var nextStatus = 200;
        Map<String, Object?> nextBody = {'ok': true};

        final dio = Dio()
          ..httpClientAdapter = _FakeHttpClientAdapter((options) async {
            lastOptions = options;
            return _jsonResponse(nextStatus, nextBody);
          });

        final client = RidgeApiClient(
          readBaseUrl: () => 'https://ridge.example.com/api',
          readToken: () => 'tok_123',
          onUnauthorized: () => unauthorizedCalls++,
          dio: dio,
        );

        await client.postJson(
          '/auth/mobile/exchange',
          body: {'code': 'c'},
          skipAuth: true,
          notifyUnauthorized: false,
        );
        expect(lastOptions?.headers.containsKey('Authorization'), isFalse);

        nextStatus = 401;
        nextBody = {
          'code': 'unauthorized',
          'message': 'Invalid or expired session',
        };
        await expectLater(
          () => client.getJson('/auth/me'),
          throwsA(isA<UnauthorizedApiError>()),
        );
        expect(unauthorizedCalls, 1);

        // notifyUnauthorized: false does not trigger callback
        await expectLater(
          () => client.postJson(
            '/auth/mobile/exchange',
            body: {'code': 'bad'},
            skipAuth: true,
            notifyUnauthorized: false,
          ),
          throwsA(isA<UnauthorizedApiError>()),
        );
        expect(unauthorizedCalls, 1);

        nextStatus = 403;
        nextBody = {'code': 'forbidden', 'message': 'Denied'};
        await expectLater(
          () => client.getJson('/auth/me'),
          throwsA(isA<ForbiddenApiError>()),
        );

        nextStatus = 500;
        nextBody = {
          'code': 'internal_error',
          'message': 'Internal server error',
        };
        await expectLater(
          () => client.getJson('/auth/me'),
          throwsA(isA<ServerApiError>()),
        );
      },
    );
  });
}
