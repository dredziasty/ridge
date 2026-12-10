import 'package:flutter_test/flutter_test.dart';
import 'package:ridge_mobile/shared/geo/distance.dart';
import 'package:ridge_mobile/shared/geo/elevation_stats.dart';
import 'package:ridge_mobile/shared/geo/gpx_codec.dart';

void main() {
  group('GpxCodec round-trip & parsing', () {
    test(
      'serializes and parses GPX 1.1 preserving coords, elevations, and timestamps',
      () {
        const coords = <GeoCoord>[
          GeoCoord(lon: 20.000000, lat: 49.250000),
          GeoCoord(lon: 20.005000, lat: 49.255000),
          GeoCoord(lon: 20.012000, lat: 49.258000),
        ];
        final cum = buildCumulativeDistancesM(coords);
        final profile = <ElevationSample>[
          const ElevationSample(distanceM: 0, elevationM: 1050.5),
          ElevationSample(distanceM: cum[1], elevationM: 1210.0),
          ElevationSample(distanceM: cum[2], elevationM: 1380.2),
        ];
        const timestamps = <int?>[1755244800, 1755245100, 1755245400];

        final xml = GpxCodec.serialize(
          name: 'Grań Tatr & Orla <Perć>',
          coords: coords,
          elevationProfile: profile,
          trackTimestamps: timestamps,
          exportedAt: DateTime.utc(2026, 8, 15, 10, 0, 0),
        );

        expect(xml, contains('version="1.1"'));
        expect(xml, contains('&amp;'));
        expect(xml, contains('&lt;Perć&gt;'));

        final parsed = GpxCodec.parse(xml);
        expect(parsed.name, 'Grań Tatr & Orla <Perć>');
        expect(parsed.coords.length, 3);
        expect(parsed.coords[0].lat, closeTo(49.25, 1e-6));
        expect(parsed.coords[2].lon, closeTo(20.012, 1e-6));
        expect(parsed.distanceKm, closeTo(cum.last / 1000.0, 1e-3));
        expect(parsed.elevationProfile, isNotNull);
        expect(parsed.elevationProfile!.first.elevationM, closeTo(1050.5, 0.2));
        expect(parsed.elevationProfile!.last.elevationM, closeTo(1380.2, 0.2));
        expect(parsed.timestamps, timestamps);
        expect(parsed.tripDate, '2025-08-15');
      },
    );

    test(
      'falls back to rtept when trkpt is absent and uses fallback filename',
      () {
        const xml = '''
<?xml version="1.0" encoding="UTF-8"?>
<gpx version="1.1" xmlns="http://www.topografix.com/GPX/1/1">
  <rte>
    <rtept lat="49.250" lon="20.000"><ele>1000</ele></rtept>
    <rtept lat="49.260" lon="20.010"><ele>1150</ele></rtept>
  </rte>
</gpx>
''';
        final parsed = GpxCodec.parse(xml, fallbackName: 'babia-gora.gpx');
        expect(parsed.name, 'babia-gora');
        expect(parsed.coords.length, 2);
        expect(parsed.elevationProfile?.length, 2);
        expect(parsed.timestamps, isNull);
      },
    );

    test('throws GpxParseException on malformed XML or empty track', () {
      expect(
        () => GpxCodec.parse('<gpx><broken'),
        throwsA(isA<GpxParseException>()),
      );
      expect(
        () => GpxCodec.parse(
          '<gpx><trk><trkseg><trkpt lat="49.2" lon="20.0"/></trkseg></trk></gpx>',
        ),
        throwsA(isA<GpxParseException>()),
      );
      expect(
        () => GpxCodec.parse(
          '<gpx><trk><trkseg><trkpt lat="nan" lon="20.0"/><trkpt lat="999" lon="20.0"/></trkseg></trk></gpx>',
        ),
        throwsA(isA<GpxParseException>()),
      );
    });

    test(
      'sanitizes Polish diacritics into safe GPX filenames matching web',
      () {
        expect(
          GpxCodec.sanitizeFilename('Żółty szlak na Śnieżkę!'),
          'zolty-szlak-na-sniezke.gpx',
        );
        expect(GpxCodec.sanitizeFilename('   '), 'ridge-trasa.gpx');
      },
    );
  });
}
