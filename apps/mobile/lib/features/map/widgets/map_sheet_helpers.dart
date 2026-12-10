import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/distance.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';
import '../../routes/model/route_models.dart';
import '../../routes/state/route_planner_controller.dart';
import '../../routes/widgets/save_planned_route_sheet.dart';
import '../state/map_controller.dart';
import '../state/route_colors_controller.dart';
import 'layer_selector_sheet.dart';
import 'place_search_sheet.dart';

/// Opens the basemap & vector trails selector sheet on `MapScreen`.
void openMapLayersSheet(BuildContext context, WidgetRef ref) {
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
        final state = sheetRef.watch(mapControllerProvider);
        final notifier = sheetRef.read(mapControllerProvider.notifier);
        final routeColors = sheetRef.watch(routeColorsControllerProvider);
        final colorNotifier = sheetRef.read(
          routeColorsControllerProvider.notifier,
        );
        return LayerSelectorSheet(
          groupedBasemaps: state.groupedBasemaps,
          activeBasemapId: state.activeBasemap?.id,
          showVectorTrails: state.showVectorTrails,
          trailsAvailable: state.trailsAvailable,
          isLoading: state.isLoadingConfig,
          errorMessage: state.configError,
          onSelectBasemap: notifier.selectBasemap,
          onToggleVectorTrails: notifier.setShowVectorTrails,
          onRetryLoad: notifier.loadMapConfig,
          planningRouteColorHex: routeColors.planningHex,
          displayRouteColorHex: routeColors.displayHex,
          onPlanningColorChanged: (hex) =>
              unawaited(colorNotifier.setPlanningColor(hex)),
          onDisplayColorChanged: (hex) =>
              unawaited(colorNotifier.setDisplayColor(hex)),
        );
      },
    ),
  );
}

/// Opens the place search modal; when planning mode is active, selecting a place
/// flies to it and appends it as the next planned waypoint.
Future<void> openMapSearchSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => PlaceSearchSheet(
      onSelectPlace: (place) {
        ref.read(mapControllerProvider.notifier).selectPlace(place);
        if (ref.read(routePlannerControllerProvider).isActive) {
          unawaited(
            ref
                .read(routePlannerControllerProvider.notifier)
                .addWaypoint(GeoCoord(lon: place.lon, lat: place.lat)),
          );
        }
      },
    ),
  );
}

/// Opens the metadata save modal for an online-planned trail-snapped route.
Future<void> openSavePlannedRouteSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  final planner = ref.read(routePlannerControllerProvider);
  if (!planner.canSave) return;
  final plannerNotifier = ref.read(routePlannerControllerProvider.notifier);
  final created = await showModalBottomSheet<RouteSummary>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => SavePlannedRouteSheet(
      distanceKm: planner.distanceKm,
      elevationStats: planner.elevationStats,
      onSave:
          ({
            required String name,
            required List<String> tags,
            required String? tripDate,
            required bool excludeFromStats,
          }) => plannerNotifier.savePlannedRoute(
            name: name,
            tags: tags,
            tripDate: tripDate,
            excludeFromStats: excludeFromStats,
          ),
    ),
  );
  if (created != null && context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Zapisano trasę „${created.name}”.')),
    );
  }
}
