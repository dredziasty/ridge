/// Route path constants shared across navigation screens without importing `router.dart`.
abstract final class AppRoutes {
  static const String splash = '/splash';
  static const String login = '/login';
  static const String map = '/map';
  static const String routes = '/routes';
  static const String stats = '/stats';
  static const String profile = '/profile';
  static const String offlinePacks = '/profile/offline-packs';
  static const String syncQueue = '/profile/sync-queue';
  static const String recordingSettings = '/profile/recording-settings';

  static String routeDetail(String routeId) =>
      '$routes/${Uri.encodeComponent(routeId)}';
}
