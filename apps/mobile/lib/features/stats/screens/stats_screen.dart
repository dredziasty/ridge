import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../shared/ui/ui.dart';
import '../model/stats_models.dart';
import '../state/stats_controller.dart';
import '../widgets/activity_bar_chart.dart';
import '../widgets/records_list.dart';
import '../widgets/stats_filter_bar.dart';
import '../widgets/stats_kpi_grid.dart';
import '../widgets/tag_ranking_list.dart';

/// Offline-first `"Statystyki"` tab mirroring `apps/web` `/dashboard` 1:1.
class StatsScreen extends ConsumerWidget {
  const StatsScreen({super.key});

  Future<void> _pickYear(
    BuildContext context,
    WidgetRef ref, {
    required List<int> years,
    required int? selectedYear,
  }) async {
    final chosen = await pickStatsYearSheet(
      context,
      years: years,
      selectedYear: selectedYear,
    );
    if (chosen == null) return;
    await ref
        .read(statsControllerProvider.notifier)
        .setYear(chosen == -1 ? null : chosen);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(statsControllerProvider);
    final notifier = ref.read(statsControllerProvider.notifier);
    final tokens = context.ridgeTokens;
    final stats = state.stats;

    final showScopeFilter =
        (stats?.hasSharedRoutes ?? false) || state.scope != StatsScope.all;
    final showYearFilter =
        (stats?.availableYears.isNotEmpty ?? false) || state.year != null;

    return Scaffold(
      appBar: AppBar(
        title: const RidgeAppBarTitle('Statystyki'),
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
            tooltip: 'Odśwież statystyki',
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: state.isRefreshing ? null : () => notifier.refresh(),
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
        child: RefreshIndicator(
          onRefresh: () => notifier.refresh(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (showScopeFilter || showYearFilter) ...[
                      StatsFilterBar(
                        showScope: showScopeFilter,
                        showYear: showYearFilter,
                        scope: state.scope,
                        selectedYear: state.year,
                        onSelectScope: notifier.setScope,
                        onTapYear: () => _pickYear(
                          context,
                          ref,
                          years: stats?.availableYears ?? const <int>[],
                          selectedYear: state.year,
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (state.errorMessage != null) ...[
                      RidgeInlineBanner(
                        message: state.errorMessage!,
                        tone: RidgeTone.danger,
                        actionLabel: 'Ponów',
                        onAction: () => notifier.refresh(),
                      ),
                      const SizedBox(height: 16),
                    ],
                    _buildContent(context, state, stats, notifier),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    StatsState state,
    RouteStats? stats,
    StatsController notifier,
  ) {
    if (state.isInitialLoading && stats == null) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RidgeSkeletonBox(height: 164, borderRadius: RidgeTokens.radiusLg),
          SizedBox(height: 16),
          RidgeSkeletonBox(height: 220, borderRadius: RidgeTokens.radiusLg),
          SizedBox(height: 16),
          RidgeSkeletonBox(height: 180, borderRadius: RidgeTokens.radiusLg),
        ],
      );
    }

    if (stats == null) {
      return RidgeEmptyState(
        icon: Icons.bar_chart_rounded,
        title: 'Brak danych statystyk',
        description: 'Sprawdź połączenie z serwerem i odśwież widok.',
        actionLabel: 'Odśwież',
        onAction: () => notifier.refresh(),
      );
    }

    if (stats.totals.tripCount == 0) {
      return RidgeEmptyState(
        icon: Icons.explore_outlined,
        title: 'Brak wycieczek',
        description: state.hasActiveFilters
            ? 'Brak tras dla wybranych filtrów.'
            : 'Nagraj ślad, zaplanuj trasę na mapie albo zaimportuj GPX.',
        actionLabel: state.hasActiveFilters ? 'Wyczyść filtry' : 'Otwórz mapę',
        onAction: state.hasActiveFilters
            ? notifier.clearFilters
            : () => context.go(AppRoutes.map),
      );
    }

    final isWide = MediaQuery.sizeOf(context).width >= 720;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatsKpiGrid(totals: stats.totals, scope: stats.scope),
        const SizedBox(height: 16),
        ActivityBarChart(
          buckets: stats.timeline,
          granularity: stats.timelineGranularity,
          selectedYear: stats.year,
          undatedCount: stats.undatedCount,
          onSelectYear: notifier.setYear,
          onClearYear: stats.year != null ? () => notifier.setYear(null) : null,
        ),
        const SizedBox(height: 16),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: RecordsList(
                  records: stats.records,
                  onOpenRoute: (id) => context.push(AppRoutes.routeDetail(id)),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(child: TagRankingList(tags: stats.tags)),
            ],
          )
        else ...[
          RecordsList(
            records: stats.records,
            onOpenRoute: (id) => context.push(AppRoutes.routeDetail(id)),
          ),
          const SizedBox(height: 16),
          TagRankingList(tags: stats.tags),
        ],
      ],
    );
  }
}
