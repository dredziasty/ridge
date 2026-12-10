import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../shared/platform/location_adapter.dart';
import '../../auth/state/auth_controller.dart';
import '../../navigation/state/active_nav_controller.dart';
import '../../navigation/state/gps_recorder_controller.dart';
import '../../navigation/widgets/recording_flow_helpers.dart';
import '../../photos/widgets/map_photo_helpers.dart';
import '../../routes/state/gpx_import_controller.dart';
import '../../routes/state/route_planner_controller.dart';
import '../model/map_style_builder.dart';
import '../state/map_controller.dart';
import '../state/route_colors_controller.dart';
import '../widgets/map_bottom_hud.dart';
import '../widgets/map_libre_canvas.dart';
import '../widgets/map_sheet_helpers.dart';
import '../widgets/map_top_overlay.dart';

/// Full-bleed MapLibre Native map tab with basemaps, vector trails, GPS/compass,
/// place search, active follow-route navigation, background GPS recording,
/// field photo pins, and online trail-snapped route planning.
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

  Future<void> _openSearch() async {
    if (_searchSheetOpen) return;
    setState(() => _searchSheetOpen = true);
    try {
      await openMapSearchSheet(context, ref);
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
    final routeColors = ref.watch(routeColorsControllerProvider);
    final activeNav = ref.watch(activeNavControllerProvider);
    final recState = ref.watch(gpsRecorderControllerProvider);
    final plannerState = ref.watch(routePlannerControllerProvider);
    final photoPinsBundle = collectMapPhotoPins(ref);

    final notifier = ref.read(mapControllerProvider.notifier);
    final navNotifier = ref.read(activeNavControllerProvider.notifier);
    final recNotifier = ref.read(gpsRecorderControllerProvider.notifier);
    final plannerNotifier = ref.read(routePlannerControllerProvider.notifier);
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
                plannedRouteCoords: plannerState.routeCoords,
                plannedWaypoints: plannerState.waypoints,
                displayRouteColor: routeColors.displayColor,
                planningRouteColor: routeColors.planningColor,
                photoPins: photoPinsBundle.pins,
                photoImageHeaders: photoPinsBundle.headers,
                onTapPhotoPin: (pin) => openMapPhotoPinLightbox(
                  context,
                  ref,
                  tapped: pin,
                  allPins: photoPinsBundle.pins,
                  imageHeaders: photoPinsBundle.headers,
                ),
                onMapTap: plannerState.isActive
                    ? (coord) => unawaited(plannerNotifier.addWaypoint(coord))
                    : null,
                onMapLongPress: plannerState.isActive
                    ? (coord) => unawaited(plannerNotifier.addWaypoint(coord))
                    : null,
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
            bottom: MediaQuery.sizeOf(context).width >= 600,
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
                    plannerError: plannerState.isActive
                        ? plannerState.errorMessage
                        : null,
                    onDismissPlannerError: plannerNotifier.clearError,
                    locationNotice: mapState.locationNotice,
                    needsSettingsAction: needsSettingsAction,
                    configError: mapState.configError,
                    hasMapConfig: mapState.mapConfig != null,
                    onTapSearch: _openSearch,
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
                MapBottomHud(
                  mapState: mapState,
                  activeNav: activeNav,
                  recState: recState,
                  plannerState: plannerState,
                  displayRouteColor: routeColors.displayColor,
                  planningRouteColor: routeColors.planningColor,
                  onOpenLayers: () => openMapLayersSheet(context, ref),
                  onResetNorth: _handleResetNorth,
                  onCycleTracking: notifier.cycleTrackingMode,
                  onStartRecording: () =>
                      handleStartRecordingFlow(context, ref),
                  onOpenRecordingSettings: () => handleStartRecordingFlow(
                    context,
                    ref,
                    forceShowSheet: true,
                  ),
                  onPauseRecording: recNotifier.pauseRecording,
                  onResumeRecording: recNotifier.resumeRecording,
                  onStopRecording: () => handleStopRecordingFlow(context, ref),
                  onCaptureFieldPhoto: () =>
                      unawaited(captureFieldPhotoFromMap(context, ref)),
                  onEnterPlanning: () =>
                      unawaited(plannerNotifier.enterPlanning()),
                  onPlannerUndo: () =>
                      unawaited(plannerNotifier.undoLastWaypoint()),
                  onPlannerReverse: () =>
                      unawaited(plannerNotifier.reverseRoute()),
                  onPlannerClear: plannerNotifier.clearRoute,
                  onPlannerClose: plannerNotifier.exitPlanning,
                  onPlannerSave: () =>
                      unawaited(openSavePlannedRouteSheet(context, ref)),
                  onToggleElevationSheet: navNotifier.toggleSheetExpanded,
                  onElevationScrubChanged: navNotifier.setScrubDistance,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
