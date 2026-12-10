import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../app/theme_mode_provider.dart';
import '../../../shared/ui/ui.dart';
import '../../auth/model/auth_models.dart';
import '../../auth/state/auth_controller.dart';
import '../../map/state/offline_pack_manager.dart';
import '../../navigation/state/active_nav_controller.dart';
import '../../navigation/state/gps_recorder_controller.dart';
import '../../photos/model/photo_models.dart';
import '../../updates/state/update_controller.dart';
import '../../updates/widgets/update_section_card.dart';
import '../state/sync_queue_controller.dart';
import '../widgets/profile_nav_entry_card.dart';
import '../widgets/theme_selector_card.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final isOffline =
        ref.read(authControllerProvider).connectionMode ==
        ConnectionMode.offlineCached;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Wylogować się?'),
          content: Text(
            isOffline
                ? 'Jesteś offline. Ponowne logowanie będzie wymagać połączenia z serwerem.'
                : 'Zostaniesz wylogowany z tego urządzenia.',
          ),
          actions: [
            RidgeGhostButton(
              label: 'Anuluj',
              onPressed: () => Navigator.of(dialogContext).pop(false),
            ),
            RidgeDangerButton(
              label: 'Wyloguj',
              fullWidth: false,
              solid: true,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final offlineState = ref.watch(offlinePackManagerProvider);
    final syncState = ref.watch(syncQueueControllerProvider);
    final recPreset = ref.watch(
      gpsRecorderControllerProvider.select((s) => s.preset),
    );
    final offRouteM = ref.watch(
      activeNavControllerProvider.select((s) => s.offRouteThresholdM),
    );
    final installedInfo = ref.watch(
      updateControllerProvider.select((state) => state.installedInfo),
    );
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    final user = auth.user;
    final server = auth.serverConfig;

    final isOfflineCached = auth.connectionMode == ConnectionMode.offlineCached;

    return Scaffold(
      appBar: AppBar(title: const RidgeAppBarTitle('Profil')),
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
                        Row(
                          children: [
                            Container(
                              width: 52,
                              height: 52,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: tokens.elevated,
                                borderRadius: BorderRadius.circular(
                                  RidgeTokens.radiusMd,
                                ),
                                border: Border.all(color: tokens.line),
                              ),
                              child: Text(
                                user?.initials ?? 'R',
                                style: tokens.telemetryStyle(
                                  fontSize: 16,
                                  color: tokens.ink,
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    user?.effectiveName ?? 'Użytkownik',
                                    style: textTheme.titleLarge,
                                  ),
                                  if (user != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      '@${user.username}',
                                      style: tokens.telemetryStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: tokens.inkMuted,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (user != null || isOfflineCached) ...[
                          const SizedBox(height: 14),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              if (user != null)
                                RidgeStatusPill(
                                  label: user.role.polishLabel,
                                  tone: user.role == UserRole.admin
                                      ? RidgeTone.info
                                      : RidgeTone.neutral,
                                  icon: user.role == UserRole.admin
                                      ? Icons.shield_outlined
                                      : Icons.person_outline_rounded,
                                ),
                              if (isOfflineCached)
                                const RidgeStatusPill(
                                  label: 'Offline',
                                  tone: RidgeTone.warning,
                                ),
                            ],
                          ),
                        ],
                        if (isOfflineCached) ...[
                          const SizedBox(height: 14),
                          RidgeSecondaryButton(
                            label: 'Połącz ponownie',
                            icon: Icons.refresh_rounded,
                            isLoading: auth.isRefreshingSession,
                            fullWidth: true,
                            onPressed: () => ref
                                .read(authControllerProvider.notifier)
                                .refreshSession(),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (server != null) ...[
                    const SizedBox(height: RidgeTokens.spaceLg),
                    RidgeSectionSurface(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Serwer', style: textTheme.titleMedium),
                          const SizedBox(height: 6),
                          SelectableText(
                            server.displayUrl,
                            style: tokens.telemetryStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: tokens.inkSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: RidgeTokens.spaceLg),
                  ThemeSelectorCard(
                    selectedMode: themeMode,
                    onChanged: (mode) =>
                        ref.read(themeModeProvider.notifier).setThemeMode(mode),
                  ),
                  const SizedBox(height: RidgeTokens.spaceLg),
                  ProfileNavEntryCard(
                    title: 'Nagrywanie i nawigacja',
                    subtitle:
                        '${recPreset.polishLabel} · alarm ${offRouteM.round()} m',
                    onTap: () => context.push(AppRoutes.recordingSettings),
                  ),
                  const SizedBox(height: RidgeTokens.spaceLg),
                  ProfileNavEntryCard(
                    title: 'Mapy offline',
                    subtitle: offlineState.readyCount == 0
                        ? 'Brak pobranych korytarzy tras'
                        : '${offlineState.readyCount} ${offlineState.readyCount == 1 ? 'pakiet' : (offlineState.readyCount <= 4 ? 'pakiety' : 'pakietów')} · ${offlineState.formattedTotalSize}',
                    monospaceSubtitle: offlineState.readyCount > 0,
                    onTap: () => context.push(AppRoutes.offlinePacks),
                  ),
                  const SizedBox(height: RidgeTokens.spaceLg),
                  ProfileNavEntryCard(
                    title: 'Kolejka synchronizacji',
                    subtitle: _formatSyncSubtitle(syncState),
                    monospaceSubtitle: !syncState.isEmpty,
                    onTap: () => context.push(AppRoutes.syncQueue),
                  ),
                  const SizedBox(height: RidgeTokens.spaceLg),
                  const UpdateSectionCard(),
                  const SizedBox(height: RidgeTokens.spaceLg),
                  RidgeDangerButton(
                    label: 'Wyloguj',
                    icon: Icons.logout_rounded,
                    isLoading: auth.isLoggingOut,
                    onPressed: () => _confirmLogout(context, ref),
                  ),
                  const SizedBox(height: RidgeTokens.spaceXl),
                  Text(
                    'Ridge ${installedInfo.displayVersion}',
                    textAlign: TextAlign.center,
                    style: tokens.telemetryStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: tokens.inkMuted,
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

  static String _formatSyncSubtitle(SyncQueueState state) {
    if (state.isEmpty) return 'Wszystko wysłane';
    final parts = <String>[];
    final routes = state.pendingRoutes.length;
    if (routes > 0) {
      parts.add(
        routes == 1
            ? '1 trasa'
            : (routes <= 4 ? '$routes trasy' : '$routes tras'),
      );
    }
    final photos = state.pendingPhotos.length;
    if (photos > 0) {
      parts.add(formatPhotoCountPolish(photos));
    }
    return parts.join(' · ');
  }
}
