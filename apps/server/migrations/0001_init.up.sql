CREATE EXTENSION IF NOT EXISTS postgis;

CREATE TABLE IF NOT EXISTS basemap_providers (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    group_name TEXT NOT NULL DEFAULT 'Topographic',
    kind TEXT NOT NULL DEFAULT 'raster',
    url TEXT NOT NULL,
    tile_size SMALLINT NOT NULL DEFAULT 256,
    max_zoom SMALLINT NOT NULL DEFAULT 14,
    attribution TEXT NOT NULL DEFAULT '',
    enabled BOOLEAN NOT NULL DEFAULT TRUE
);

INSERT INTO basemap_providers (id, name, group_name, kind, url, tile_size, max_zoom, attribution, enabled)
VALUES
    ('freemap', 'Freemap.sk Outdoor (Karpaty @2x)', 'Topographic', 'raster', 'https://outdoor.tiles.freemap.sk/{z}/{x}/{y}@2x', 256, 14, '© Freemap Slovakia, © OpenStreetMap', TRUE),
    ('opentopo', 'OpenTopoMap (Topo)', 'Topographic', 'raster', 'https://a.tile.opentopomap.org/{z}/{x}/{y}.png', 256, 14, '© OpenTopoMap, © OpenStreetMap', TRUE),
    ('esri', 'Esri Satelita', 'Satellite', 'raster', 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}', 256, 14, '© Esri', TRUE),
    ('osm', 'OpenStreetMap', 'Standard', 'raster', 'https://tile.openstreetmap.org/{z}/{x}/{y}.png', 256, 14, '© OpenStreetMap contributors', TRUE)
ON CONFLICT (id) DO NOTHING;

CREATE TABLE IF NOT EXISTS routes (
    id UUID PRIMARY KEY DEFAULT uuidv7(),
    name TEXT NOT NULL,
    distance_m DOUBLE PRECISION NOT NULL DEFAULT 0,
    ascent_m DOUBLE PRECISION NOT NULL DEFAULT 0,
    descent_m DOUBLE PRECISION NOT NULL DEFAULT 0,
    geojson JSONB NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);