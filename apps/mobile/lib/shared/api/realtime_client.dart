import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';
import 'realtime_events.dart';
import 'realtime_socket.dart';

export 'realtime_events.dart';
export 'realtime_socket.dart';

final realtimeClientProvider = Provider<RealtimeClient>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final connector = ref.watch(realtimeSocketConnectorProvider);
  final client = RealtimeClient(
    clientId: apiClient.clientId,
    connector: connector,
  );
  ref.onDispose(client.dispose);
  return client;
});

/// Authenticated WebSocket client implementing `docs/architecture/realtime-protocol.md`.
///
/// Supports exponential reconnect backoff (`1s` -> `15s`), foreground resume
/// `{"type":"ping"}` / `{"type":"pong"}` liveness checks (4s timeout), `resync`
/// dispatch, and immediate reconnect-loop halt on `session_revoked`.
class RealtimeClient {
  RealtimeClient({
    required this.clientId,
    RealtimeSocketConnector? connector,
    this.initialBackoff = const Duration(seconds: 1),
    this.maxBackoff = const Duration(seconds: 15),
    this.resumePingThreshold = const Duration(seconds: 15),
    this.pongTimeout = const Duration(seconds: 4),
    DateTime Function()? clock,
  }) : _connector = connector ?? defaultConnectRealtimeSocket,
       _clock = clock ?? DateTime.now;

  final String clientId;
  final RealtimeSocketConnector _connector;
  final Duration initialBackoff;
  final Duration maxBackoff;
  final Duration resumePingThreshold;
  final Duration pongTimeout;
  final DateTime Function() _clock;

  final StreamController<RealtimeEvent> _eventsController =
      StreamController<RealtimeEvent>.broadcast();
  final StreamController<RealtimeConnectionState> _stateController =
      StreamController<RealtimeConnectionState>.broadcast();

  Stream<RealtimeEvent> get events => _eventsController.stream;
  Stream<RealtimeConnectionState> get connectionStates =>
      _stateController.stream;

  RealtimeConnectionState _connectionState =
      RealtimeConnectionState.disconnected;
  RealtimeConnectionState get connectionState => _connectionState;

  String? _apiBaseUrl;
  String? _bearerToken;
  void Function(String reason)? _onSessionRevoked;

  RealtimeSocket? _socket;
  StreamSubscription<Object?>? _socketSub;
  Timer? _reconnectTimer;
  Timer? _pongTimer;
  DateTime? _pausedAt;

  late Duration _nextBackoff = initialBackoff;
  bool _running = false;
  bool _revoked = false;
  bool _hasConnectedBefore = false;
  bool _disposed = false;
  int _generation = 0;

  /// Builds `ws://` or `wss://` endpoint `<apiBaseUrl>/ws?client_id=<clientId>`.
  static Uri buildWsUri({
    required String apiBaseUrl,
    required String clientId,
  }) {
    final trimmed = apiBaseUrl.endsWith('/')
        ? apiBaseUrl.substring(0, apiBaseUrl.length - 1)
        : apiBaseUrl;
    final parsed = Uri.parse('$trimmed/ws');
    final scheme = parsed.scheme == 'https' ? 'wss' : 'ws';
    return parsed.replace(
      scheme: scheme,
      queryParameters: <String, String>{'client_id': clientId},
    );
  }

  void start({
    required String apiBaseUrl,
    required String bearerToken,
    void Function(String reason)? onSessionRevoked,
  }) {
    if (_disposed) return;
    final sameSession =
        _running &&
        !_revoked &&
        _apiBaseUrl == apiBaseUrl &&
        _bearerToken == bearerToken;
    _onSessionRevoked = onSessionRevoked;
    if (sameSession) return;

    _apiBaseUrl = apiBaseUrl;
    _bearerToken = bearerToken;
    _running = true;
    _revoked = false;
    _hasConnectedBefore = false;
    _nextBackoff = initialBackoff;
    _pausedAt = null;
    _generation++;
    _cleanupSocket();
    _cancelTimers();
    unawaited(_connect(_generation));
  }

  void stop() {
    _running = false;
    _generation++;
    _cancelTimers();
    _cleanupSocket();
    if (!_revoked) {
      _setState(RealtimeConnectionState.disconnected);
    }
  }

  void onAppPaused() {
    _pausedAt = _clock();
  }

  /// Handles app foreground resume or connectivity restoration per protocol v1.
  void onAppResumed({Duration? backgroundDurationOverride}) {
    if (!_running || _revoked || _disposed) return;

    final elapsed =
        backgroundDurationOverride ??
        (_pausedAt != null ? _clock().difference(_pausedAt!) : Duration.zero);
    _pausedAt = null;

    if (_connectionState == RealtimeConnectionState.disconnected) {
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
      _nextBackoff = initialBackoff;
      _generation++;
      unawaited(_connect(_generation));
      return;
    }

    if (_connectionState == RealtimeConnectionState.connected &&
        elapsed >= resumePingThreshold) {
      _sendLivenessPing();
    }
  }

