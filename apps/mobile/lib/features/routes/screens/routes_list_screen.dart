import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../shared/ui/ui.dart';
import '../../map/state/route_colors_controller.dart';
import '../../navigation/state/gps_recorder_controller.dart';
import '../model/route_models.dart';
import '../state/gpx_import_controller.dart';
import '../state/routes_list_controller.dart';
import '../widgets/route_card.dart';

/// Offline-first `"Trasy"` screen with search, filter chips, SVG thumbnails, and live WS sync.
class RoutesListScreen extends ConsumerStatefulWidget {
  const RoutesListScreen({super.key});

  @override
  ConsumerState<RoutesListScreen> createState() => _RoutesListScreenState();
}

class _RoutesListScreenState extends ConsumerState<RoutesListScreen> {
  late final TextEditingController _searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(
      text: ref.read(routesListControllerProvider).searchQuery,
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openRouteDetail(RouteSummary route) {
    context.push('${AppRoutes.routes}/${Uri.encodeComponent(route.id)}');
  }

  Future<void> _importGpx() async {
    final loaded = await ref
        .read(gpxImportControllerProvider.notifier)
        .pickAndPreviewGpx();
    if (loaded && mounted) {
      context.go(AppRoutes.map);
    } else if (mounted) {
      final err = ref.read(gpxImportControllerProvider).errorMessage;
      if (err != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(err)));
        ref.read(gpxImportControllerProvider.notifier).clearError();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(routesListControllerProvider);
    final notifier = ref.read(routesListControllerProvider.notifier);
    final pendingUploads = ref.watch(
      gpsRecorderControllerProvider.select((s) => s.pendingUploadCount),
    );
    final isSyncingUploads = ref.watch(
      gpsRecorderControllerProvider.select((s) => s.isSyncingUploads),
    );
    final displayRouteColor = ref.watch(
      routeColorsControllerProvider.select((s) => s.displayColor),
    );
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final visible = state.visibleRoutes;

    return Scaffold(
      appBar: AppBar(
        title: const RidgeAppBarTitle('Trasy'),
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
          IconButton(
            onPressed: _importGpx,
            tooltip: 'Importuj GPX',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: Icon(Icons.file_open_outlined, color: tokens.inkSecondary),
          ),
          IconButton(
            onPressed: state.isRefreshing ? null : () => notifier.refresh(),
            tooltip: 'Odśwież listę tras',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: state.isRefreshing
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: tokens.accent,
                    ),
                  )
                : Icon(Icons.refresh_rounded, color: tokens.inkSecondary),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: TextField(
                controller: _searchController,
                textInputAction: TextInputAction.search,
                onChanged: notifier.setSearchQuery,
                style: textTheme.bodyLarge,
                decoration: InputDecoration(
                  hintText: 'Szukaj trasy lub tagu...',
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 20,
                    color: tokens.inkMuted,
                  ),
                  suffixIcon: state.searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Wyczyść wyszukiwanie',
                          onPressed: () {
                            _searchController.clear();
                            notifier.setSearchQuery('');
                          },
                          icon: Icon(
                            Icons.close_rounded,
                            size: 20,
                            color: tokens.inkSecondary,
                          ),
                        )
                      : null,
                ),
              ),
            ),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    for (var i = 0; i < RouteFilterChip.values.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Builder(
                        builder: (context) {
                          final chip = RouteFilterChip.values[i];
                          final selected = state.filter == chip;
                          final count = state.countForFilter(chip);
                          return FilterChip(
                            selected: selected,
                            showCheckmark: false,
                            materialTapTargetSize: MaterialTapTargetSize.padded,
                            backgroundColor: tokens.elevated,
                            selectedColor: tokens.accentSoft,
                            side: BorderSide(
                              color: selected
                                  ? tokens.accent.withValues(alpha: 0.5)
                                  : tokens.line,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                RidgeTokens.radiusSm,
                              ),
                            ),
                            label: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  chip.polishLabel,
                                  style: textTheme.labelMedium?.copyWith(
                                    color: selected
                                        ? tokens.accent
                                        : tokens.inkSecondary,
                                  ),
                                ),
                                if (!state.isInitialLoading) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    '$count',
                                    style: tokens.telemetryStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: selected
                                          ? tokens.accent
                                          : tokens.inkMuted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            onSelected: (_) => notifier.setFilter(chip),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            if (pendingUploads > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: RidgeInlineBanner(
                  message: 'Oczekuje na wysłanie: $pendingUploads',
                  tone: RidgeTone.info,
                  actionLabel: isSyncingUploads ? 'Wysyłanie…' : 'Wyślij',
                  onAction: isSyncingUploads
                      ? null
                      : () => ref
                            .read(gpsRecorderControllerProvider.notifier)
                            .flushPendingUploads(),
                ),
              ),
            if (state.errorMessage != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: RidgeInlineBanner(
                  message: state.errorMessage!,
                  tone: RidgeTone.danger,
                  actionLabel: 'Ponów',
                  onAction: () => notifier.refresh(),
                ),
              ),
            Expanded(
              child: _buildListBody(
                state,
                visible,
                notifier,
                displayRouteColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildListBody(
    RoutesListState state,
    List<RouteSummary> visible,
    RoutesListController notifier,
    Color displayRouteColor,
  ) {
    if (state.isInitialLoading && state.routes.isEmpty) {
      return ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 20),
        itemCount: 5,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, _) => const RouteCardSkeleton(),
      );
    }

    if (visible.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => notifier.refresh(),
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: state.hasActiveFilters
                    ? RidgeEmptyState(
                        icon: state.filter == RouteFilterChip.offline
                            ? Icons.offline_pin_outlined
                            : Icons.filter_list_off_rounded,
                        title: state.filter == RouteFilterChip.offline
                            ? 'Brak tras offline'
                            : 'Brak pasujących tras',
                        description: state.filter == RouteFilterChip.offline
                            ? 'Żadna trasa nie została jeszcze zapisana do pełnej nawigacji offline.'
                            : 'Zmień filtr lub wpisz inną frazę wyszukiwania.',
                        actionLabel: 'Pokaż wszystkie',
                        onAction: () {
                          _searchController.clear();
                          notifier.resetFilters();
                        },
                      )
                    : RidgeEmptyState(
                        icon: Icons.route_outlined,
                        title: 'Brak zapisanych tras',
                        description:
                            'Twoje trasy z serwera Ridge pojawią się tutaj automatycznie i zostaną zapisane lokalnie.',
                        actionLabel: 'Odśwież',
                        onAction: () => notifier.refresh(),
                      ),
              ),
            );
          },
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => notifier.refresh(),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        itemCount: visible.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          final route = visible[index];
          return RouteCard(
            route: route,
            routeColor: displayRouteColor,
            onTap: () => _openRouteDetail(route),
          );
        },
      ),
    );
  }
}
