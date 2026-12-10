import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Simplified network transport class for offline guards and Wi-Fi-only photo uploads.
enum NetworkTransport { offline, cellular, wifi }

/// Platform-neutral connectivity adapter (overridable in unit & widget tests).
abstract class ConnectivityAdapter {
  Future<NetworkTransport> currentTransport();
  Stream<NetworkTransport> watchTransport();
}

final connectivityAdapterProvider = Provider<ConnectivityAdapter>((ref) {
  return DeviceConnectivityAdapter();
});

class DeviceConnectivityAdapter implements ConnectivityAdapter {
  DeviceConnectivityAdapter([Connectivity? connectivity])
    : _connectivity = connectivity ?? Connectivity();

  final Connectivity _connectivity;

  @override
  Future<NetworkTransport> currentTransport() async {
    try {
      final results = await _connectivity.checkConnectivity();
      return mapConnectivityResults(results);
    } catch (_) {
      return NetworkTransport.wifi;
    }
  }

  @override
  Stream<NetworkTransport> watchTransport() {
    try {
      return _connectivity.onConnectivityChanged
          .map(mapConnectivityResults)
          .distinct();
    } catch (_) {
      return const Stream<NetworkTransport>.empty();
    }
  }

  static NetworkTransport mapConnectivityResults(
    List<ConnectivityResult> results,
  ) {
    if (results.contains(ConnectivityResult.wifi) ||
        results.contains(ConnectivityResult.ethernet)) {
      return NetworkTransport.wifi;
    }
    if (results.contains(ConnectivityResult.mobile) ||
        results.contains(ConnectivityResult.vpn) ||
        results.contains(ConnectivityResult.other)) {
      return NetworkTransport.cellular;
    }
    return NetworkTransport.offline;
  }
}
