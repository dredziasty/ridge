import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../shared/platform/location_adapter.dart';
import '../../../shared/ui/ui.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';
import '../model/map_style_builder.dart';
import '../state/map_controller.dart';
import '../widgets/layer_selector_sheet.dart';
import '../widgets/map_attribution_pill.dart';
import '../widgets/map_hud_controls.dart';
import '../widgets/map_libre_canvas.dart';
import '../widgets/map_search_pill.dart';
import '../widgets/place_search_sheet.dart';

/// Full-bleed MapLibre Native map tab with basemaps, vector trails, GPS/compass, and place search.
class MapScreen extends ConsumerStatefulWidget {
  const MapScreen({super.key});

  @override
  ConsumerState<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends ConsumerState<MapScreen> {
  int _northResetSeq = 0;
  bool _searchSheetOpen = false;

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
            onSelectBasemap: (id) {
              notifier.selectBasemap(id);
            },
            onToggleVectorTrails: (visible) {
              notifier.setShowVectorTrails(visible);
            },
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
      if (mounted) {
        setState(() => _searchSheetOpen = false);
      }
    }
  }

  void _handleResetNorth() {
    setState(() => _northResetSeq++);
    ref.read(mapControllerProvider.notifier).resetNorth();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authControllerProvider);
    final mapState = ref.watch(mapControllerProvider);
    final notifier = ref.read(mapControllerProvider.notifier);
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
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!_searchSheetOpen)
                    Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: SizedBox(
                          width: double.infinity,
                          child: MapSearchPill(
                            selectedPlace: mapState.selectedPlace,
                            onTapSearch: _openSearchSheet,
                            onClearPlace: notifier.clearSelectedPlace,
                          ),
                        ),
                      ),
                    ),
                  if (!_searchSheetOpen &&
                      mapState.activeRouteOverlay != null) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: ActiveRouteOverlayPill(
                          overlay: mapState.activeRouteOverlay!,
                          onOpenDetail: () => context.push(
                            AppRoutes.routeDetail(
                              mapState.activeRouteOverlay!.routeId,
                            ),
                          ),
                          onClear: notifier.clearRouteOverlay,
                        ),
                      ),
                    ),
                  ],
                  if (mapState.locationNotice != null) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: SizedBox(
                          width: double.infinity,
                          child: RidgeInlineBanner(
                            message: mapState.locationNotice!,
                            tone: RidgeTone.warning,
                            actionLabel: needsSettingsAction
                                ? 'Ustawienia'
                                : 'Zamknij',
                            onAction: needsSettingsAction
                                ? notifier.openPermissionSettings
                                : notifier.dismissLocationNotice,
                          ),
                        ),
                      ),
                    ),
                  ] else if (mapState.configError != null &&
                      mapState.mapConfig == null) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.topCenter,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 520),
                        child: SizedBox(
                          width: double.infinity,
                          child: RidgeInlineBanner(
                            message: mapState.configError!,
                            tone: RidgeTone.warning,
                            actionLabel: 'Ponów',
                            onAction: notifier.loadMapConfig,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.bottomLeft,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: MapAttributionPill(
                              attribution:
                                  mapState.activeBasemap?.attribution ?? '',
                              onTap: _openLayersSheet,
                            ),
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
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
