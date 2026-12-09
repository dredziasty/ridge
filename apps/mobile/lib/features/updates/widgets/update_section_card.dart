import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/ui/ui.dart';
import '../model/update_models.dart';
import '../state/update_controller.dart';

/// Profile card showing installed version, self-hosted update status, changelog,
/// download progress with SHA-256 verification, and Android installer handoff.
class UpdateSectionCard extends ConsumerWidget {
  const UpdateSectionCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final update = ref.watch(updateControllerProvider);
    final controller = ref.read(updateControllerProvider.notifier);
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;

    final installed = update.installedInfo;
    final release = update.latestRelease;
    final artifact = update.selectedArtifact;
    final hasUpdate = update.hasAvailableUpdate && release != null;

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
                    Text(
                      'Aktualizacja aplikacji',
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Zainstalowano v${installed.displayVersion}',
                      style: tokens.telemetryStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: tokens.inkMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _statusPill(update),
            ],
          ),
          if (hasUpdate && artifact != null) ...[
            const SizedBox(height: RidgeTokens.spaceMd),
            DecoratedBox(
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
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Nowa wersja v${release.versionName}',
                            style: textTheme.titleSmall,
                          ),
                        ),
                        Text(
                          '${artifact.abi} · ${formatUpdateSize(artifact.sizeBytes)}',
                          style: tokens.telemetryStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: tokens.inkMuted,
                          ),
                        ),
                      ],
                    ),
                    if (release.changelog.trim().isNotEmpty) ...[
                      const SizedBox(height: RidgeTokens.spaceSm),
                      Text(
                        release.changelog.trim(),
                        style: textTheme.bodyMedium?.copyWith(
                          color: tokens.inkSecondary,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
          if (update.status == UpdateStatus.downloading ||
              update.status == UpdateStatus.verifying) ...[
            const SizedBox(height: RidgeTokens.spaceMd),
            _ProgressSection(update: update),
            const SizedBox(height: RidgeTokens.spaceSm),
            if (update.status == UpdateStatus.downloading)
              RidgeGhostButton(
                label: 'Anuluj pobieranie',
                icon: Icons.close_rounded,
                onPressed: controller.cancelDownload,
              ),
          ],
          if (update.message != null) ...[
            const SizedBox(height: RidgeTokens.spaceMd),
            RidgeInlineBanner(
              message: update.message!,
              tone: _bannerTone(update.status),
            ),
          ],
          const SizedBox(height: RidgeTokens.spaceMd),
          _buildActions(update, controller),
        ],
      ),
    );
  }

  Widget _statusPill(UpdateState update) {
    if (update.status == UpdateStatus.upToDate) {
      return const RidgeStatusPill(label: 'Aktualna', tone: RidgeTone.success);
    }
    if (update.status == UpdateStatus.permissionRequired) {
      return const RidgeStatusPill(
        label: 'Wymagana zgoda',
        tone: RidgeTone.warning,
      );
    }
    if (update.hasAvailableUpdate && update.latestRelease != null) {
      return RidgeStatusPill(
        label: 'v${update.latestRelease!.versionName}',
        tone: RidgeTone.accent,
        icon: Icons.system_update_rounded,
      );
    }
    return const RidgeStatusPill(label: 'Android APK', tone: RidgeTone.neutral);
  }

  RidgeTone _bannerTone(UpdateStatus status) {
    return switch (status) {
      UpdateStatus.error => RidgeTone.danger,
      UpdateStatus.permissionRequired => RidgeTone.warning,
      UpdateStatus.upToDate || UpdateStatus.readyToInstall => RidgeTone.success,
      _ => RidgeTone.info,
    };
  }

  Widget _buildActions(UpdateState update, UpdateController controller) {
    if (update.status == UpdateStatus.downloading ||
        update.status == UpdateStatus.verifying) {
      return const SizedBox.shrink();
    }

    if (update.status == UpdateStatus.permissionRequired) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          RidgePrimaryButton(
            label: 'Otwórz ustawienia Androida',
            icon: Icons.settings_outlined,
            onPressed: controller.openInstallPermissionSettings,
          ),
          const SizedBox(height: RidgeTokens.spaceSm),
          RidgeSecondaryButton(
            label: 'Zainstaluj pobrany plik',
            icon: Icons.install_mobile_rounded,
            fullWidth: true,
            onPressed: controller.installDownloadedApk,
          ),
        ],
      );
    }

    if (update.status == UpdateStatus.readyToInstall) {
      return RidgePrimaryButton(
        label: 'Uruchom instalator ponownie',
        icon: Icons.install_mobile_rounded,
        onPressed: controller.installDownloadedApk,
      );
    }

    if (update.hasAvailableUpdate && update.selectedArtifact != null) {
      return RidgePrimaryButton(
        label: 'Pobierz i zainstaluj',
        icon: Icons.download_rounded,
        onPressed: controller.downloadAndInstall,
      );
    }

    return RidgeSecondaryButton(
      label: 'Sprawdź aktualizacje',
      icon: Icons.refresh_rounded,
      isLoading: update.status == UpdateStatus.checking,
      fullWidth: true,
      onPressed: update.isSupportedPlatform
          ? () => controller.checkForUpdates(force: true)
          : null,
    );
  }
}

class _ProgressSection extends StatelessWidget {
  const _ProgressSection({required this.update});

  final UpdateState update;

  @override
  Widget build(BuildContext context) {
    final tokens = context.ridgeTokens;
    final isVerifying = update.status == UpdateStatus.verifying;
    final progress = isVerifying ? null : update.downloadProgress;
    final pct = progress != null ? '${(progress * 100).round()}%' : '';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isVerifying
                    ? 'Weryfikowanie sumy SHA-256…'
                    : 'Pobieranie: ${formatUpdateSize(update.downloadedBytes)} / '
                          '${formatUpdateSize(update.totalBytes)}',
                style: tokens.telemetryStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: tokens.inkSecondary,
                ),
              ),
            ),
            if (pct.isNotEmpty)
              Text(
                pct,
                style: tokens.telemetryStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: tokens.ink,
                ),
              ),
          ],
        ),
        const SizedBox(height: RidgeTokens.spaceSm),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 6,
            backgroundColor: tokens.elevated,
            valueColor: AlwaysStoppedAnimation<Color>(tokens.accent),
          ),
        ),
      ],
    );
  }
}
