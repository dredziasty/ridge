import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/shared/api/realtime_client.dart';

class _FakeRealtimeSocket implements RealtimeSocket {
  final StreamController<Object?> _incoming =
      StreamController<Object?>.broadcast();
  final List<String> sentFrames = <String>[];
  bool closed = false;

  void pushFrame(String json) {
    if (!_incoming.isClosed) _incoming.add(json);
  }

  void dropFromServer() {
    if (!_incoming.isClosed) _incoming.close();
  }

  @override
  Stream<Object?> get messages => _incoming.stream;

  @override
  void sendText(String payload) {
    sentFrames.add(payload);
  }

  @override
  Future<void> close() async {
    closed = true;
    if (!_incoming.isClosed) {
      await _incoming.close();
    }
  }
}

void main() {
  group('RealtimeClient URI & event parser', () {
    test('buildWsUri maps http/https to ws/wss with client_id query param', () {
      expect(
        RealtimeClient.buildWsUri(
          apiBaseUrl: 'https://ridge.example.com/api/',
          clientId: 'mob_abc123',
        ).toString(),
        'wss://ridge.example.com/api/ws?client_id=mob_abc123',
      );
      expect(
        RealtimeClient.buildWsUri(
          apiBaseUrl: 'http://127.0.0.1:3001',
          clientId: 'mob_local',
        ).toString(),
        'ws://127.0.0.1:3001/ws?client_id=mob_local',
      );
    });

    test('parseRealtimeEvent decodes all protocol v1 frames safely', () {
      expect(parseRealtimeEvent('{"type":"pong"}'), isA<RealtimePongEvent>());
      expect(
        parseRealtimeEvent('{"type":"resync"}'),
        isA<RealtimeResyncEvent>(),
      );
      expect(
        parseRealtimeEvent(
          '{"type":"session_revoked","reason":"account_disabled"}',
        ),
        isA<RealtimeSessionRevokedEvent>().having(
          (e) => e.reason,
          'reason',
          'account_disabled',
        ),
      );
      expect(
        parseRealtimeEvent(
          '{"type":"route_changed","route_id":"r1","kind":"meta","actor_user_id":"u1"}',
        ),
        isA<RealtimeRouteChangedEvent>().having((e) => e.routeId, 'id', 'r1'),
      );
      expect(
        parseRealtimeEvent(
          '{"type":"route_removed","route_id":"r2","reason":"deleted","actor_user_id":"u1"}',
        ),
        isA<RealtimeRouteRemovedEvent>().having((e) => e.routeId, 'id', 'r2'),
      );
      expect(
        parseRealtimeEvent('{"type":"map_config_changed"}'),
        isA<RealtimeMapConfigChangedEvent>(),
      );
      expect(
        parseRealtimeEvent('{"type":"user_map_settings_changed"}'),
        isA<RealtimeUserMapSettingsChangedEvent>(),
      );
      expect(parseRealtimeEvent('not-json'), isNull);
    });
  });

  group('RealtimeClient state transitions', () {
    test(
      'backs off on disconnect, reconnects, emits resync, and handles ping/pong timeout',
      () async {
        final sockets = <_FakeRealtimeSocket>[];
        final connectTimes = <DateTime>[];
        Map<String, String>? lastHeaders;

        final client = RealtimeClient(
          clientId: 'mob_test_1',
          initialBackoff: const Duration(milliseconds: 25),
          maxBackoff: const Duration(milliseconds: 80),
          resumePingThreshold: const Duration(seconds: 15),
          pongTimeout: const Duration(milliseconds: 40),
          connector: (uri, headers) async {
            connectTimes.add(DateTime.now());
            lastHeaders = headers;
            final sock = _FakeRealtimeSocket();
            sockets.add(sock);
            return sock;
          },
        );
        addTearDown(client.dispose);

        final received = <RealtimeEvent>[];
        final sub = client.events.listen(received.add);
        addTearDown(sub.cancel);

        client.start(
          apiBaseUrl: 'https://ridge.example.com/api',
          bearerToken: 'tok_123',
        );
        await Future<void>.delayed(const Duration(milliseconds: 20));

        expect(sockets, hasLength(1));
        expect(client.connectionState, RealtimeConnectionState.connected);
        expect(lastHeaders?['Authorization'], 'Bearer tok_123');
        expect(lastHeaders?['X-Ridge-Client-Id'], 'mob_test_1');

        // 1. Server drops socket -> client reconnects after backoff and emits resync
        sockets.first.dropFromServer();
        await Future<void>.delayed(const Duration(milliseconds: 70));
        expect(sockets, hasLength(2));
        expect(received.whereType<RealtimeResyncEvent>(), hasLength(1));

        // 2. Foreground resume >= 15s sends ping; pong clears timeout without reconnect
        client.onAppResumed(
          backgroundDurationOverride: const Duration(seconds: 20),
        );
        expect(sockets[1].sentFrames, ['{"type":"ping"}']);
        sockets[1].pushFrame('{"type":"pong"}');
        await Future<void>.delayed(const Duration(milliseconds: 60));
        expect(sockets, hasLength(2));

        // 3. Foreground resume >= 15s without pong forces immediate reconnect after timeout
        client.onAppResumed(
          backgroundDurationOverride: const Duration(seconds: 30),
        );
        await Future<void>.delayed(const Duration(milliseconds: 80));
        expect(sockets, hasLength(3));
        expect(received.whereType<RealtimeResyncEvent>(), hasLength(2));
      },
    );

    test(
      'session_revoked immediately invokes callback and permanently stops reconnect loop',
      () async {
        final sockets = <_FakeRealtimeSocket>[];
        String? revokedReason;

        final client = RealtimeClient(
          clientId: 'mob_test_2',
          initialBackoff: const Duration(milliseconds: 15),
          maxBackoff: const Duration(milliseconds: 60),
          connector: (uri, headers) async {
            final sock = _FakeRealtimeSocket();
            sockets.add(sock);
            return sock;
          },
        );
        addTearDown(client.dispose);

        client.start(
          apiBaseUrl: 'https://ridge.example.com/api',
          bearerToken: 'tok_live',
          onSessionRevoked: (reason) => revokedReason = reason,
        );
        await Future<void>.delayed(const Duration(milliseconds: 15));
        expect(sockets, hasLength(1));

        sockets.first.pushFrame(
          '{"type":"session_revoked","reason":"backchannel_logout"}',
        );
        await Future<void>.delayed(const Duration(milliseconds: 60));

        expect(revokedReason, 'backchannel_logout');
        expect(client.connectionState, RealtimeConnectionState.revoked);
        expect(sockets.first.closed, isTrue);
        expect(sockets, hasLength(1));

        // Foreground resume after revocation must NOT reconnect
        client.onAppResumed(
          backgroundDurationOverride: const Duration(seconds: 30),
        );
        await Future<void>.delayed(const Duration(milliseconds: 40));
        expect(sockets, hasLength(1));
      },
    );
  });
}
