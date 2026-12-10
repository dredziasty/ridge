import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../../navigation/model/navigation_models.dart';
import '../../navigation/model/recording_models.dart';
import '../../navigation/widgets/nav_hud_bar.dart';
import '../../navigation/widgets/off_route_banner.dart';
import '../model/map_models.dart';
import 'map_search_pill.dart';

/// Top floating overlay stack on `MapScreen`: switches cleanly between
/// active navigation (`NavHudBar` + exception-only `OffRouteBanner`) and
/// browse mode (`MapSearchPill` + optional `ActiveRouteOverlayPill`).
class MapTopOverlay extends StatelessWidget {
  const MapTopOverlay({
    super.key,
    required this.searchSheetOpen,
    required this.activeNav,
    required this.selectedPlace,
    required this.activeRouteOverlay,
    required this.locationNotice,
    required this.needsSettingsAction,
    required this.configError,
    required this.hasMapConfig,
    required this.onTapSearch,
    required this.onClearPlace,
    required this.onOpenRouteDetail,
    required this.onClearRouteOverlay,
    required this.onToggleWakeLock,
    required this.onStopNavigation,
    required this.onToggleOffRouteMute,
    required this.onFocusOffRouteReturn,
    required this.onLocationNoticeAction,
    required this.onRetryMapConfig,
    this.recoveredSession,
    this.onOpenRecoveredSession,
    this.plannerError,
    this.onDismissPlannerError,
  });

  final bool searchSheetOpen;
  final ActiveNavState activeNav;
  final PlaceResult? selectedPlace;
  final MapRouteOverlay? activeRouteOverlay;
  final String? locationNotice;
  final bool needsSettingsAction;
  final String? configError;
  final bool hasMapConfig;
  final VoidCallback onTapSearch;
  final VoidCallback onClearPlace;
  final VoidCallback onOpenRouteDetail;
  final VoidCallback onClearRouteOverlay;
  final VoidCallback onToggleWakeLock;
  final VoidCallback onStopNavigation;
  final VoidCallback onToggleOffRouteMute;
  final VoidCallback onFocusOffRouteReturn;
  final VoidCallback onLocationNoticeAction;
  final VoidCallback onRetryMapConfig;
  final RecoveredRecordingSession? recoveredSession;
  final VoidCallback? onOpenRecoveredSession;
  final String? plannerError;
  final VoidCallback? onDismissPlannerError;

  Widget _centered(Widget child) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isNavigating = activeNav.isActive && activeNav.progress != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (isNavigating) ...[
          _centered(
            NavHudBar(
              progress: activeNav.progress!,
              isWakeLockEnabled: activeNav.isWakeLockEnabled,
              onToggleWakeLock: onToggleWakeLock,
              onStopNavigation: onStopNavigation,
            ),
          ),
          if (activeNav.offRoute.isOffRoute) ...[
            const SizedBox(height: 8),
            _centered(
              OffRouteBanner(
                offRoute: activeNav.offRoute,
                userHeadingDegrees: activeNav.userHeadingDegrees,
                onToggleMute: onToggleOffRouteMute,
                onTapFocusReturn: onFocusOffRouteReturn,
              ),
            ),
          ],
        ] else if (!searchSheetOpen) ...[
          _centered(
            MapSearchPill(
              selectedPlace: selectedPlace,
              onTapSearch: onTapSearch,
              onClearPlace: onClearPlace,
            ),
          ),
          if (activeRouteOverlay != null) ...[
            const SizedBox(height: 8),
            _centered(
              ActiveRouteOverlayPill(
                overlay: activeRouteOverlay!,
                onOpenDetail: onOpenRouteDetail,
                onClear: onClearRouteOverlay,
              ),
            ),
          ],
        ],
        if (plannerError != null) ...[
          const SizedBox(height: 10),
          _centered(
            RidgeInlineBanner(
              message: plannerError!,
              tone: RidgeTone.warning,
              opaqueBackdrop: true,
              actionLabel: onDismissPlannerError != null ? 'Zamknij' : null,
              onAction: onDismissPlannerError,
            ),
          ),
        ],
        if (recoveredSession != null && onOpenRecoveredSession != null) ...[
          const SizedBox(height: 10),
          _centered(
            RidgeInlineBanner(
              message:
                  'Przerwane nagrywanie (${(recoveredSession!.distanceM / 1000.0).toStringAsFixed(2)} km)',
              tone: RidgeTone.warning,
              opaqueBackdrop: true,
              actionLabel: 'Otwórz',
              onAction: onOpenRecoveredSession,
            ),
          ),
        ],
        if (locationNotice != null) ...[
          const SizedBox(height: 10),
          _centered(
            RidgeInlineBanner(
              message: locationNotice!,
              tone: RidgeTone.warning,
              opaqueBackdrop: true,
              actionLabel: needsSettingsAction ? 'Ustawienia' : 'Zamknij',
              onAction: onLocationNoticeAction,
            ),
          ),
        ] else if (configError != null && !hasMapConfig) ...[
          const SizedBox(height: 10),
          _centered(
            RidgeInlineBanner(
              message: configError!,
              tone: RidgeTone.warning,
              opaqueBackdrop: true,
              actionLabel: 'Ponów',
              onAction: onRetryMapConfig,
            ),
          ),
        ],
      ],
    );
  }
}
