import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../shared/platform/location_adapter.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';
import '../../navigation/state/active_nav_controller.dart';
import '../../navigation/state/gps_recorder_controller.dart';
import '../../navigation/widgets/live_elevation_sheet.dart';
import '../../navigation/widgets/recording_cockpit.dart';
import '../../navigation/widgets/recording_flow_helpers.dart';
import '../../routes/state/gpx_import_controller.dart';
import '../model/map_style_builder.dart';
import '../state/map_controller.dart';
import '../widgets/layer_selector_sheet.dart';
import '../widgets/map_attribution_pill.dart';
import '../widgets/map_hud_controls.dart';
import '../widgets/map_libre_canvas.dart';
import '../widgets/map_top_overlay.dart';
import '../widgets/place_search_sheet.dart';

/// Full-bleed MapLibre Native map tab with basemaps, vector trails, GPS/compass,
/// place search, active follow-route navigation, and background GPS recording.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  int _northResetSeq = 0;
  bool _searchSheetOpen = false;
  bool _gpxSheetOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && ref.read(gpxImportControllerProvider).hasPendingImport) {
        unawaited(_presentPendingGpxImport());
      }
    });
  }

  void _openLayersSheet() {
    final mapState = ref.read(mapControllerProvider);
    final auth = ref.read(authControllerProvider);
    if (auth.status == AuthStatus.authenticated &&
        !mapState.trailsAvailable &&
        !mapState.isLoadingConfig) {
      unawaited(ref.read(mapControllerProvider.notifier).loadMapConfig());
    }
    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Consumer(
        builder: (sheetContext, sheetRef, _) {
          final mapState = sheetRef.watch(mapControllerProvider);
          final notifier = sheetRef.read(mapControllerProvider.notifier);
          return LayerSelectorSheet(
            groupedBasemaps: mapState.groupedBasemaps,
            activeBasemapId: mapState.activeBasemap?.id,
            showVectorTrails: mapState.showVectorTrails,
            trailsAvailable: mapState.trailsAvailable,
            isLoading: mapState.isLoadingConfig,
            errorMessage: mapState.configError,
            onSelectBasemap: notifier.selectBasemap,
            onToggleVectorTrails: notifier.setShowVectorTrails,
            onRetryLoad: notifier.loadMapConfig,
          );
        },
      ),
    );
  }

  Future<void> _openSearchSheet() async {
    if (_searchSheetOpen) return;
    setState(() => _searchSheetOpen = true);
    try {
      await showModalBottomSheet<void>(
        context: context,
        useRootNavigator: true,
        useSafeArea: true,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => PlaceSearchSheet(
          onSelectPlace: (place) {
            ref.read(mapControllerProvider.notifier).selectPlace(place);
          },
        ),
      );
    } finally {
      if (mounted) setState(() => _searchSheetOpen = false);
    }
  }

  Future<void> _presentPendingGpxImport() async {
    final track = ref.read(gpxImportControllerProvider).pendingTrack;
    if (track == null || _gpxSheetOpen || !mounted) return;
    _gpxSheetOpen = true;
    try {
      await openGpxImportSheet(context, ref, track);
    } finally {
      _gpxSheetOpen = false;
    }
  }

  void _handleResetNorth() {
    setState(() => _northResetSeq++);
    ref.read(mapControllerProvider.notifier).resetNorth();
  }

  void _focusNearestTrailPoint() {
    final coord = ref
        .read(activeNavControllerProvider)
        .offRoute
        .nearestRouteCoord;
    if (coord == null) return;
    ref.read(mapControllerProvider.notifier).flyToCoord(coord, zoom: 16.0);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<GpxImportState>(gpxImportControllerProvider, (prev, next) {
      if (next.pendingTrack != null &&
          prev?.pendingTrack != next.pendingTrack &&
          !_gpxSheetOpen) {
        unawaited(Future.microtask(_presentPendingGpxImport));
      }
      if (next.errorMessage != null &&
          prev?.errorMessage != next.errorMessage &&
          mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(next.errorMessage!)));
        ref.read(gpxImportControllerProvider.notifier).clearError();
      }
    });

    final auth = ref.watch(authControllerProvider);
    final mapState = ref.watch(mapControllerProvider);
    final activeNav = ref.watch(activeNavControllerProvider);
    final recState = ref.watch(gpsRecorderControllerProvider);
    final notifier = ref.read(mapControllerProvider.notifier);
    final navNotifier = ref.read(activeNavControllerProvider.notifier);
    final recNotifier = ref.read(gpsRecorderControllerProvider.notifier);
    final canvasBuilder = ref.watch(mapCanvasBuilderProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final styleJson = MapStyleBuilder.buildStyleJson(
      serverUrl: auth.serverConfig?.apiBaseUrl,
      basemap: mapState.activeBasemap,
      showVectorTrails: mapState.showVectorTrails,
      trailsTilesUrl: mapState.mapConfig?.trailsTilesUrl,
      isDarkTheme: isDark,
    );

    final needsSettingsAction =
        mapState.locationPermission == LocationPermissionState.deniedForever ||
        mapState.locationPermission == LocationPermissionState.serviceDisabled;
    final isNavigating = activeNav.isActive && activeNav.progress != null;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: canvasBuilder(
              context,
              MapCanvasProps(
                styleJson: styleJson,
                trackingMode: mapState.trackingMode,
                latestFix: mapState.latestFix,
                selectedPlace: mapState.selectedPlace,
                activeRouteOverlay: mapState.activeRouteOverlay,
                recordedTrackCoords: recState.trackCoords,
                navScrubCoord: activeNav.scrubPreview?.targetCoord,
                flyToRequest: mapState.flyToRequest,
                fitBoundsRequest: mapState.fitBoundsRequest,
                northResetSeq: _northResetSeq,
                onUserStoppedTracking: notifier.onUserGestureStoppedTracking,
                onCameraBearingChanged: notifier.onCameraBearingChanged,
              ),
            ),
          ),
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: MediaQuery.paddingOf(context).top + 28,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.55, 1.0],
                    colors: [
                      (isDark ? Colors.black : Colors.white).withValues(
                        alpha: isDark ? 0.72 : 0.84,
                      ),
                      (isDark ? Colors.black : Colors.white).withValues(
                        alpha: isDark ? 0.36 : 0.44,
                      ),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 0),
                  child: MapTopOverlay(
                    searchSheetOpen: _searchSheetOpen,
                    activeNav: activeNav,
                    selectedPlace: mapState.selectedPlace,
                    activeRouteOverlay: mapState.activeRouteOverlay,
                    recoveredSession: recState.recoveredSession,
                    onOpenRecoveredSession: recState.recoveredSession != null
                        ? () => handleRecoveredSessionDialog(
                            context,
                            ref,
                            recState.recoveredSession!,
                          )
                        : null,
                    locationNotice: mapState.locationNotice,
                    needsSettingsAction: needsSettingsAction,
                    configError: mapState.configError,
                    hasMapConfig: mapState.mapConfig != null,
                    onTapSearch: _openSearchSheet,
                    onClearPlace: notifier.clearSelectedPlace,
                    onOpenRouteDetail: () {
                      final overlay = mapState.activeRouteOverlay;
                      if (overlay != null &&
                          overlay.routeId != '__gpx_preview__') {
                        context.push(AppRoutes.routeDetail(overlay.routeId));
                      }
                    },
                    onClearRouteOverlay: notifier.clearRouteOverlay,
                    onToggleWakeLock: navNotifier.toggleWakeLock,
                    onStopNavigation: navNotifier.stopNavigation,
                    onToggleOffRouteMute: navNotifier.toggleOffRouteMute,
                    onFocusOffRouteReturn: _focusNearestTrailPoint,
                    onLocationNoticeAction: needsSettingsAction
                        ? notifier.openPermissionSettings
                        : notifier.dismissLocationNotice,
                    onRetryMapConfig: notifier.loadMapConfig,
                  ),
                ),
                const Spacer(),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                    12,
                    0,
                    12,
                    isNavigating ? 10 : 12,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 10),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (recState.isActive)
                                RecordingCockpit(
                                  state: recState,
                                  onPause: recNotifier.pauseRecording,
                                  onResume: recNotifier.resumeRecording,
                                  onStop: () =>
                                      handleStopRecordingFlow(context, ref),
                                )
                              else
                                RecordingStartButton(
                                  onPressed: () =>
                                      handleStartRecordingFlow(context, ref),
                                  onLongPress: () => handleStartRecordingFlow(
                                    context,
                                    ref,
                                    forceShowSheet: true,
                                  ),
                                ),
                              const SizedBox(height: 8),
                              MapAttributionPill(
                                attribution:
                                    mapState.activeBasemap?.attribution ?? '',
                                onTap: _openLayersSheet,
                              ),
                            ],
                          ),
                        ),
                      ),
                      MapHudControls(
                        trackingMode: mapState.trackingMode,
                        cameraBearing: mapState.cameraBearing,
                        showVectorTrails: mapState.showVectorTrails,
                        trailsAvailable: mapState.trailsAvailable,
                        onOpenLayers: _openLayersSheet,
                        onResetNorth: _handleResetNorth,
                        onCycleTracking: notifier.cycleTrackingMode,
                      ),
                    ],
                  ),
                ),
                if (isNavigating)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 640),
                      child: SizedBox(
                        width: double.infinity,
                        child: LiveElevationSheet(
                          routeName: activeNav.route!.name,
                          profile: activeNav.route!.elevationProfile,
                          places: activeNav.places,
                          totalCoordsDistanceM: activeNav.totalCoordsDistanceM,
                          progress: activeNav.progress!,
                          scrubPreview: activeNav.scrubPreview,
                          isExpanded: activeNav.isSheetExpanded,
                          onToggleExpanded: navNotifier.toggleSheetExpanded,
                          onScrubChanged: navNotifier.setScrubDistance,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
