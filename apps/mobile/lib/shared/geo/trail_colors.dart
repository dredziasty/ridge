/// PTTK/OSM hiking trail color definitions and MapLibre style expressions,
/// kept in exact parity with `apps/web/src/shared/geo/trailsAsset.ts`.
abstract final class TrailColors {
  static const String red = '#d62828';
  static const String blue = '#1d4ed8';
  static const String green = '#15803d';
  static const String yellow = '#eab308';
  static const String black = '#1f2937';
  static const String fallback = '#ff7b00';

  static const String sourceLayer = 'trails';
  static const int minZoom = 4;
  static const int maxZoom = 14;
  static const double offsetMultiplier = 3.5;

  /// Black PTTK trail hex value for contrast-aware dark-mode swatch borders.
  static const int blackHex = 0xFF1F2937;

  /// Ordered PTTK swatch hex palette for legend/layer preview bars.
  static const List<int> pttkSwatchHex = [
    0xFFD62828,
    0xFF1D4ED8,
    0xFF15803D,
    0xFFEAB308,
    blackHex,
  ];

  /// MapLibre `match` expression mapping vector tile `color` property to PTTK hex.
  static const List<Object> colorMatchExpression = <Object>[
    'match',
    <Object>['get', 'color'],
    'red',
    red,
    'blue',
    blue,
    'green',
    green,
    'yellow',
    yellow,
    'black',
    black,
    fallback,
  ];

  /// MapLibre `line-offset` expression separating parallel trails on shared ways.
  static const List<Object> lineOffsetExpression = <Object>[
    '*',
    <Object>[
      'number',
      <Object>['get', 'offset'],
      0,
    ],
    offsetMultiplier,
  ];

  /// Resolves a trail color tag into its hex color string.
  static String hexForColor(String? color) {
    return switch (color?.toLowerCase().trim()) {
      'red' => red,
      'blue' => blue,
      'green' => green,
      'yellow' => yellow,
      'black' => black,
      _ => fallback,
    };
  }
}
