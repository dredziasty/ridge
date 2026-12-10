import 'package:material_ui/material_ui.dart';

import '../../navigation/model/navigation_models.dart';
import '../../navigation/model/recording_models.dart';
import '../../navigation/widgets/live_elevation_sheet.dart';
import '../../navigation/widgets/recording_cockpit.dart';
import '../../photos/widgets/field_camera_button.dart';
import '../../routes/state/route_planner_controller.dart';
import '../../routes/widgets/planner_toolbar.dart';
import '../state/map_view_state.dart';
import 'map_attribution_pill.dart';
import 'map_hud_controls.dart';

/// Bottom floating HUD cluster and docked sheets for `MapScreen`:
/// coordinates Recording, Field Camera, Route Planner trigger/toolbar,
/// Attribution, Map HUD Controls, and Live Elevation Sheet without overlap.
class MapBottomHud extends StatelessWidget {
  const MapBottomHud({
    super.key,
    required this.mapState,
    required this.activeNav,
    required this.recState,
    required this.plannerState,
    this.displayRouteColor,
    this.planningRouteColor,
    required this.onOpenLayers,
    required this.onResetNorth,
    required this.onCycleTracking,
    required this.onStartRecording,
    required this.onOpenRecordingSettings,
    required this.onPauseRecording,
    required this.onResumeRecording,
    required this.onStopRecording,
    required this.onCaptureFieldPhoto,
    required this.onEnterPlanning,
    required this.onPlannerUndo,
    required this.onPlannerReverse,
    required this.onPlannerClear,
    required this.onPlannerClose,
    required this.onPlannerSave,
    required this.onToggleElevationSheet,
    required this.onElevationScrubChanged,
  });

  final MapViewState mapState;
  final ActiveNavState activeNav;
  final RecordingState recState;
  final RoutePlannerState plannerState;
  final Color? displayRouteColor;
  final Color? planningRouteColor;
  final VoidCallback onOpenLayers;
  final VoidCallback onResetNorth;
  final VoidCallback onCycleTracking;
  final VoidCallback onStartRecording;
  final VoidCallback onOpenRecordingSettings;
  final VoidCallback onPauseRecording;
  final VoidCallback onResumeRecording;
  final VoidCallback onStopRecording;
  final VoidCallback onCaptureFieldPhoto;
  final VoidCallback onEnterPlanning;
  final VoidCallback onPlannerUndo;
  final VoidCallback onPlannerReverse;
  final VoidCallback onPlannerClear;
  final VoidCallback onPlannerClose;
  final VoidCallback onPlannerSave;
  final VoidCallback onToggleElevationSheet;
  final ValueChanged<double?> onElevationScrubChanged;

  @override
  Widget build(BuildContext context) {
    final isNavigating = activeNav.isActive && activeNav.progress != null;
    final isPlanning = plannerState.isActive;
    final showFieldCamera = (recState.isActive || isNavigating) && !isPlanning;
    final showPlannerTrigger =
        !recState.isActive && !isNavigating && !isPlanning;
    final hasDockedSheet = isNavigating || isPlanning;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(12, 0, 12, hasDockedSheet ? 10 : 12),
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
                      if (showFieldCamera) ...[
                        FieldCameraButton(onPressed: onCaptureFieldPhoto),
                        const SizedBox(height: 10),
                      ],
                      if (showPlannerTrigger) ...[
                        PlannerStartButton(onPressed: onEnterPlanning),
                        const SizedBox(height: 10),
                      ],
                      if (!isPlanning) ...[
                        if (recState.isActive)
                          RecordingCockpit(
                            state: recState,
                            onPause: onPauseRecording,
                            onResume: onResumeRecording,
                            onStop: onStopRecording,
                          )
                        else
                          RecordingStartButton(
                            onPressed: onStartRecording,
                            onLongPress: onOpenRecordingSettings,
                          ),
                        const SizedBox(height: 8),
                      ],
                      MapAttributionPill(
                        attribution: mapState.activeBasemap?.attribution ?? '',
                        onTap: onOpenLayers,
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
                onOpenLayers: onOpenLayers,
                onResetNorth: onResetNorth,
                onCycleTracking: onCycleTracking,
              ),
            ],
          ),
        ),
        if (isPlanning)
          Align(
            alignment: Alignment.bottomCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: SizedBox(
                width: double.infinity,
                child: PlannerToolbar(
                  state: plannerState,
                  routeColor: planningRouteColor,
                  onUndo: onPlannerUndo,
                  onReverse: onPlannerReverse,
                  onClear: onPlannerClear,
                  onClose: onPlannerClose,
                  onSave: onPlannerSave,
                ),
              ),
            ),
          )
        else if (isNavigating)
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
                  routeColor: displayRouteColor,
                  onToggleExpanded: onToggleElevationSheet,
                  onScrubChanged: onElevationScrubChanged,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
