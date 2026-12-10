import '../../../shared/geo/distance.dart';
import '../model/navigation_models.dart';

/// Result returned by [OffRouteDetector.evaluate] including edge-trigger metadata.
class OffRouteEvaluation {
  const OffRouteEvaluation({
    required this.state,
    required this.shouldTriggerAlert,
    required this.ignoredForAccuracy,
  });

  final OffRouteState state;
  final bool shouldTriggerAlert;
  final bool ignoredForAccuracy;
}

/// Stateful off-route guard with configurable threshold, confirmation hysteresis,
/// GPS accuracy gate, and repeat-alert throttling.
class OffRouteDetector {
  OffRouteDetector({
    double thresholdMeters = defaultOffRouteThresholdM,
    this.confirmationDuration = const Duration(seconds: 8),
    this.maxAccuracyMeters = 25.0,
    this.repeatAlertInterval = const Duration(seconds: 30),
  }) : _thresholdMeters = thresholdMeters.clamp(
         minOffRouteThresholdM,
         maxOffRouteThresholdM,
       );

  final Duration confirmationDuration;
  final double maxAccuracyMeters;
  final Duration repeatAlertInterval;

  double _thresholdMeters;
  DateTime? _firstExceedTimestamp;
  DateTime? _lastAlertTimestamp;
  OffRouteState _current = const OffRouteState();

  double get thresholdMeters => _thresholdMeters;
  OffRouteState get current => _current;

  void setThreshold(double meters) {
    _thresholdMeters = meters.clamp(
      minOffRouteThresholdM,
      maxOffRouteThresholdM,
    );
    _current = _current.copyWith(thresholdMeters: _thresholdMeters);
  }

  void setMuted(bool muted) {
    _current = _current.copyWith(isAlertMuted: muted);
  }

  void reset() {
    _firstExceedTimestamp = null;
    _lastAlertTimestamp = null;
    _current = OffRouteState(thresholdMeters: _thresholdMeters);
  }

  /// Evaluates a new projected GPS fix against the off-route guard.
  OffRouteEvaluation evaluate({
    required GeoCoord userCoord,
    required GeoCoord nearestRouteCoord,
    required double crossTrackMeters,
    required double? accuracyMeters,
    required DateTime timestamp,
  }) {
    final returnBearing = initialBearingDegrees(userCoord, nearestRouteCoord);

    // Ignore inaccurate fixes so multipath forest/canyon spikes never false-alarm.
    if (accuracyMeters == null ||
        !accuracyMeters.isFinite ||
        accuracyMeters > maxAccuracyMeters) {
      return OffRouteEvaluation(
        state: _current,
        shouldTriggerAlert: false,
        ignoredForAccuracy: true,
      );
    }

    final exitThreshold = _thresholdMeters * 0.75;

    if (_current.isOffRoute) {
      if (crossTrackMeters <= exitThreshold) {
        _firstExceedTimestamp = null;
        _lastAlertTimestamp = null;
        _current = OffRouteState(
          isOffRoute: false,
          isPendingConfirmation: false,
          distanceMeters: crossTrackMeters,
          returnBearingDegrees: returnBearing,
          nearestRouteCoord: nearestRouteCoord,
          thresholdMeters: _thresholdMeters,
          isAlertMuted: false,
        );
        return OffRouteEvaluation(
          state: _current,
          shouldTriggerAlert: false,
          ignoredForAccuracy: false,
        );
      }

      final shouldRepeat =
          !_current.isAlertMuted &&
          (_lastAlertTimestamp == null ||
              timestamp.difference(_lastAlertTimestamp!) >=
                  repeatAlertInterval);
      if (shouldRepeat) {
        _lastAlertTimestamp = timestamp;
      }
      _current = _current.copyWith(
        isOffRoute: true,
        isPendingConfirmation: false,
        distanceMeters: crossTrackMeters,
        returnBearingDegrees: returnBearing,
        nearestRouteCoord: nearestRouteCoord,
        thresholdMeters: _thresholdMeters,
      );
      return OffRouteEvaluation(
        state: _current,
        shouldTriggerAlert: shouldRepeat,
        ignoredForAccuracy: false,
      );
    }

    // Currently on-route: check whether deviation exceeds configured threshold.
    if (crossTrackMeters > _thresholdMeters) {
      _firstExceedTimestamp ??= timestamp;
      final elapsed = timestamp.difference(_firstExceedTimestamp!);
      if (elapsed >= confirmationDuration) {
        _lastAlertTimestamp = timestamp;
        _current = OffRouteState(
          isOffRoute: true,
          isPendingConfirmation: false,
          distanceMeters: crossTrackMeters,
          returnBearingDegrees: returnBearing,
          nearestRouteCoord: nearestRouteCoord,
          thresholdMeters: _thresholdMeters,
          isAlertMuted: false,
        );
        return OffRouteEvaluation(
          state: _current,
          shouldTriggerAlert: true,
          ignoredForAccuracy: false,
        );
      }

      _current = OffRouteState(
        isOffRoute: false,
        isPendingConfirmation: true,
        distanceMeters: crossTrackMeters,
        returnBearingDegrees: returnBearing,
        nearestRouteCoord: nearestRouteCoord,
        thresholdMeters: _thresholdMeters,
        isAlertMuted: false,
      );
      return OffRouteEvaluation(
        state: _current,
        shouldTriggerAlert: false,
        ignoredForAccuracy: false,
      );
    }

    // Back within threshold before confirmation elapsed.
    _firstExceedTimestamp = null;
    _current = OffRouteState(
      isOffRoute: false,
      isPendingConfirmation: false,
      distanceMeters: crossTrackMeters,
      returnBearingDegrees: returnBearing,
      nearestRouteCoord: nearestRouteCoord,
      thresholdMeters: _thresholdMeters,
      isAlertMuted: false,
    );
    return OffRouteEvaluation(
      state: _current,
      shouldTriggerAlert: false,
      ignoredForAccuracy: false,
    );
  }
}
