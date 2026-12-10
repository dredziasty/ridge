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
}) {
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

  final waypointPoints = [
    for (final w in plannedWaypoints)
      Feature<Point>(
        geometry: Point(Geographic(lon: w.lon, lat: w.lat)),
      ),
  ];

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
        color: Expression.literal(tokens.accent),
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
        color: Expression.literal(tokens.accent),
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
        color: Expression.literal(tokens.accent),
        width: const Expression.literal(4.0),
      ),
    ],
    if (waypointPoints.isNotEmpty)
      CircleLayer(
        id: 'ridge-planned-waypoints',
        points: waypointPoints,
        radius: const Expression.literal(7.0),
        color: Expression.literal(tokens.accent),
        strokeWidth: const Expression.literal(2.5),
        strokeColor: Expression.literal(tokens.surface),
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
