import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/platform/recorder_service.dart';
import '../../../shared/ui/ui.dart';
import '../../map/state/route_colors_controller.dart';
import '../../navigation/state/active_nav_controller.dart';
import '../../navigation/state/gps_recorder_controller.dart';
import '../state/sync_queue_controller.dart';
import '../widgets/battery_doze_section.dart';
import '../widgets/recording_preset_selector.dart';

/// Field reliability, navigation alerts, synced route colors, and Android Doze
/// configuration screen accessible from `Profil`.
class RecordingSettingsScreen extends ConsumerStatefulWidget {
  const RecordingSettingsScreen({super.key});

  @override
  ConsumerState<RecordingSettingsScreen> createState() =>
      _RecordingSettingsScreenState();
}

class _RecordingSettingsScreenState
    extends ConsumerState<RecordingSettingsScreen>
    with WidgetsBindingObserver {
  RecorderPermissionsSnapshot? _permissions;
  bool _isLoadingPermissions = true;
  bool _isPermissionBusy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_refreshPermissions());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshPermissions());
    }
  }

  Future<void> _refreshPermissions() async {
    if (mounted) setState(() => _isLoadingPermissions = true);
    try {
      final snap = await ref.read(recorderServiceProvider).checkPermissions();
      if (mounted) {
        setState(() {
          _permissions = snap;
          _isLoadingPermissions = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoadingPermissions = false);
    }
  }

  Future<void> _runPermissionAction(Future<Object?> Function() action) async {
    if (_isPermissionBusy) return;
    setState(() => _isPermissionBusy = true);
    try {
      await action();
      final snap = await ref.read(recorderServiceProvider).checkPermissions();
      if (mounted) setState(() => _permissions = snap);
    } finally {
      if (mounted) setState(() => _isPermissionBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final recState = ref.watch(gpsRecorderControllerProvider);
    final navState = ref.watch(activeNavControllerProvider);
    final syncState = ref.watch(syncQueueControllerProvider);
    final routeColors = ref.watch(routeColorsControllerProvider);

    final recNotifier = ref.read(gpsRecorderControllerProvider.notifier);
    final navNotifier = ref.read(activeNavControllerProvider.notifier);
    final syncNotifier = ref.read(syncQueueControllerProvider.notifier);
    final colorNotifier = ref.read(routeColorsControllerProvider.notifier);
    final recorderService = ref.read(recorderServiceProvider);

    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final isAndroid =
        !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

    return Scaffold(
      appBar: AppBar(title: const Text('Nagrywanie i nawigacja')),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(RidgeTokens.spaceLg),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RidgeSectionSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Próbkowanie GPS', style: textTheme.titleMedium),
                        const SizedBox(height: 6),
                        Text(
                          'Określa dokładność zapisu śladu oraz zużycie baterii podczas długich tras.',
                          style: textTheme.bodySmall?.copyWith(
                            color: tokens.inkMuted,
                          ),
                        ),
                        const SizedBox(height: RidgeTokens.spaceMd),
                        RecordingPresetSelector(
                          selected: recState.preset,
                          onChanged: (preset) =>
                              unawaited(recNotifier.setPreset(preset)),
                        ),
                        if (recState.isActive) ...[
                          const SizedBox(height: 10),
                          Text(
                            'Zmiana zacznie obowiązywać od kolejnego nagrania.',
                            style: textTheme.bodySmall?.copyWith(
                              color: tokens.warning,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: RidgeTokens.spaceLg),
                  RidgeSectionSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Nawigacja', style: textTheme.titleMedium),
                        const SizedBox(height: 10),
                        Text(
                          'Próg alarmu zejścia z trasy',
                          style: textTheme.labelMedium?.copyWith(
                            color: tokens.inkSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        OffRouteThresholdSelector(
                          selectedMeters: navState.offRouteThresholdM,
                          onChanged: (meters) => unawaited(
                            navNotifier.setOffRouteThreshold(meters),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Divider(color: tokens.lineSubtle),
                        Material(
                          type: MaterialType.transparency,
                          child: SwitchListTile(
                            value: navState.isWakeLockEnabled,
                            onChanged: (_) =>
                                unawaited(navNotifier.toggleWakeLock()),
                            activeThumbColor: tokens.onAccent,
                            activeTrackColor: tokens.accent,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              'Nie wygaszaj ekranu',
                              style: textTheme.titleSmall,
                            ),
                            subtitle: Text(
                              'Utrzymuje podświetlenie ekranu podczas aktywnej nawigacji.',
                              style: textTheme.bodySmall?.copyWith(
                                color: tokens.inkMuted,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: RidgeTokens.spaceLg),
                  RidgeSectionSurface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Kolory tras na mapie',
                          style: textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Synchronizowane między telefonem a przeglądarką.',
                          style: textTheme.bodySmall?.copyWith(
                            color: tokens.inkMuted,
                          ),
                        ),
                        const SizedBox(height: RidgeTokens.spaceMd),
                        RouteColorPickerSection(
                          planningHex: routeColors.planningHex,
                          displayHex: routeColors.displayHex,
                          onPlanningChanged: (hex) =>
                              unawaited(colorNotifier.setPlanningColor(hex)),
                          onDisplayChanged: (hex) =>
                              unawaited(colorNotifier.setDisplayColor(hex)),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: RidgeTokens.spaceLg),
                  RidgeSectionSurface(
                    padding: const EdgeInsets.symmetric(
                      horizontal: RidgeTokens.spaceLg,
                      vertical: RidgeTokens.spaceSm,
                    ),
                    child: Material(
                      type: MaterialType.transparency,
                      child: SwitchListTile(
                        value: syncState.wifiOnlyPhotos,
                        onChanged: (value) =>
                            unawaited(syncNotifier.setWifiOnlyPhotos(value)),
                        activeThumbColor: tokens.onAccent,
                        activeTrackColor: tokens.accent,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Wysyłaj zdjęcia tylko przez Wi-Fi',
                          style: textTheme.titleSmall,
                        ),
                        subtitle: Text(
                          'Oszczędza transfer komórkowy w górach.',
                          style: textTheme.bodySmall?.copyWith(
                            color: tokens.inkMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: RidgeTokens.spaceLg),
                  BatteryDozeSection(
                    permissions: _permissions,
                    isLoading: _isLoadingPermissions,
                    isBusy: _isPermissionBusy,
                    isAndroid: isAndroid,
                    onRefresh: () => unawaited(_refreshPermissions()),
                    onRequestForegroundLocation: () => unawaited(
                      _runPermissionAction(
                        recorderService.requestForegroundLocation,
                      ),
                    ),
                    onRequestBackgroundLocation: () => unawaited(
                      _runPermissionAction(
                        recorderService.requestBackgroundLocation,
                      ),
                    ),
                    onRequestNotifications: () => unawaited(
                      _runPermissionAction(
                        recorderService.requestNotifications,
                      ),
                    ),
                    onRequestBatteryOptimization: () => unawaited(
                      _runPermissionAction(
                        recorderService.requestIgnoreBatteryOptimizations,
                      ),
                    ),
                    onOpenBatterySettings: () => unawaited(
                      _runPermissionAction(
                        recorderService.openBatteryOptimizationSettings,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
