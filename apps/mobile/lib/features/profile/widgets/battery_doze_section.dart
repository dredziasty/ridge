import 'package:material_ui/material_ui.dart';

import '../../../shared/platform/recorder_contract.dart';
import '../../../shared/ui/ui.dart';

/// Live background-GPS permissions, Android Doze battery-exemption check,
/// battery settings deep link, and concise OEM background guidance.
class BatteryDozeSection extends StatelessWidget {
  const BatteryDozeSection({
    super.key,
    required this.permissions,
    required this.isLoading,
    required this.isBusy,
    required this.isAndroid,
    required this.onRefresh,
    required this.onRequestForegroundLocation,
    required this.onRequestBackgroundLocation,
    required this.onRequestNotifications,
    required this.onRequestBatteryOptimization,
    required this.onOpenBatterySettings,
  });

  final RecorderPermissionsSnapshot? permissions;
  final bool isLoading;
  final bool isBusy;
  final bool isAndroid;
  final VoidCallback onRefresh;
  final VoidCallback onRequestForegroundLocation;
  final VoidCallback onRequestBackgroundLocation;
  final VoidCallback onRequestNotifications;
  final VoidCallback onRequestBatteryOptimization;
  final VoidCallback onOpenBatterySettings;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final perms = permissions;
    final allReady =
        perms != null &&
        (isAndroid
            ? perms.foregroundLocation &&
                  perms.backgroundLocation &&
                  perms.notifications &&
                  perms.ignoringBatteryOptimizations
            : perms.foregroundLocation && perms.backgroundLocation);

    return RidgeSectionSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Bateria i praca w tle', style: textTheme.titleMedium),
                    if (perms != null) ...[
                      const SizedBox(height: 6),
                      RidgeStatusPill(
                        label: allReady
                            ? 'Gotowe do pracy w tle'
                            : 'Wymaga uprawnień',
                        icon: allReady
                            ? Icons.check_circle_outline_rounded
                            : Icons.warning_amber_rounded,
                        tone: allReady ? RidgeTone.success : RidgeTone.warning,
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: isLoading || isBusy ? null : onRefresh,
                tooltip: 'Odśwież status uprawnień',
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(Icons.refresh_rounded, color: tokens.inkSecondary),
              ),
            ],
          ),
          const SizedBox(height: RidgeTokens.spaceMd),
          if (isLoading && perms == null) ...[
            const RidgeSkeletonBox(height: 48),
            const SizedBox(height: 8),
            const RidgeSkeletonBox(height: 48),
          ] else if (perms != null) ...[
            DecoratedBox(
              decoration: BoxDecoration(
                color: tokens.elevated,
                borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
                border: Border.all(color: tokens.lineSubtle),
              ),
              child: Padding(
                padding: const EdgeInsets.all(RidgeTokens.spaceXs),
                child: Column(
                  children: [
                    _ReadinessRow(
                      label: 'Lokalizacja GPS',
                      granted: perms.foregroundLocation,
                      busy: isBusy,
                      onRequest: onRequestForegroundLocation,
                    ),
                    const SizedBox(height: RidgeTokens.spaceXs),
                    _ReadinessRow(
                      label: 'Lokalizacja w tle',
                      granted: perms.backgroundLocation,
                      busy: isBusy,
                      enabled: perms.foregroundLocation,
                      onRequest: onRequestBackgroundLocation,
                    ),
                    if (isAndroid) ...[
                      const SizedBox(height: RidgeTokens.spaceXs),
                      _ReadinessRow(
                        label: 'Powiadomienia',
                        granted: perms.notifications,
                        busy: isBusy,
                        onRequest: onRequestNotifications,
                      ),
                      const SizedBox(height: RidgeTokens.spaceXs),
                      _ReadinessRow(
                        label: 'Bez ograniczeń baterii',
                        granted: perms.ignoringBatteryOptimizations,
                        busy: isBusy,
                        onRequest: onRequestBatteryOptimization,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          if (isAndroid) ...[
            const SizedBox(height: RidgeTokens.spaceMd),
            RidgeSecondaryButton(
              label: 'Otwórz ustawienia baterii',
              icon: Icons.battery_saver_outlined,
              fullWidth: true,
              onPressed: isBusy ? null : onOpenBatterySettings,
            ),
            const SizedBox(height: RidgeTokens.spaceMd),
            const _OemDozeGuide(),
          ] else ...[
            const SizedBox(height: RidgeTokens.spaceMd),
            Text(
              'Na iOS wybierz w Ustawieniach systemu: Ridge · Lokalizacja · Zawsze, aby ślad GPS nagrywał się przy zablokowanym ekranie.',
              style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class _ReadinessRow extends StatelessWidget {
  const _ReadinessRow({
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

class _OemDozeGuide extends StatelessWidget {
  const _OemDozeGuide();

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    const vendors = <(String, String)>[
      (
        'Samsung',
        'Aplikacje · Ridge · Bateria · Bez ograniczeń (wyłącz usypianie w tle).',
      ),
      (
        'Xiaomi / HyperOS',
        'Oszczędzanie baterii · Bez ograniczeń oraz włącz Autostart w tle.',
      ),
      (
        'Pixel / Android',
        'Informacje o aplikacji · Bateria · Zezwalaj na działanie w tle.',
      ),
    ];

    return DecoratedBox(
      decoration: BoxDecoration(
        color: tokens.elevated,
        borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
        border: Border.all(color: tokens.lineSubtle),
      ),
      child: Padding(
        padding: const EdgeInsets.all(RidgeTokens.spaceMd),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Ochrona przed usypianiem GPS',
              style: textTheme.labelMedium?.copyWith(
                color: tokens.inkSecondary,
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < vendors.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              Text.rich(
                TextSpan(
                  style: textTheme.bodySmall?.copyWith(
                    color: tokens.inkMuted,
                    height: 1.35,
                  ),
                  children: [
                    TextSpan(
                      text: '${vendors[i].$1}: ',
                      style: textTheme.bodySmall?.copyWith(
                        color: tokens.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextSpan(text: vendors[i].$2),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
