import 'package:material_ui/material_ui.dart';

import '../../../shared/platform/recorder_contract.dart';
import '../../../shared/ui/ui.dart';
import '../model/recording_models.dart';

/// Guided Android permission and sampling-preset modal shown before recording
/// when required background-GPS permissions are not yet granted.
class RecordingPermissionsSheet extends StatefulWidget {
  const RecordingPermissionsSheet({
    super.key,
    required this.initialPermissions,
    required this.initialPreset,
    required this.onCheckPermissions,
    required this.onRequestForegroundLocation,
    required this.onRequestBackgroundLocation,
    required this.onRequestNotifications,
    required this.onRequestBatteryOptimization,
  });

  final RecorderPermissionsSnapshot initialPermissions;
  final RecordingPreset initialPreset;
  final Future<RecorderPermissionsSnapshot> Function() onCheckPermissions;
  final Future<bool> Function() onRequestForegroundLocation;
  final Future<bool> Function() onRequestBackgroundLocation;
  final Future<bool> Function() onRequestNotifications;
  final Future<bool> Function() onRequestBatteryOptimization;

  @override
  State<RecordingPermissionsSheet> createState() =>
      _RecordingPermissionsSheetState();
}

class _RecordingPermissionsSheetState extends State<RecordingPermissionsSheet> {
  late RecorderPermissionsSnapshot _perms;
  late RecordingPreset _preset;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _perms = widget.initialPermissions;
    _preset = widget.initialPreset;
  }

  Future<void> _runRequest(Future<bool> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      final refreshed = await widget.onCheckPermissions();
      if (mounted) setState(() => _perms = refreshed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return RidgeBottomSheetShell(
      title: 'Nagrywanie GPS',
      maxHeightFactor: 0.85,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PresetSegmentedTrack(
              selected: _preset,
              onChanged: (next) => setState(() => _preset = next),
            ),
            const SizedBox(height: 16),
            Text(
              'Uprawnienia',
              style: textTheme.labelMedium?.copyWith(
                color: tokens.inkSecondary,
              ),
            ),
            const SizedBox(height: 8),
            Material(
              color: tokens.elevated,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
                side: BorderSide(color: tokens.lineSubtle),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(RidgeTokens.spaceXs),
                child: Column(
                  children: [
                    _PermissionRow(
                      label: 'Lokalizacja GPS',
                      granted: _perms.foregroundLocation,
                      busy: _busy,
                      onRequest: () =>
                          _runRequest(widget.onRequestForegroundLocation),
                    ),
                    const SizedBox(height: RidgeTokens.spaceXs),
                    _PermissionRow(
                      label: 'Lokalizacja w tle',
                      granted: _perms.backgroundLocation,
                      busy: _busy,
                      enabled: _perms.foregroundLocation,
                      onRequest: () =>
                          _runRequest(widget.onRequestBackgroundLocation),
                    ),
                    const SizedBox(height: RidgeTokens.spaceXs),
                    _PermissionRow(
                      label: 'Powiadomienia',
                      granted: _perms.notifications,
                      busy: _busy,
                      onRequest: () =>
                          _runRequest(widget.onRequestNotifications),
                    ),
                    const SizedBox(height: RidgeTokens.spaceXs),
                    _PermissionRow(
                      label: 'Bez ograniczeń baterii',
                      granted: _perms.ignoringBatteryOptimizations,
                      busy: _busy,
                      onRequest: () =>
                          _runRequest(widget.onRequestBatteryOptimization),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            RidgePrimaryButton(
              label: 'Rozpocznij nagrywanie',
              icon: Icons.fiber_manual_record_rounded,
              onPressed: _perms.canStart && !_busy
                  ? () => Navigator.of(context).pop(_preset)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _PresetSegmentedTrack extends StatelessWidget {
  const _PresetSegmentedTrack({
    required this.selected,
    required this.onChanged,
  });

  final RecordingPreset selected;
  final ValueChanged<RecordingPreset> onChanged;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.elevated,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        border: Border.all(color: tokens.lineSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Row(
          children: [
            for (final preset in RecordingPreset.values)
              Expanded(
                child: Material(
                  color: selected == preset
                      ? tokens.accentSoft
                      : Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
                    side: selected == preset
                        ? BorderSide(
                            color: tokens.accent.withValues(alpha: 0.55),
                          )
                        : BorderSide.none,
                  ),
                  child: InkWell(
                    onTap: () => onChanged(preset),
                    borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 52),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 8,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              preset.polishLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.labelMedium?.copyWith(
                                fontWeight: selected == preset
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: selected == preset
                                    ? tokens.ink
                                    : tokens.inkSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                preset.specLabel,
                                maxLines: 1,
                                style: tokens.telemetryStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w500,
                                  color: selected == preset
                                      ? tokens.inkSecondary
                                      : tokens.inkMuted,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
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

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.label,
    required this.granted,
    required this.busy,
    required this.onRequest,
    this.enabled = true,
  });

  final String label;
  final bool granted;
  final bool busy;
  final bool enabled;
  final VoidCallback onRequest;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        child: Row(
          children: [
            Icon(
              granted
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              size: 20,
              color: granted ? tokens.success : tokens.inkMuted,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: textTheme.titleSmall?.copyWith(
                  color: enabled ? tokens.ink : tokens.inkMuted,
                ),
              ),
            ),
            if (!granted)
              OutlinedButton(
                onPressed: enabled && !busy ? onRequest : null,
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  backgroundColor: tokens.surface,
                  foregroundColor: tokens.accent,
                  disabledForegroundColor: tokens.inkMuted,
                  side: BorderSide(
                    color: enabled && !busy
                        ? tokens.accent.withValues(alpha: 0.55)
                        : tokens.line,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(RidgeTokens.radiusSm),
                  ),
                  textStyle: textTheme.labelLarge,
                ),
                child: const Text('Włącz'),
              ),
          ],
        ),
      ),
    );
  }
}
