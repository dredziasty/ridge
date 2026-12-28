import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../shared/api/api_error.dart';
import '../../../shared/geo/distance.dart';
import '../../../shared/ui/ui.dart';
import '../../map/state/map_controller.dart';
import '../../routes/model/route_detail_models.dart';
import '../model/photo_models.dart';
import '../screens/photo_lightbox_screen.dart';
import '../state/photo_upload_queue.dart';
import '../state/route_photos_controller.dart';
import 'gpx_match_dialog.dart';
import 'photo_pin_picker_sheet.dart';

/// Shared UI action helpers for route photos used by both `RoutePhotosSectionConnector`
/// and `RoutePhotosGalleryScreen` (camera, gallery picker, GPX match, and Lightbox).
abstract final class RoutePhotoActions {
  static Future<void> addFromCamera(
    BuildContext context,
    WidgetRef ref,
    String routeId,
  ) async {
    try {
      final fix = ref.read(mapControllerProvider).latestFix;
      final added = await ref
          .read(routePhotosControllerProvider(routeId).notifier)
          .captureFromCamera(lon: fix?.longitude, lat: fix?.latitude);
      if (added > 0 && context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Dodano zdjęcie.')));
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nie udało się zrobić zdjęcia.')),
        );
      }
    }
  }

  static Future<void> addFromGallery(
    BuildContext context,
    WidgetRef ref,
    String routeId,
  ) async {
    try {
      final added = await ref
          .read(routePhotosControllerProvider(routeId).notifier)
          .pickFromGallery();
      if (added > 0 && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Dodano: ${formatPhotoCountPolish(added)}.')),
        );
      }
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Nie udało się wybrać zdjęć.')),
        );
      }
    }
  }

  static Future<void> openGpxMatch(
    BuildContext context,
    WidgetRef ref,
    String routeId,
  ) async {
    final opts = await showModalBottomSheet<GpxMatchOptions>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const GpxMatchSheet(),
    );
    if (opts == null || !context.mounted) return;
    try {
      final res = await ref
          .read(routePhotosControllerProvider(routeId).notifier)
          .matchPhotosToGpx(
            timeOffsetSecs: opts.timeOffsetSecs,
            overwriteGpxMatches: opts.overwriteGpxMatches,
          );
      if (context.mounted) {
        final msg = res.matchedCount > 0
            ? 'Dopasowano: ${formatPhotoCountPolish(res.matchedCount)}.'
            : 'Brak nowych dopasowań GPX.';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(msg)));
      }
    } on ApiError catch (err) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(err.userMessage)));
      }
    }
  }

  static void showAddPickerSheet(
    BuildContext context, {
    required VoidCallback onAddCamera,
    required VoidCallback onAddGallery,
  }) {
    final tokens = context.ridgeTokens;
    final textTheme = Theme.of(context).textTheme;
    var handled = false;
    void selectAction(BuildContext sheetCtx, VoidCallback action) {
      if (handled) return;
      handled = true;
      Navigator.of(sheetCtx).pop();
      action();
    }

    showModalBottomSheet<void>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => RidgeBottomSheetShell(
        title: 'Dodaj zdjęcia',
        maxHeightFactor: 0.45,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _AddPickerRow(
                icon: Icons.photo_camera_outlined,
                label: 'Zrób zdjęcie aparatem',
                tokens: tokens,
                textTheme: textTheme,
                onTap: () => selectAction(sheetCtx, onAddCamera),
              ),
              const SizedBox(height: 4),
              _AddPickerRow(
                icon: Icons.photo_library_outlined,
                label: 'Wybierz z galerii',
                tokens: tokens,
                textTheme: textTheme,
                onTap: () => selectAction(sheetCtx, onAddGallery),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static void openLightbox(
    BuildContext context,
    WidgetRef ref, {
    required SavedRoute route,
    required String styleJson,
    required List<RoutePhoto> photos,
    required List<PendingPhotoUploadItem> pending,
    required Map<String, String> imageHeaders,
    required int initialIndex,
  }) {
    final entries = <LightboxPhotoEntry>[
      for (final p in photos) LightboxPhotoEntry.server(p),
      for (final q in pending) LightboxPhotoEntry.local(q),
    ];
    if (entries.isEmpty) return;

    Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (routeCtx) => PhotoLightboxScreen(
          entries: entries,
          initialIndex: initialIndex,
          imageHeaders: imageHeaders,
          canEdit: route.canEdit,
          onShowOnMap: (GeoCoord coord) {
            ref
                .read(mapControllerProvider.notifier)
                .flyToCoord(coord, zoom: 16);
            Navigator.of(routeCtx).popUntil((r) => r.isFirst);
            context.go(AppRoutes.map);
          },
          onEditPin: (RoutePhoto photo) async {
            final pick = await showModalBottomSheet<PhotoPinPickResult>(
              context: routeCtx,
              useRootNavigator: true,
              useSafeArea: true,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => PhotoPinPickerSheet(
                styleJson: styleJson,
                initialCoord: photo.coord,
                routeCoords: route.routeCoords,
              ),
            );
            if (pick == null) return null;
            try {
              return await ref
                  .read(routePhotosControllerProvider(route.id).notifier)
                  .updatePhotoLocation(
                    photo.id,
                    lon: pick.coord?.lon,
                    lat: pick.coord?.lat,
                    clearLocation: pick.clearLocation,
                  );
            } on ApiError catch (err) {
              if (routeCtx.mounted) {
                ScaffoldMessenger.of(
                  routeCtx,
                ).showSnackBar(SnackBar(content: Text(err.userMessage)));
              }
              return null;
            }
          },
          onDeletePhoto: (RoutePhoto photo) async {
            try {
              await ref
                  .read(routePhotosControllerProvider(route.id).notifier)
                  .deletePhoto(photo.id);
              return true;
            } on ApiError catch (err) {
              if (routeCtx.mounted) {
                ScaffoldMessenger.of(
                  routeCtx,
                ).showSnackBar(SnackBar(content: Text(err.userMessage)));
              }
              return false;
            }
          },
          onCancelPending: (PendingPhotoUploadItem item) async {
            await ref
                .read(photoUploadQueueProvider.notifier)
                .cancelUpload(item.id);
            return true;
          },
        ),
      ),
    );
  }
}

class _AddPickerRow extends StatelessWidget {
  const _AddPickerRow({
    required this.icon,
    required this.label,
    required this.tokens,
    required this.textTheme,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final RidgeTokens tokens;
  final TextTheme textTheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(RidgeTokens.radiusMd),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 20, color: tokens.inkSecondary),
              const SizedBox(width: 14),
              Expanded(child: Text(label, style: textTheme.titleSmall)),
            ],
          ),
        ),
      ),
    );
  }
}
