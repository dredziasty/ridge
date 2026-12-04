CREATE TABLE IF NOT EXISTS studio_presets (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    name TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    is_default BOOLEAN NOT NULL DEFAULT FALSE,
    config JSONB NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_studio_presets_single_default
    ON studio_presets (is_default)
    WHERE is_default = TRUE;

INSERT INTO studio_presets (name, description, is_default, config)
SELECT * FROM (
    VALUES
        (
            'Magnes klasyczny',
            'Prostokątny magnes 100 mm na lodówkę (1 kolor STL)',
            TRUE,
            '{
              "mode": "inlay",
              "inlayOptions": {
                "size_mm": 100,
                "base_mm": 5.0,
                "z_scale": 1.5,
                "margin_pct": 15,
                "insert_width_mm": 2.4,
                "clearance_mm": 0.2,
                "protrude_mm": 0.6,
                "magnet_enabled": true,
                "magnet_diameter_mm": 10,
                "magnet_depth_mm": 2.2,
                "shape": "rectangle",
                "corner_radius_mm": 8,
                "keychain_hole_enabled": false,
                "keychain_hole_diameter_mm": 4.5,
                "square_crop": false,
                "label": {
                  "enabled": false,
                  "placement": "front_plaque",
                  "font_size_mm": 5.5,
                  "depth_mm": 0.8
                }
              },
              "colorOptions": {
                "enable_rock": true,
                "rock_min_elevation_m": 1550,
                "rock_min_slope_deg": 30,
                "enable_water": true,
                "water_level_pct": 0,
                "color_depth_mm": 1.2
              },
              "palette": {
                "terrain": "#5f7a54",
                "rock": "#8e949e",
                "water": "#3b82f6",
                "label": "#f8fafc"
              },
              "baseColor": "#e6e1d6",
              "insertColor": "#ef4444"
            }'::jsonb
        ),
        (
            'Heksagon AMS',
            'Kolekcjonerski magnes heksagonalny 95 mm (wielokolor 3MF)',
            FALSE,
            '{
              "mode": "multicolor",
              "inlayOptions": {
                "size_mm": 95,
                "base_mm": 5.0,
                "z_scale": 1.6,
                "margin_pct": 18,
                "insert_width_mm": 2.2,
                "clearance_mm": 0.2,
                "protrude_mm": 0.6,
                "magnet_enabled": true,
                "magnet_diameter_mm": 10,
                "magnet_depth_mm": 2.2,
                "shape": "hexagon",
                "corner_radius_mm": 8,
                "keychain_hole_enabled": false,
                "keychain_hole_diameter_mm": 4.5,
                "square_crop": true,
                "label": {
                  "enabled": false,
                  "placement": "bottom_deboss",
                  "font_size_mm": 5.0,
                  "depth_mm": 0.6
                }
              },
              "colorOptions": {
                "enable_rock": true,
                "rock_min_elevation_m": 1550,
                "rock_min_slope_deg": 30,
                "enable_water": true,
                "water_level_pct": 0,
                "color_depth_mm": 1.2
              },
              "palette": {
                "terrain": "#5f7a54",
                "rock": "#8e949e",
                "water": "#3b82f6",
                "label": "#f8fafc"
              },
              "baseColor": "#e6e1d6",
              "insertColor": "#f97316"
            }'::jsonb
        ),
        (
            'Brelok',
            'Kompaktowy brelok 55 mm z zaokrąglonymi rogami i oczkiem',
            FALSE,
            '{
              "mode": "inlay",
              "inlayOptions": {
                "size_mm": 55,
                "base_mm": 4.0,
                "z_scale": 1.4,
                "margin_pct": 18,
                "insert_width_mm": 1.8,
                "clearance_mm": 0.2,
                "protrude_mm": 0.5,
                "magnet_enabled": false,
                "magnet_diameter_mm": 10,
                "magnet_depth_mm": 2.2,
                "shape": "rounded_rect",
                "corner_radius_mm": 7,
                "keychain_hole_enabled": true,
                "keychain_hole_diameter_mm": 4.5,
                "square_crop": false,
                "label": {
                  "enabled": false,
                  "placement": "bottom_deboss",
                  "font_size_mm": 4.5,
                  "depth_mm": 0.6
                }
              },
              "colorOptions": {
                "enable_rock": true,
                "rock_min_elevation_m": 1550,
                "rock_min_slope_deg": 30,
                "enable_water": true,
                "water_level_pct": 0,
                "color_depth_mm": 1.2
              },
              "palette": {
                "terrain": "#5f7a54",
                "rock": "#8e949e",
                "water": "#3b82f6",
                "label": "#f8fafc"
              },
              "baseColor": "#333942",
              "insertColor": "#f97316"
            }'::jsonb
        ),
        (
            'Model ekspozycyjny AMS',
            'Duży model 160 mm z tabliczką czołową 3D (wielokolor 3MF)',
            FALSE,
            '{
              "mode": "multicolor",
              "inlayOptions": {
                "size_mm": 160,
                "base_mm": 7.0,
                "z_scale": 1.8,
                "margin_pct": 15,
                "insert_width_mm": 2.6,
                "clearance_mm": 0.2,
                "protrude_mm": 0.7,
                "magnet_enabled": false,
                "magnet_diameter_mm": 10,
                "magnet_depth_mm": 2.2,
                "shape": "rectangle",
                "corner_radius_mm": 8,
                "keychain_hole_enabled": false,
                "keychain_hole_diameter_mm": 4.5,
                "square_crop": false,
                "label": {
                  "enabled": true,
                  "placement": "front_plaque",
                  "font_size_mm": 6.0,
                  "depth_mm": 0.8
                }
              },
              "colorOptions": {
                "enable_rock": true,
                "rock_min_elevation_m": 1550,
                "rock_min_slope_deg": 30,
                "enable_water": true,
                "water_level_pct": 0,
                "color_depth_mm": 1.2
              },
              "palette": {
                "terrain": "#5f7a54",
                "rock": "#8e949e",
                "water": "#3b82f6",
                "label": "#f8fafc"
              },
              "baseColor": "#e6e1d6",
              "insertColor": "#ef4444"
            }'::jsonb
        )
) AS seed(name, description, is_default, config)
WHERE NOT EXISTS (SELECT 1 FROM studio_presets);
