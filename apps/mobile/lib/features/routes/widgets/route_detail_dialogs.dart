import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/app_routes.dart';
import '../../../shared/api/api_error.dart';
import '../../../shared/ui/ui.dart';
import '../model/route_detail_models.dart';
import '../state/route_detail_controller.dart';
import 'route_meta_sheet.dart';
import 'route_share_sheet.dart';

/// Opens the metadata/stats-exclusion modal sheet and notifies on save.
Future<void> openRouteMetaSheet(
  BuildContext context, {
  required SavedRoute route,
  required RouteDetailController notifier,
}) async {
  final saved = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => RouteMetaSheet(
      summary: route.summary,
      canEdit: route.canEdit,
      onSaveMeta: notifier.updateMeta,
      onToggleExcludeStats: notifier.setExcludeFromStats,
    ),
  );
  if (saved == true && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Zapisano szczegóły trasy.')));
  }
}

/// Opens the route sharing modal sheet (`GET/POST/DELETE /routes/{id}/shares`).
Future<void> openRouteShareSheet(
  BuildContext context, {
  required SavedRoute route,
  required RouteDetailController notifier,
}) async {
  await showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => RouteShareSheet(
      routeName: route.name,
      onLoadData: notifier.loadShareData,
      onUpsertShare: (uid, perm) =>
          notifier.upsertShare(userId: uid, permission: perm),
      onRemoveShare: notifier.removeShare,
    ),
  );
}

/// Copies a route and offers an inline snackbar action to open the new copy.
Future<void> copyRouteWithFeedback(
  BuildContext context, {
  required RouteDetailController notifier,
}) async {
  try {
    final copied = await notifier.copyRoute();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Utworzono kopię: ${copied.name}'),
        action: SnackBarAction(
          label: 'Otwórz',
          onPressed: () {
            if (context.mounted) {
              context.push(AppRoutes.routeDetail(copied.id));
            }
          },
        ),
      ),
    );
  } on ApiError catch (err) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(err.userMessage)));
    }
  }
}

/// Confirms and executes permanent route deletion (owner) or leaving a shared route.
Future<void> confirmAndDeleteOrLeaveRoute(
  BuildContext context, {
  required SavedRoute route,
  required RouteDetailController notifier,
}) async {
  final isOwner = route.isOwner;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(isOwner ? 'Usunąć trasę?' : 'Opuścić trasę?'),
      content: Text(
        isOwner
            ? 'Trasa „${route.name}” zostanie trwale usunięta z serwera dla wszystkich osób.'
            : 'Stracisz dostęp do udostępnionej trasy „${route.name}”.',
      ),
      actions: [
        RidgeGhostButton(
          label: 'Anuluj',
          onPressed: () => Navigator.of(dialogContext).pop(false),
        ),
        RidgeDangerButton(
          label: isOwner ? 'Usuń' : 'Opuść',
          fullWidth: false,
          solid: true,
          onPressed: () => Navigator.of(dialogContext).pop(true),
        ),
      ],
    ),
  );
  if (confirmed != true || !context.mounted) return;

  try {
    if (isOwner) {
      await notifier.deleteRoute();
    } else {
      await notifier.leaveSharedRoute();
    }
    if (context.mounted) context.pop();
  } on ApiError catch (err) {
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(err.userMessage)));
    }
  }
}

/// Tonal loading skeleton displayed while `RouteDetailScreen` loads an uncached route.
class RouteDetailLoadingSkeleton extends StatelessWidget {
  const RouteDetailLoadingSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(RidgeTokens.spaceLg),
      children: const [
        RidgeSkeletonBox(height: 200, borderRadius: RidgeTokens.radiusLg),
        SizedBox(height: 16),
        RidgeSkeletonBox(height: 56, borderRadius: RidgeTokens.radiusMd),
        SizedBox(height: 16),
        RidgeSkeletonBox(height: 140, borderRadius: RidgeTokens.radiusLg),
        SizedBox(height: 16),
        RidgeSkeletonBox(height: 180, borderRadius: RidgeTokens.radiusLg),
      ],
    );
  }
}
