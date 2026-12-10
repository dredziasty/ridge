import 'package:flutter/foundation.dart';
import 'package:xml/xml.dart';

import 'distance.dart';
import 'elevation_stats.dart';

/// User-facing Polish error thrown when parsing malformed or empty GPX input.
class GpxParseException implements Exception {
  const GpxParseException(this.message);

  final String message;

  @override
  String toString() => 'GpxParseException: $message';
}

/// Immutable parsed representation of a GPX 1.1 track or route file.
@immutable
class ParsedGpxTrack {
  const ParsedGpxTrack({
    required this.name,
    required this.coords,
    required this.distanceKm,
    required this.elevationProfile,
    required this.timestamps,
    required this.tripDate,
  });

  final String name;
  final List<GeoCoord> coords;
  final double distanceKm;
  final List<ElevationSample>? elevationProfile;
  final List<int?>? timestamps;
  final String? tripDate;

  GeoBounds? get bounds => computeGeoBounds(coords);
}

/// Pure Dart GPX 1.1 parser and serializer matching `apps/web/src/shared/geo/gpx.ts`.
abstract final class GpxCodec {
  static ParsedGpxTrack parse(
    String xmlText, {
    String fallbackName = 'Import GPX',
  }) {
    final XmlDocument doc;
    try {
      doc = XmlDocument.parse(xmlText);
    } on XmlException {
      throw const GpxParseException('Nieprawidłowy plik GPX (błąd XML).');
    }

    final resolvedName = _extractTrackName(doc, fallbackName);
    var points = doc.findAllElements('trkpt').toList(growable: false);
    if (points.length < 2) {
      points = doc.findAllElements('rtept').toList(growable: false);
    }
    if (points.length < 2) {
      throw const GpxParseException('Plik GPX nie zawiera punktów trasy.');
    }

    final coords = <GeoCoord>[];
    final profile = <ElevationSample>[];
    final timestamps = <int?>[];
    var hasAnyTimestamp = false;
    int? firstTimestampSec;
    var distanceM = 0.0;

    for (final pt in points) {
      final latRaw = pt.getAttribute('lat');
      final lonRaw = pt.getAttribute('lon');
      if (latRaw == null || lonRaw == null) continue;
      final lat = double.tryParse(latRaw.trim());
      final lon = double.tryParse(lonRaw.trim());
      if (lat == null ||
          lon == null ||
          !lat.isFinite ||
          !lon.isFinite ||
          lat < -90 ||
          lat > 90 ||
          lon < -180 ||
          lon > 180) {
        continue;
      }

      final coord = GeoCoord(lon: lon, lat: lat);
      if (coords.isNotEmpty) {
        distanceM += haversineDistanceM(coords.last, coord);
      }
      coords.add(coord);

      final eleText = _firstChildText(pt, 'ele');
      final eleVal = eleText != null ? double.tryParse(eleText) : null;
      if (eleVal != null && eleVal.isFinite) {
        profile.add(ElevationSample(distanceM: distanceM, elevationM: eleVal));
      }

      final timeText = _firstChildText(pt, 'time');
      final parsedTime = timeText != null ? DateTime.tryParse(timeText) : null;
      if (parsedTime != null) {
        final sec = parsedTime.toUtc().millisecondsSinceEpoch ~/ 1000;
        timestamps.add(sec);
        hasAnyTimestamp = true;
        firstTimestampSec ??= sec;
      } else {
        timestamps.add(null);
      }
    }

    if (coords.length < 2) {
      throw const GpxParseException(
        'Za mało poprawnych współrzędnych w pliku GPX.',
      );
    }

    final tripDate = firstTimestampSec != null
        ? _formatIsoDateUtc(
            DateTime.fromMillisecondsSinceEpoch(
              firstTimestampSec * 1000,
              isUtc: true,
            ),
          )
        : null;

    return ParsedGpxTrack(
      name: resolvedName,
      coords: coords,
      distanceKm: distanceM / 1000.0,
      elevationProfile: profile.length == coords.length ? profile : null,
      timestamps: hasAnyTimestamp ? timestamps : null,
      tripDate: tripDate,
    );
  }

