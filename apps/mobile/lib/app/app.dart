import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../features/auth/model/auth_models.dart';
import '../features/auth/state/auth_controller.dart';
import '../features/navigation/state/gps_recorder_controller.dart';
import '../features/photos/state/photo_upload_queue.dart';
import '../features/routes/state/gpx_import_controller.dart';
import '../features/updates/state/update_controller.dart';
import '../shared/api/api_client.dart';
import '../shared/api/realtime_client.dart';
import '../shared/ui/ui.dart';
import 'router.dart';
import 'theme_mode_provider.dart';

class RidgeApp extends ConsumerStatefulWidget {
  const RidgeApp({super.key});

  @override
  ConsumerState<RidgeApp> createState() => _RidgeAppState();
}

class _RidgeAppState extends ConsumerState<RidgeApp>
    with WidgetsBindingObserver {
  StreamSubscription<RealtimeEvent>? _realtimeSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _realtimeSub = ref.read(realtimeClientProvider).events.listen((event) {
      if (event is RealtimeMobileReleasesChangedEvent) {
        unawaited(
          ref
              .read(updateControllerProvider.notifier)
              .checkForUpdates(force: true, showCheckingState: false),
        );
      }
    });
    Future.microtask(_syncRealtimeWithAuth);
  }

  @override
  void dispose() {
    _realtimeSub?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final realtime = ref.read(realtimeClientProvider);
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.inactive:
        realtime.onAppPaused();
      case AppLifecycleState.resumed:
        realtime.onAppResumed();
        unawaited(ref.read(updateControllerProvider.notifier).onAppResumed());
        final auth = ref.read(authControllerProvider);
        if (auth.status == AuthStatus.authenticated &&
            auth.connectionMode == ConnectionMode.online) {
          unawaited(
            ref
                .read(gpsRecorderControllerProvider.notifier)
                .flushPendingUploads(),
          );
          unawaited(ref.read(photoUploadQueueProvider.notifier).flushPending());
          unawaited(ref.read(photoUploadQueueProvider.notifier).flushPending());
        }
      case AppLifecycleState.detached:
        realtime.stop();
    }
  }

  void _syncRealtimeWithAuth() {
    if (!mounted) return;
    final auth = ref.read(authControllerProvider);
    _applyRealtimeSession(auth);
  }

  void _applyRealtimeSession(AuthState auth) {
    final realtime = ref.read(realtimeClientProvider);
    final sessionCtx = ref.read(authSessionContextProvider);
    final baseUrl = auth.serverConfig?.apiBaseUrl ?? sessionCtx.apiBaseUrl;
    final token = sessionCtx.bearerToken;

    if (auth.status == AuthStatus.authenticated &&
        baseUrl != null &&
        baseUrl.isNotEmpty &&
        token != null &&
        token.isNotEmpty) {
      realtime.start(
        apiBaseUrl: baseUrl,
        bearerToken: token,
        onSessionRevoked: (reason) {
          ref
              .read(authControllerProvider.notifier)
              .handleSessionRevoked(reason);
        },
      );
      if (auth.connectionMode == ConnectionMode.online) {
        unawaited(
          ref.read(updateControllerProvider.notifier).checkForUpdates(),
        );
      }
    } else if (auth.status == AuthStatus.unauthenticated) {
      realtime.stop();
      ref.read(updateControllerProvider.notifier).resetForLogout();
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthState>(authControllerProvider, (_, next) {
      _applyRealtimeSession(next);
    });
    ref.listen<GpxImportState>(gpxImportControllerProvider, (prev, next) {
      if (next.pendingTrack != null &&
          prev?.pendingTrack != next.pendingTrack &&
          ref.read(authControllerProvider).status == AuthStatus.authenticated) {
        ref.read(routerProvider).go(AppRoutes.map);
      }
    });

    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(routerProvider);

    return MaterialApp.router(
      title: 'Ridge',
      debugShowCheckedModeBanner: false,
      theme: RidgeTheme.light(),
      darkTheme: RidgeTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
