import 'package:maplibre/maplibre.dart';
import 'package:material_ui/material_ui.dart';

import '../../../shared/geo/distance.dart';
import '../../../shared/ui/ui.dart';
import '../model/map_models.dart';

/// Builds declarative MapLibre overlay layers for active routes, planned route
/// previews, live navigation split-scrub markers, recorded GPS tracks, and searched places.
List<Layer> buildMapOverlayLayers({
  required RidgeTokens tokens,
  required bool isDark,
  MapRouteOverlay? activeRouteOverlay,
  List<GeoCoord> recordedTrackCoords = const <GeoCoord>[],
  List<GeoCoord> plannedRouteCoords = const <GeoCoord>[],
  List<GeoCoord> plannedWaypoints = const <GeoCoord>[],
  GeoCoord? navScrubCoord,
  PlaceResult? selectedPlace,
  Color? displayRouteColor,
  Color? planningRouteColor,
}) {
  final displayColor = displayRouteColor ?? tokens.accent;
  final planningColor = planningRouteColor ?? tokens.accent;
  final overlayLine =
      activeRouteOverlay != null && activeRouteOverlay.coords.length >= 2
      ? [
          for (final c in activeRouteOverlay.coords)
            Geographic(lon: c.lon, lat: c.lat),
        ]
      : null;

  final recordedLine = recordedTrackCoords.length >= 2
      ? [
          for (final c in recordedTrackCoords)
            Geographic(lon: c.lon, lat: c.lat),
        ]
      : null;

  final plannedLine = plannedRouteCoords.length >= 2
      ? [for (final c in plannedRouteCoords) Geographic(lon: c.lon, lat: c.lat)]
      : null;

  final startWaypoint = plannedWaypoints.isNotEmpty
      ? <Feature<Point>>[
          Feature<Point>(
            geometry: Point(
              Geographic(
                lon: plannedWaypoints.first.lon,
                lat: plannedWaypoints.first.lat,
              ),
            ),
          ),
        ]
      : const <Feature<Point>>[];
  final viaWaypoints = plannedWaypoints.length > 2
      ? [
          for (var i = 1; i < plannedWaypoints.length - 1; i++)
            Feature<Point>(
              geometry: Point(
                Geographic(
                  lon: plannedWaypoints[i].lon,
                  lat: plannedWaypoints[i].lat,
                ),
              ),
            ),
        ]
      : const <Feature<Point>>[];
  final endWaypoint = plannedWaypoints.length >= 2
      ? <Feature<Point>>[
          Feature<Point>(
            geometry: Point(
              Geographic(
                lon: plannedWaypoints.last.lon,
                lat: plannedWaypoints.last.lat,
              ),
            ),
          ),
        ]
      : const <Feature<Point>>[];

  return <Layer>[
    if (overlayLine != null) ...[
      PolylineLayer(
        id: 'ridge-active-route-casing',
        polylines: [
          Feature<LineString>(geometry: LineString.from(overlayLine)),
        ],
        color: Expression.literal(
          isDark
              ? tokens.canvas.withValues(alpha: 0.85)
              : Colors.white.withValues(alpha: 0.92),
        ),
        width: const Expression.literal(7.0),
      ),
      PolylineLayer(
        id: 'ridge-active-route-line',
        polylines: [
          Feature<LineString>(geometry: LineString.from(overlayLine)),
        ],
        color: Expression.literal(displayColor),
        width: const Expression.literal(4.0),
      ),
      CircleLayer(
        id: 'ridge-active-route-start',
        points: [Feature<Point>(geometry: Point(overlayLine.first))],
        radius: const Expression.literal(6.0),
        color: Expression.literal(tokens.success),
        strokeWidth: const Expression.literal(2.0),
        strokeColor: Expression.literal(tokens.surface),
      ),
      CircleLayer(
        id: 'ridge-active-route-end',
        points: [Feature<Point>(geometry: Point(overlayLine.last))],
        radius: const Expression.literal(6.0),
        color: Expression.literal(displayColor),
        strokeWidth: const Expression.literal(2.0),
        strokeColor: Expression.literal(tokens.surface),
      ),
    ],
    if (recordedLine != null) ...[
      PolylineLayer(
        id: 'ridge-recorded-track-casing',
        polylines: [
          Feature<LineString>(geometry: LineString.from(recordedLine)),
        ],
        color: Expression.literal(
          isDark
              ? tokens.canvas.withValues(alpha: 0.9)
              : Colors.white.withValues(alpha: 0.92),
        ),
        width: const Expression.literal(6.5),
      ),
      PolylineLayer(
        id: 'ridge-recorded-track-line',
        polylines: [
          Feature<LineString>(geometry: LineString.from(recordedLine)),
        ],
        color: Expression.literal(tokens.info),
        width: const Expression.literal(3.6),
      ),
    ],
    if (plannedLine != null) ...[
      PolylineLayer(
        id: 'ridge-planned-route-casing',
        polylines: [
          Feature<LineString>(geometry: LineString.from(plannedLine)),
        ],
        color: Expression.literal(
          isDark
              ? tokens.canvas.withValues(alpha: 0.9)
              : Colors.white.withValues(alpha: 0.92),
        ),
        width: const Expression.literal(7.0),
      ),
      PolylineLayer(
        id: 'ridge-planned-route-line',
        polylines: [
          Feature<LineString>(geometry: LineString.from(plannedLine)),
        ],
        color: Expression.literal(planningColor),
        width: const Expression.literal(4.0),
      ),
    ],
    if (viaWaypoints.isNotEmpty)
      CircleLayer(
        id: 'ridge-planned-waypoints-via',
        points: viaWaypoints,
        radius: const Expression.literal(6.0),
        color: const Expression.literal(Colors.white),
        strokeWidth: const Expression.literal(2.5),
        strokeColor: Expression.literal(planningColor),
      ),
    if (startWaypoint.isNotEmpty)
      CircleLayer(
        id: 'ridge-planned-waypoints-start',
        points: startWaypoint,
        radius: const Expression.literal(7.0),
        color: Expression.literal(tokens.success),
        strokeWidth: const Expression.literal(2.5),
        strokeColor: const Expression.literal(Colors.white),
      ),
    if (endWaypoint.isNotEmpty)
      CircleLayer(
        id: 'ridge-planned-waypoints-end',
        points: endWaypoint,
        radius: const Expression.literal(7.0),
        color: Expression.literal(planningColor),
        strokeWidth: const Expression.literal(2.5),
        strokeColor: const Expression.literal(Colors.white),
      ),
    if (navScrubCoord != null)
      CircleLayer(
        id: 'ridge-nav-scrub-marker',
        points: [
          Feature<Point>(
            geometry: Point(
              Geographic(lon: navScrubCoord.lon, lat: navScrubCoord.lat),
            ),
          ),
        ],
        radius: const Expression.literal(8.0),
        color: Expression.literal(tokens.info),
        strokeWidth: const Expression.literal(2.5),
        strokeColor: Expression.literal(tokens.surface),
      ),
    if (selectedPlace != null)
      MarkerLayer(
        id: 'ridge-selected-place',
        points: [
          Feature<Point>(
            geometry: Point(
              Geographic(lon: selectedPlace.lon, lat: selectedPlace.lat),
            ),
          ),
        ],
        icon: MarkerIcon.iconData(
          Icons.location_on_rounded,
          size: 38,
          color: tokens.accent,
        ),
        iconAnchor: const Expression.literal(IconAnchor.bottom),
        iconAllowOverlap: const Expression.literal(true),
        iconIgnorePlacement: const Expression.literal(true),
      ),
  ];
}
