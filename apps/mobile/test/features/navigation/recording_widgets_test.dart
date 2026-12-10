import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:ridge_mobile/features/navigation/model/recording_models.dart';
import 'package:ridge_mobile/features/navigation/state/route_upload_queue.dart';
import 'package:ridge_mobile/features/navigation/widgets/recording_cockpit.dart';
import 'package:ridge_mobile/features/navigation/widgets/recording_permissions_sheet.dart';
import 'package:ridge_mobile/features/navigation/widgets/save_recording_sheet.dart';
import 'package:ridge_mobile/features/routes/widgets/gpx_import_sheet.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';
import 'package:ridge_mobile/shared/geo/gpx_codec.dart';
import 'package:ridge_mobile/shared/platform/recorder_contract.dart';
import 'package:ridge_mobile/shared/ui/ui.dart';

Widget _wrap(Widget child, {required ThemeData theme, double textScale = 1.0}) {
  return MaterialApp(
    theme: theme,
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: inner!,
    ),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  testWidgets(
    'RecordingCockpit renders live timer, distance, and pause/stop controls in dark, light, and 1.3x',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var paused = 0;
      var stopped = 0;
      const rec = RecordingState(
        status: RecordingStatus.recording,
        elapsedSec: 4935,
        distanceM: 5420,
        ascentM: 340,
      );

      for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
        await tester.pumpWidget(
          _wrap(
            RecordingCockpit(
              state: rec,
              onPause: () => paused++,
              onResume: () {},
              onStop: () => stopped++,
            ),
            theme: theme,
            textScale: 1.3,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('1:22:15'), findsOneWidget);
        expect(find.text('5.42 km'), findsOneWidget);
        expect(find.text('340 m'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }

      await tester.tap(find.byTooltip('Wstrzymaj nagrywanie'));
      await tester.tap(find.byTooltip('Zakończ nagrywanie'));
      expect(paused, 1);
      expect(stopped, 1);
    },
  );

  testWidgets(
    'RecordingPermissionsSheet switches sampling preset and gates start on foreground location',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      var grantedFg = false;

      await tester.pumpWidget(
        _wrap(
          RecordingPermissionsSheet(
            initialPermissions: const RecorderPermissionsSnapshot(
              foregroundLocation: false,
              backgroundLocation: false,
              notifications: false,
              ignoringBatteryOptimizations: false,
            ),
            initialPreset: RecordingPreset.balanced,
            onCheckPermissions: () async => RecorderPermissionsSnapshot(
              foregroundLocation: grantedFg,
              backgroundLocation: false,
              notifications: false,
              ignoringBatteryOptimizations: false,
            ),
            onRequestForegroundLocation: () async {
              grantedFg = true;
              return true;
            },
            onRequestBackgroundLocation: () async => true,
            onRequestNotifications: () async => true,
            onRequestBatteryOptimization: () async => true,
          ),
          theme: RidgeTheme.dark(),
          textScale: 1.3,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Zbalansowany'), findsOneWidget);
      expect(find.text('Oszczędny'), findsOneWidget);
      await tester.tap(find.text('Oszczędny'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Włącz').first);
      await tester.pumpAndSettle();
      expect(grantedFg, isTrue);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'SaveRecordingSheet and GpxImportSheet render cleanly in dark & light at 1.3x',
    (tester) async {
      tester.view.physicalSize = const Size(412, 915);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final draft = FinishedRecordingDraft(
        sessionId: 'rec_1',
        startedAt: DateTime.utc(2026, 8, 15, 8, 30),
        elapsedSec: 3600,
        distanceM: 7250,
        ascentM: 520,
        points: const [
          RecordedTrackPoint(
            seq: 0,
            lat: 49.25,
            lon: 20.00,
            ele: 1000,
            timestampSec: 1755246600,
          ),
          RecordedTrackPoint(
            seq: 1,
            lat: 49.26,
            lon: 20.02,
            ele: 1520,
            timestampSec: 1755250200,
          ),
        ],
      );

      for (final theme in [RidgeTheme.dark(), RidgeTheme.light()]) {
        await tester.pumpWidget(
          _wrap(
            SaveRecordingSheet(
              draft: draft,
              onSave:
                  ({
                    required name,
                    required tags,
                    required tripDate,
                    required excludeFromStats,
                  }) async =>
                      const RouteUploadOutcome(uploadedImmediately: true),
              onExportGpx: (_) async {},
              onDiscard: () async {},
            ),
            theme: theme,
            textScale: 1.3,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Zapisz trasę'), findsAtLeastNWidgets(1));
        expect(find.text('7.25 km'), findsOneWidget);
        expect(find.text('Eksportuj GPX'), findsOneWidget);
        expect(find.byTooltip('Zamknij'), findsNothing);
        expect(find.byType(RidgeDangerButton), findsOneWidget);
        expect(find.byIcon(Icons.share_outlined), findsOneWidget);
        expect(theme.switchTheme.trackOutlineColor, isNotNull);
        expect(tester.takeException(), isNull);
      }

      const parsed = ParsedGpxTrack(
        name: 'Szlak na Rysy',
        coords: [
          GeoCoord(lon: 20.00, lat: 49.20),
          GeoCoord(lon: 20.08, lat: 49.18),
        ],
        distanceKm: 12.4,
        elevationProfile: null,
        timestamps: null,
        tripDate: '2026-08-15',
      );
      await tester.pumpWidget(
        _wrap(
          GpxImportSheet(
            track: parsed,
            onSave:
                ({
                  required name,
                  required tags,
                  required tripDate,
                  required excludeFromStats,
                }) async => const RouteUploadOutcome(uploadedImmediately: true),
            onCancel: () {},
          ),
          theme: RidgeTheme.light(),
          textScale: 1.3,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Importuj GPX'), findsOneWidget);
      expect(find.text('12.40 km'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
