import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:maplibre/maplibre.dart';

/// Synchronizes `MapLibreNetwork.requestHeaders` with the active Ridge Bearer token.
abstract interface class MapNetworkAuthSync {
  void setCredentials({required String apiBaseUrl, required String token});

  void clearCredentials();
}

final mapNetworkAuthProvider = Provider<MapNetworkAuthSync>((ref) {
  return const MapLibreNetworkAuthSync();
});

class MapLibreNetworkAuthSync implements MapNetworkAuthSync {
  const MapLibreNetworkAuthSync();

  /// Builds the glob pattern matching all tile requests under [apiBaseUrl].
  static String urlGlobForBase(String apiBaseUrl) {
    final normalized = apiBaseUrl.endsWith('/')
        ? apiBaseUrl.substring(0, apiBaseUrl.length - 1)
        : apiBaseUrl;
    return '$normalized/**';
  }

  @override
  void setCredentials({required String apiBaseUrl, required String token}) {
    if (apiBaseUrl.isEmpty || token.isEmpty) {
      clearCredentials();
      return;
    }
    MapLibreNetwork.requestHeaders = [
      RequestHeaders({
        'Authorization': 'Bearer $token',
      }, url: urlGlobForBase(apiBaseUrl)),
    ];
  }

  @override
  void clearCredentials() {
    MapLibreNetwork.requestHeaders = const [];
  }
}
