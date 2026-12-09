import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Minimal testable WebSocket transport abstraction over `dart:io` `WebSocket`.
abstract interface class RealtimeSocket {
  Stream<Object?> get messages;

  void sendText(String payload);

  Future<void> close();
}

typedef RealtimeSocketConnector =
    Future<RealtimeSocket> Function(Uri uri, Map<String, String> headers);

class _IoRealtimeSocket implements RealtimeSocket {
  _IoRealtimeSocket(this._socket);

  final WebSocket _socket;

  @override
  Stream<Object?> get messages => _socket;

  @override
  void sendText(String payload) => _socket.add(payload);

  @override
  Future<void> close() => _socket.close();
}

Future<RealtimeSocket> defaultConnectRealtimeSocket(
  Uri uri,
  Map<String, String> headers,
) async {
  final socket = await WebSocket.connect(uri.toString(), headers: headers);
  return _IoRealtimeSocket(socket);
}

final realtimeSocketConnectorProvider = Provider<RealtimeSocketConnector>((
  ref,
) {
  return defaultConnectRealtimeSocket;
});