  /// Serializes route geometry, optional elevation, and optional timestamps to GPX 1.1 XML.
  static String serialize({
    required String name,
    required List<GeoCoord> coords,
    List<ElevationSample>? elevationProfile,
    List<double?>? pointElevations,
    List<int?>? trackTimestamps,
    DateTime? exportedAt,
  }) {
    final safeName = _escapeXml(
      name.trim().isEmpty ? 'Trasa Ridge' : name.trim(),
    );
    final isoTime = (exportedAt ?? DateTime.now()).toUtc().toIso8601String();

    final hasPointElevs =
        pointElevations != null && pointElevations.length == coords.length;
    final hasProfileElev =
        !hasPointElevs &&
        elevationProfile != null &&
        elevationProfile.length >= 2;
    final hasTimestamps =
        trackTimestamps != null && trackTimestamps.length == coords.length;

    final cumDistances = hasProfileElev
        ? buildCumulativeDistancesM(coords)
        : const <double>[];
    final totalCoordsM = cumDistances.isNotEmpty ? cumDistances.last : 0.0;
    final totalProfileM = hasProfileElev
        ? elevationProfile.last.distanceM
        : 0.0;

    final buf = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln(
        '<gpx version="1.1" creator="Ridge" xmlns="http://www.topografix.com/GPX/1/1">',
      )
      ..writeln('  <metadata>')
      ..writeln('    <name>$safeName</name>')
      ..writeln('    <time>$isoTime</time>')
      ..writeln('  </metadata>')
      ..writeln('  <trk>')
      ..writeln('    <name>$safeName</name>')
      ..writeln('    <trkseg>');

    for (var i = 0; i < coords.length; i++) {
      final c = coords[i];
      final children = StringBuffer();

      double? ele;
      if (hasPointElevs) {
        final raw = pointElevations[i];
        if (raw != null && raw.isFinite) ele = raw;
      } else if (hasProfileElev && totalCoordsM > 0 && totalProfileM > 0) {
        final mappedDist = (cumDistances[i] / totalCoordsM) * totalProfileM;
        ele = sampleElevationAtDistance(elevationProfile, mappedDist);
      }
      if (ele != null) {
        children.write('<ele>${ele.toStringAsFixed(1)}</ele>');
      }

      if (hasTimestamps) {
        final ts = trackTimestamps[i];
        if (ts != null) {
          final dt = DateTime.fromMillisecondsSinceEpoch(
            ts * 1000,
            isUtc: true,
          ).toIso8601String();
          children.write('<time>$dt</time>');
        }
      }

      final latStr = c.lat.toStringAsFixed(6);
      final lonStr = c.lon.toStringAsFixed(6);
      if (children.isEmpty) {
        buf.writeln('      <trkpt lat="$latStr" lon="$lonStr" />');
      } else {
        buf.writeln(
          '      <trkpt lat="$latStr" lon="$lonStr">$children</trkpt>',
        );
      }
    }

    buf
      ..writeln('    </trkseg>')
      ..writeln('  </trk>')
      ..writeln('</gpx>');
    return buf.toString();
  }

  /// Sanitizes a Polish route name into an ASCII `.gpx` filename matching `apps/web`.
  static String sanitizeFilename(String name) {
    const fold = <String, String>{
      'ą': 'a',
      'ć': 'c',
      'ę': 'e',
      'ł': 'l',
      'ń': 'n',
      'ó': 'o',
      'ś': 's',
      'ź': 'z',
      'ż': 'z',
    };
    final lower = name.trim().toLowerCase();
    final folded = StringBuffer();
    for (final rune in lower.runes) {
      final ch = String.fromCharCode(rune);
      folded.write(fold[ch] ?? ch);
    }
    var slug = folded
        .toString()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (slug.length > 64) slug = slug.substring(0, 64);
    return '${slug.isEmpty ? 'ridge-trasa' : slug}.gpx';
  }

  static String _extractTrackName(XmlDocument doc, String fallbackName) {
    for (final parentTag in const ['trk', 'rte', 'metadata']) {
      for (final parent in doc.findAllElements(parentTag)) {
        final text = _firstChildText(parent, 'name');
        if (text != null && text.isNotEmpty) return text;
      }
    }
    final cleaned = fallbackName.trim().replaceAll(
      RegExp(r'\.gpx$', caseSensitive: false),
      '',
    );
    return cleaned.isEmpty ? 'Import GPX' : cleaned;
  }

  static String? _firstChildText(XmlElement parent, String localName) {
    for (final child in parent.childElements) {
      if (child.name.local == localName) {
        final trimmed = child.innerText.trim();
        if (trimmed.isNotEmpty) return trimmed;
      }
    }
    return null;
  }

  static String _escapeXml(String raw) {
    return raw
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }

  static String _formatIsoDateUtc(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }
}
