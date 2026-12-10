import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/gpx_codec.dart';
import '../../../shared/platform/recorder_service.dart';
import '../../../shared/ui/ui.dart';
import '../../routes/state/gpx_import_controller.dart';
import '../../routes/widgets/gpx_import_sheet.dart';
import '../model/recording_models.dart';
import '../state/gps_recorder_controller.dart';
import 'recording_permissions_sheet.dart';
import 'save_recording_sheet.dart';

/// Starts GPS recording immediately if required permissions are granted,
/// otherwise presents the guided Android permission & preset bottom sheet.
Future<void> handleStartRecordingFlow(
  BuildContext context,
  WidgetRef ref, {
  bool forceShowSheet = false,
}) async {
  final recNotifier = ref.read(gpsRecorderControllerProvider.notifier);
  final service = ref.read(recorderServiceProvider);
  final perms = await service.checkPermissions();
  if (!context.mounted) return;

  if (!forceShowSheet && perms.isFullyReady) {
    await recNotifier.startRecording();
    return;
  }

  final initialPreset = ref.read(gpsRecorderControllerProvider).preset;
  final chosenPreset = await showModalBottomSheet<RecordingPreset>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => RecordingPermissionsSheet(
      initialPermissions: perms,
      initialPreset: initialPreset,
      onCheckPermissions: service.checkPermissions,
      onRequestForegroundLocation: service.requestForegroundLocation,
      onRequestBackgroundLocation: service.requestBackgroundLocation,
      onRequestNotifications: service.requestNotifications,
      onRequestBatteryOptimization: service.requestIgnoreBatteryOptimizations,
    ),
  );
  if (chosenPreset == null || !context.mounted) return;
  await recNotifier.setPreset(chosenPreset);
  await recNotifier.startRecording(preset: chosenPreset);
}

/// Stops an active recording and launches `SaveRecordingSheet` (or discards if empty).
Future<void> handleStopRecordingFlow(
  BuildContext context,
  WidgetRef ref,
) async {
  final recNotifier = ref.read(gpsRecorderControllerProvider.notifier);
  final draft = await recNotifier.stopAndBuildDraft();
  if (draft == null || !context.mounted) return;
  await openSaveRecordingSheet(context, ref, draft);
}

/// Presents recovery options (`Wznów`, `Zapisz`, `Odrzuć`) for a crash-recovered session.
Future<void> handleRecoveredSessionDialog(
  BuildContext context,
  WidgetRef ref,
  RecoveredRecordingSession session,
) async {
  final km = (session.distanceM / 1000.0).toStringAsFixed(2);
  final elapsed = formatElapsedHms(session.elapsedSec);
  final choice = await showDialog<String>(
    context: context,
    builder: (dialogCtx) => AlertDialog(
      title: const Text('Przerwane nagrywanie'),
      content: Text('Zapisano $km km ($elapsed). Kontynuować czy zakończyć?'),
      actions: [
        RidgeGhostButton(
          label: 'Odrzuć',
          onPressed: () => Navigator.of(dialogCtx).pop('discard'),
        ),
        RidgeSecondaryButton(
          label: 'Zapisz',
          onPressed: () => Navigator.of(dialogCtx).pop('save'),
        ),
        RidgePrimaryButton(
          label: 'Wznów',
          fullWidth: false,
          onPressed: () => Navigator.of(dialogCtx).pop('resume'),
        ),
      ],
    ),
  );
  if (!context.mounted || choice == null) return;
  final recNotifier = ref.read(gpsRecorderControllerProvider.notifier);
  switch (choice) {
    case 'resume':
      await recNotifier.resumeRecoveredSession();
    case 'save':
      final draft = await recNotifier.finalizeRecoveredSession();
      if (draft != null && context.mounted) {
        await openSaveRecordingSheet(context, ref, draft);
      }
    case 'discard':
      await recNotifier.discardRecoveredSession();
  }
}

/// Opens `SaveRecordingSheet` for a completed or recovered GPS track draft.
Future<void> openSaveRecordingSheet(
  BuildContext context,
  WidgetRef ref,
  FinishedRecordingDraft draft,
) async {
  final recNotifier = ref.read(gpsRecorderControllerProvider.notifier);
  final result = await showModalBottomSheet<SaveRecordingResult>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    isDismissible: false,
    enableDrag: false,
    backgroundColor: Colors.transparent,
    builder: (_) => SaveRecordingSheet(
      draft: draft,
      onSave:
          ({
            required String name,
            required List<String> tags,
            required String? tripDate,
            required bool excludeFromStats,
          }) => recNotifier.saveDraft(
            draft: draft,
            name: name,
            tags: tags,
            tripDate: tripDate,
            excludeFromStats: excludeFromStats,
          ),
      onExportGpx: (name) =>
          recNotifier.exportDraftAsGpx(draft: draft, name: name),
      onDiscard: () => recNotifier.discardDraft(draft.sessionId),
    ),
  );
  if (!context.mounted) return;
  final message = switch (result) {
    SaveRecordingResult.saved => 'Zapisano trasę.',
    SaveRecordingResult.queuedOffline => 'Zapisano w kolejce do wysłania.',
    SaveRecordingResult.discarded => 'Odrzucono nagranie.',
    null => null,
  };
  if (message != null) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

/// Opens `GpxImportSheet` for a parsed GPX track previewed on `MapScreen`.
Future<void> openGpxImportSheet(
  BuildContext context,
  WidgetRef ref,
  ParsedGpxTrack track,
) async {
  final gpxNotifier = ref.read(gpxImportControllerProvider.notifier);
  final outcome = await showModalBottomSheet<dynamic>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => GpxImportSheet(
      track: track,
      onSave:
          ({
            required String name,
            required List<String> tags,
            required String? tripDate,
            required bool excludeFromStats,
          }) => gpxNotifier.savePendingTrack(
            name: name,
            tags: tags,
            tripDate: tripDate,
            excludeFromStats: excludeFromStats,
          ),
      onCancel: gpxNotifier.cancelPreview,
    ),
  );
  if (!context.mounted) return;
  if (outcome == null) {
    gpxNotifier.cancelPreview();
    return;
  }
  final uploadedNow = outcome.uploadedImmediately == true;
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        uploadedNow
            ? 'Zaimportowano trasę GPX.'
            : 'Dodano do kolejki wysłania.',
      ),
    ),
  );
}
