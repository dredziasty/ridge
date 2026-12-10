import 'package:flutter/foundation.dart';

import 'distance.dart';

/// Sampling precision presets balancing track detail vs multi-hour mountain battery life.
enum RecordingPreset {
  balanced(
    wireValue: 'balanced',
    polishLabel: 'Zbalansowany',
    specLabel: '8 m · 5 s',
    minDistanceM: 8.0,
    minIntervalSec: 5,
  ),
  batterySaver(
    wireValue: 'battery_saver',
    polishLabel: 'Oszczędny',
    specLabel: '15 m · 10 s',
    minDistanceM: 15.0,
    minIntervalSec: 10,
  );

  const RecordingPreset({
    required this.wireValue,
    required this.polishLabel,
    required this.specLabel,
    required this.minDistanceM,
    required this.minIntervalSec,
  });

  final String wireValue;
  final String polishLabel;
  final String specLabel;
  final double minDistanceM;
  final int minIntervalSec;
}

RecordingPreset parseRecordingPreset(String? raw) {
  return raw == RecordingPreset.batterySaver.wireValue
      ? RecordingPreset.batterySaver
      : RecordingPreset.balanced;
}

/// Immutable filtered GPS track sample persisted in SQLite.
@immutable
class RecordedTrackPoint {
  const RecordedTrackPoint({
    required this.seq,
    required this.lat,
    required this.lon,
    required this.timestampSec,
    this.ele,
    this.accuracyM,
  });

  final int seq;
  final double lat;
  final double lon;
  final double? ele;
  final double? accuracyM;
  final int timestampSec;

  GeoCoord get coord => GeoCoord(lon: lon, lat: lat);
}

/// Decision returned by [GpsTrackFilter.evaluate] for a candidate GPS fix.
class FilteredPointResult {
  const FilteredPointResult({
    required this.accepted,
    this.deltaDistanceM = 0.0,
    this.deltaAscentM = 0.0,
  });

  final bool accepted;
  final double deltaDistanceM;
  final double deltaAscentM;
}

/// Adaptive GPS noise and spike filter shared by the background foreground-service
/// isolate and the UI recording controller.
class GpsTrackFilter {
  GpsTrackFilter({
    this.maxAccuracyMeters = 35.0,
    this.maxSpeedMps = 15.0,
    this.minJitterMeters = 3.0,
    this.ascentDeadbandMeters = 4.0,
  });

  final double maxAccuracyMeters;
  final double maxSpeedMps;
  final double minJitterMeters;
  final double ascentDeadbandMeters;

  double? _lastReferenceAltitudeM;

  void reset({double? lastAltitudeM}) {
    _lastReferenceAltitudeM = lastAltitudeM;
  }

  /// Evaluates a candidate GPS fix against accuracy, speed spike, and preset spacing rules.
  ///
  /// When [isResumeGap] is true (first fix after pause/resume), the jump distance
  /// is not added to cumulative hike distance and speed-spike rejection is bypassed.
  FilteredPointResult evaluate({
    required double lat,
    required double lon,
    required double? ele,
    required double? accuracyM,
    required int timestampSec,
    required RecordingPreset preset,
    required RecordedTrackPoint? previousPoint,
    bool isResumeGap = false,
  }) {
    if (!lat.isFinite ||
        !lon.isFinite ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180) {
      return const FilteredPointResult(accepted: false);
    }

    if (accuracyM != null &&
        (!accuracyM.isFinite || accuracyM > maxAccuracyMeters)) {
      return const FilteredPointResult(accepted: false);
    }

    if (previousPoint == null) {
      if (ele != null && ele.isFinite) _lastReferenceAltitudeM = ele;
      return const FilteredPointResult(accepted: true);
    }

    final dt = timestampSec - previousPoint.timestampSec;
    if (dt < 0) {
      return const FilteredPointResult(accepted: false);
    }

    final stepM = haversineDistanceM(
      previousPoint.coord,
      GeoCoord(lon: lon, lat: lat),
    );

    if (isResumeGap) {
      if (ele != null && ele.isFinite) _lastReferenceAltitudeM = ele;
      return const FilteredPointResult(accepted: true);
    }

    // Reject stationary GPS drift jitter.
    if (stepM < minJitterMeters) {
      return const FilteredPointResult(accepted: false);
    }

    // Reject unrealistic teleport spikes (e.g. > 15 m/s on foot).
    if (dt > 0 && stepM > 40.0 && (stepM / dt) > maxSpeedMps) {
      return const FilteredPointResult(accepted: false);
    }
    if (dt == 0 && stepM > 25.0) {
      return const FilteredPointResult(accepted: false);
    }

    // Apply balanced (8 m / 5 s) or battery-saver (15 m / 10 s) sampling gate.
    if (stepM < preset.minDistanceM && dt < preset.minIntervalSec) {
      return const FilteredPointResult(accepted: false);
    }

    var deltaAscent = 0.0;
    if (ele != null && ele.isFinite) {
      final refEle = _lastReferenceAltitudeM;
      if (refEle == null) {
        _lastReferenceAltitudeM = ele;
      } else {
        final diff = ele - refEle;
        if (diff >= ascentDeadbandMeters) {
          deltaAscent = diff;
          _lastReferenceAltitudeM = ele;
        } else if (diff <= -ascentDeadbandMeters) {
          _lastReferenceAltitudeM = ele;
        }
      }
    }

    return FilteredPointResult(
      accepted: true,
      deltaDistanceM: stepM,
      deltaAscentM: deltaAscent,
    );
  }
}

/// Formats elapsed recording seconds as tabular `MM:SS` or `H:MM:SS`.
String formatElapsedHms(int totalSeconds) {
  final clamped = totalSeconds < 0 ? 0 : totalSeconds;
  final hours = clamped ~/ 3600;
  final minutes = (clamped % 3600) ~/ 60;
  final seconds = clamped % 60;
  final mm = minutes.toString().padLeft(2, '0');
  final ss = seconds.toString().padLeft(2, '0');
  if (hours == 0) return '$mm:$ss';
  return '$hours:$mm:$ss';
}
