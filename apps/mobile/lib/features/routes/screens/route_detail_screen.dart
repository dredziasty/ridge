import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../shared/ui/ui.dart';
import '../../auth/state/auth_controller.dart';
import '../../map/model/map_models.dart';
import '../../map/model/map_style_builder.dart';
import '../../map/state/map_controller.dart';
import '../model/route_detail_models.dart';
import '../state/route_detail_controller.dart';
import '../widgets/route_actions_section.dart';
import '../widgets/route_detail_dialogs.dart';
import '../widgets/route_elevation_chart.dart';
import '../widgets/route_kpi_grid.dart';
import '../widgets/route_map_preview.dart';
import '../widgets/route_offline_section.dart';
import '../widgets/route_places_list.dart';

/// Full saved/shared route inspection screen with map preview, tabular KPIs,
/// interactive elevation profile, along-route POIs, and role-aware management actions.
class RouteDetailScreen extends ConsumerWidget {
  const RouteDetailScreen({super.key, required this.routeId});

  final String routeId;

  void _showOnMap(BuildContext context, WidgetRef ref, SavedRoute route) {
    if (!route.hasGeometry) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Brak zapisanej geometrii śladu do wyświetlenia.'),
        ),
      );
      return;
    }
    ref
        .read(mapControllerProvider.notifier)
        .showRouteOverlay(
          MapRouteOverlay(
            routeId: route.id,
            name: route.name,
            distanceKm: route.distanceKm,
            coords: route.routeCoords,
            bounds: route.bounds,
          ),
        );
    context.go(AppRoutes.map);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(routeDetailControllerProvider(routeId));
    final notifier = ref.read(routeDetailControllerProvider(routeId).notifier);
    final auth = ref.watch(authControllerProvider);
    final mapState = ref.watch(mapControllerProvider);
    final previewBuilder = ref.watch(routeMapPreviewBuilderProvider);
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final route = state.route;

    ref.listen<RouteDetailState>(routeDetailControllerProvider(routeId), (
      prev,
      next,
    ) {
      if (prev?.isDeleted != true && next.isDeleted && context.mounted) {
        context.pop();
      }
    });

    final styleJson = MapStyleBuilder.buildStyleJson(
      serverUrl: auth.serverConfig?.apiBaseUrl,
      basemap: mapState.activeBasemap,
      showVectorTrails: mapState.showVectorTrails,
      trailsTilesUrl: mapState.mapConfig?.trailsTilesUrl,
      isDarkTheme: isDark,
    );

    return Scaffold(
      appBar: AppBar(
        title: Text(
          route?.name ?? 'Szczegóły trasy',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (state.isShowingOfflineCache)
            const Padding(
              padding: EdgeInsets.only(right: 4),
              child: Center(
                child: RidgeStatusPill(
                  label: 'Kopia lokalna',
                  icon: Icons.cloud_off_rounded,
                  tone: RidgeTone.warning,
                ),
              ),
            ),
          if (route != null)
            IconButton(
              tooltip: route.canEdit ? 'Edytuj szczegóły' : 'Ustawienia trasy',
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () =>
                  openRouteMetaSheet(context, route: route, notifier: notifier),
              icon: Icon(
                route.canEdit ? Icons.edit_outlined : Icons.tune_rounded,
                color: tokens.inkSecondary,
              ),
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _buildBody(
          context: context,
          ref: ref,
          state: state,
          notifier: notifier,
          route: route,
          styleJson: styleJson,
          previewBuilder: previewBuilder,
          tokens: tokens,
          textTheme: textTheme,
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required WidgetRef ref,
    required RouteDetailState state,
    required RouteDetailController notifier,
    required SavedRoute? route,
    required String styleJson,
    required RouteMapPreviewBuilder previewBuilder,
    required RidgeTokens tokens,
    required TextTheme textTheme,
  }) {
    if (state.isInitialLoading && route == null) {
      return const RouteDetailLoadingSkeleton();
    }

    if (route == null) {
      return RidgeEmptyState(
        icon: Icons.route_outlined,
        title: 'Nie udało się wczytać trasy',
        description:
            state.errorMessage ??
            'Sprawdź połączenie z serwerem lub wróć do listy tras.',
        actionLabel: 'Ponów',
        onAction: () => notifier.refresh(),
      );
    }

    final previewHeight = MediaQuery.sizeOf(context).width >= 600
        ? 260.0
        : 220.0;

    return RefreshIndicator(
      onRefresh: () => notifier.refresh(),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: previewHeight,
              child: previewBuilder(
                context,
                RouteMapPreviewProps(
                  styleJson: styleJson,
                  coords: route.routeCoords,
                  thumbnailPath: route.summary.thumbnailPath,
                  scrubCoord: state.scrubPoint?.coord,
                ),
              ),
            ),
            Divider(height: 1, color: tokens.lineSubtle),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 640),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(
                              child: RidgePrimaryButton(
                                label: 'Pokaż na mapie',
                                icon: Icons.map_outlined,
                                onPressed: () =>
                                    _showOnMap(context, ref, route),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () =>
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Nawigacja krok po kroku będzie dostępna wkrótce.',
                                        ),
                                      ),
                                    ),
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size(double.infinity, 56),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 10,
                                  ),
                                  backgroundColor: tokens.surface,
                                  foregroundColor: tokens.inkMuted,
                                  side: BorderSide(color: tokens.lineSubtle),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      RidgeTokens.radiusMd,
                                    ),
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.navigation_outlined,
                                          size: 16,
                                          color: tokens.inkMuted,
                                        ),
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(
                                            'Nawiguj',
                                            style: textTheme.labelLarge
                                                ?.copyWith(
                                                  color: tokens.inkSecondary,
                                                ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      'Wkrótce',
                                      style: textTheme.labelSmall?.copyWith(
                                        color: tokens.inkMuted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (state.errorMessage != null) ...[
                        const SizedBox(height: 14),
                        RidgeInlineBanner(
                          message: state.errorMessage!,
                          tone: RidgeTone.warning,
                          actionLabel: 'Ponów',
                          onAction: () => notifier.refresh(),
                        ),
                      ],
                      const SizedBox(height: 16),
                      RouteKpiGrid(
                        route: route,
                        elevationStats: state.elevationStats,
                      ),
                      const SizedBox(height: 16),
                      RouteElevationChart(
                        profile: route.elevationProfile,
                        places: state.places,
                        totalCoordsDistanceM: state.totalCoordsDistanceM,
                        scrubPoint: state.scrubPoint,
                        activePoiId: state.activePoiId,
                        onScrubChanged: (d, {poiId}) =>
                            notifier.setScrubDistance(d, poiId: poiId),
                      ),
                      if (state.places.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        RoutePlacesList(
                          places: state.places,
                          activePoiId: state.activePoiId,
                          onSelectPoi: notifier.focusPoi,
                        ),
                      ],
                      const SizedBox(height: 16),
                      RouteOfflineSection(route: route),
                      const SizedBox(height: 16),
                      RouteActionsSection(
                        route: route,
                        isMutating: state.isMutating,
                        onEditMeta: () => openRouteMetaSheet(
                          context,
                          route: route,
                          notifier: notifier,
                        ),
                        onManageShares: () => openRouteShareSheet(
                          context,
                          route: route,
                          notifier: notifier,
                        ),
                        onCopyRoute: () =>
                            copyRouteWithFeedback(context, notifier: notifier),
                        onDeleteRoute: () => confirmAndDeleteOrLeaveRoute(
                          context,
                          route: route,
                          notifier: notifier,
                        ),
                        onLeaveSharedRoute: () => confirmAndDeleteOrLeaveRoute(
                          context,
                          route: route,
                          notifier: notifier,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