  void _sendLivenessPing() {
    final socket = _socket;
    if (socket == null) return;
    _pongTimer?.cancel();
    try {
      socket.sendText('{"type":"ping"}');
    } catch (_) {
      _forceReconnectNow();
      return;
    }
    final gen = _generation;
    _pongTimer = Timer(pongTimeout, () {
      if (gen != _generation || !_running || _revoked) return;
      _forceReconnectNow();
    });
  }

  void _forceReconnectNow() {
    if (!_running || _revoked || _disposed) return;
    _cancelTimers();
    _cleanupSocket();
    _nextBackoff = initialBackoff;
    _generation++;
    unawaited(_connect(_generation));
  }

  Future<void> _connect(int gen) async {
    if (!_running || _revoked || _disposed || gen != _generation) return;
    final baseUrl = _apiBaseUrl;
    final token = _bearerToken;
    if (baseUrl == null || baseUrl.isEmpty || token == null || token.isEmpty) {
      return;
    }

    _setState(RealtimeConnectionState.connecting);
    final uri = buildWsUri(apiBaseUrl: baseUrl, clientId: clientId);
    final headers = <String, String>{
      'Authorization': 'Bearer $token',
      'X-Ridge-Client-Id': clientId,
    };

    try {
      final socket = await _connector(uri, headers);
      if (!_running || _revoked || _disposed || gen != _generation) {
        unawaited(socket.close().catchError((_) {}));
        return;
      }

      _socket = socket;
      final isReconnect = _hasConnectedBefore;
      _hasConnectedBefore = true;
      _nextBackoff = initialBackoff;
      _setState(RealtimeConnectionState.connected);

      if (isReconnect) {
        _emitEvent(const RealtimeResyncEvent());
      }

      _socketSub = socket.messages.listen(
        (raw) => _handleFrame(raw, gen),
        onError: (_) => _handleDisconnect(gen),
        onDone: () => _handleDisconnect(gen),
        cancelOnError: true,
      );
    } catch (_) {
      _handleDisconnect(gen);
    }
  }

  void _handleFrame(Object? raw, int gen) {
    if (gen != _generation || _disposed) return;
    if (raw is! String) return;

    final event = parseRealtimeEvent(raw);
    if (event == null) return;

    if (event is RealtimePongEvent) {
      _pongTimer?.cancel();
      _pongTimer = null;
      _emitEvent(event);
      return;
    }

    if (event is RealtimeSessionRevokedEvent) {
      _revoked = true;
      _running = false;
      _generation++;
      _cancelTimers();
      _cleanupSocket();
      _setState(RealtimeConnectionState.revoked);
      _emitEvent(event);
      _onSessionRevoked?.call(event.reason);
      return;
    }

    _emitEvent(event);
  }

  void _handleDisconnect(int gen) {
    if (gen != _generation || _disposed) return;
    _pongTimer?.cancel();
    _pongTimer = null;
    _cleanupSocket();

    if (!_running || _revoked) {
      if (!_revoked) {
        _setState(RealtimeConnectionState.disconnected);
      }
      return;
    }

    _setState(RealtimeConnectionState.disconnected);
    final delay = _nextBackoff;
    final doubledMs = _nextBackoff.inMilliseconds * 2;
    _nextBackoff = Duration(
      milliseconds: doubledMs.clamp(
        initialBackoff.inMilliseconds,
        maxBackoff.inMilliseconds,
      ),
    );

    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(delay, () {
      if (gen != _generation || !_running || _revoked || _disposed) return;
      unawaited(_connect(gen));
    });
  }

  void _cancelTimers() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _pongTimer?.cancel();
    _pongTimer = null;
  }

  void _cleanupSocket() {
    final sub = _socketSub;
    _socketSub = null;
    if (sub != null) {
      unawaited(sub.cancel());
    }
    final socket = _socket;
    _socket = null;
    if (socket != null) {
      unawaited(socket.close().catchError((_) {}));
    }
  }

  void _setState(RealtimeConnectionState next) {
    if (_connectionState == next) return;
    _connectionState = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  void _emitEvent(RealtimeEvent event) {
    if (!_eventsController.isClosed) {
      _eventsController.add(event);
    }
  }

  void dispose() {
    _disposed = true;
    stop();
    unawaited(_eventsController.close());
    unawaited(_stateController.close());
  }
}
