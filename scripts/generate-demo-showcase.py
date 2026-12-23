#!/usr/bin/env python3
"""
Generate static showcase route bundles for Ridge demo mode under `apps/web/public/demo/`.

Supports two modes:
  1. `--offline` (default): routes trails directly via `ridge-tools` (`export-demo-routes`)
     using `data/poland-trails.bin` + `data/mountains-full.osm.pbf`, fetches public AWS
     Terrarium z13 elevation PNG tiles, rasterizes OSM water polygons, and writes exact
     `decodeDemBuffer`-compatible `dem.bin`, `places.json`, `route.json`, and `manifest.json`.
  2. `--api-url http://127.0.0.1:3001`: calls a running `ridge-server` with
     `RIDGE_DEMO_ENABLED=true` via `/demo/routing` and `/demo/terrain`.

Usage:
  python scripts/generate-demo-showcase.py
  python scripts/generate-demo-showcase.py --api-url http://127.0.0.1:3001
"""

from __future__ import annotations

import argparse
import base64
import http.cookiejar
import json
import math
import struct
import subprocess
import urllib.error
import urllib.parse
import urllib.request
import zlib
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_OUT_DIR = ROOT / "apps" / "web" / "public" / "demo"

METERS_PER_DEG_LAT = 111_319.490_793_273_58
MIN_SPAN_M = 200.0
MIN_MARGIN_M = 250.0
TERRARIUM_ZOOM = 13
TERRARIUM_URL = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png"

SHOWCASE_DEM_CROP = {
    "marginPct": 70.0,
    "rotationDeg": 0.0,
    "offsetXPct": 0.0,
    "offsetYPct": 0.0,
    "squareCrop": True,
}
SHOWCASE_DEM_MAX_GRID = 320
SHOWCASE_PLACES_LIMIT = 30

SHOWCASE_ROUTES: list[dict[str, Any]] = [
    {
        "slug": "morskie-oko-rysy",
        "name": "Rysy znad Morskiego Oka",
        "region": "Tatry Wysokie",
        "description": "Klasyczne podejście znad Morskiego Oka i Czarnego Stawu na najwyższy szczyt Polski (2499 m n.p.m.).",
        "tags": ["Tatry", "KGP", "Jeziora"],
        "waypoints": [
            [20.07105, 49.20142],
            [20.07570, 49.19040],
            [20.08846, 49.17932],
        ],
        "default_studio_config": {
            "mode": "multicolor",
            "inlayOptions": {
                "size_mm": 120,
                "base_mm": 5.5,
                "z_scale": 1.6,
                "margin_pct": 18,
                "insert_width_mm": 2.4,
                "clearance_mm": 0.2,
                "protrude_mm": 0.6,
                "mount_type": "magnet_center",
                "magnet_enabled": True,
                "magnet_diameter_mm": 10,
                "magnet_depth_mm": 2.2,
                "shape": "rectangle",
                "corner_radius_mm": 8,
                "keychain_hole_enabled": False,
                "keychain_hole_diameter_mm": 4.5,
                "rotation_deg": 0,
                "offset_x_pct": 0,
                "offset_y_pct": 0,
                "square_crop": False,
                "label": {
                    "enabled": True,
                    "title": "Rysy",
                    "subtitle": "2499 m · Tatry Wysokie",
                    "placement": "front_plaque",
                    "font_size_mm": 5.5,
                    "depth_mm": 0.8,
                },
                "peak_markers": {
                    "enabled": True,
                    "style": "cone",
                    "height_mm": 2.4,
                    "size_mm": 2.6,
                },
            },
            "colorOptions": {
                "enable_rock": True,
                "rock_min_elevation_m": 1600,
                "rock_min_slope_deg": 28,
                "enable_water": True,
                "water_level_pct": 0,
                "color_depth_mm": 1.2,
            },
            "palette": {
                "terrain": "#5f7a54",
                "rock": "#8e949e",
                "water": "#3b82f6",
                "label": "#f8fafc",
            },
            "baseColor": "#e6e1d6",
            "insertColor": "#ef4444",
            "activePresetId": None,
            "demSource": "terrarium",
        },
    },
    {
        "slug": "dolina-pieciu-stawow",
        "name": "Dolina Pięciu Stawów i Kozi Wierch",
        "region": "Tatry Wysokie",
        "description": "Wysokogórska pętla nad pięcioma tatrzańskimi stawami przez Zawrat i Kozi Wierch (2291 m n.p.m.).",
        "tags": ["Tatry", "Pętla", "Jeziora"],
        "waypoints": [
            [20.04874, 49.21363],
            [20.01639, 49.21909],
            [20.02871, 49.21832],
            [20.04874, 49.21363],
        ],
        "default_studio_config": {
            "mode": "multicolor",
            "inlayOptions": {
                "size_mm": 110,
                "base_mm": 5.0,
                "z_scale": 1.7,
                "margin_pct": 20,
                "insert_width_mm": 2.2,
                "clearance_mm": 0.2,
                "protrude_mm": 0.6,
                "mount_type": "magnet_center",
                "magnet_enabled": True,
                "magnet_diameter_mm": 10,
                "magnet_depth_mm": 2.2,
                "shape": "hexagon",
                "corner_radius_mm": 8,
                "keychain_hole_enabled": False,
                "keychain_hole_diameter_mm": 4.5,
                "rotation_deg": 0,
                "offset_x_pct": 0,
                "offset_y_pct": 0,
                "square_crop": True,
                "label": {
                    "enabled": False,
                    "title": "Dolina Pięciu Stawów",
                    "subtitle": "Kozi Wierch · 2291 m",
                    "placement": "bottom_deboss",
                    "font_size_mm": 5.0,
                    "depth_mm": 0.6,
                },
                "peak_markers": {
                    "enabled": True,
                    "style": "cone",
                    "height_mm": 2.4,
                    "size_mm": 2.6,
                },
            },
            "colorOptions": {
                "enable_rock": True,
                "rock_min_elevation_m": 1650,
                "rock_min_slope_deg": 28,
                "enable_water": True,
                "water_level_pct": 0,
                "color_depth_mm": 1.2,
            },
            "palette": {
                "terrain": "#5f7a54",
                "rock": "#8e949e",
                "water": "#3b82f6",
                "label": "#f8fafc",
            },
            "baseColor": "#e6e1d6",
            "insertColor": "#f97316",
            "activePresetId": "demo-preset-hexagon-ams",
            "demSource": "terrarium",
        },
    },
    {
        "slug": "babia-gora",
        "name": "Babia Góra przez Perć Akademików",
        "region": "Beskid Żywiecki",
        "description": "Kultowa pętla z Przełęczy Krowiarki przez Markowe Szczawiny, Perć Akademików i Diablak (1725 m n.p.m.).",
        "tags": ["Beskidy", "KGP", "Pętla"],
        "waypoints": [
            [19.58269, 49.58815],
            [19.51676, 49.58779],
            [19.52933, 49.57302],
            [19.56332, 49.58457],
            [19.58269, 49.58815],
        ],
        "default_studio_config": {
            "mode": "inlay",
            "inlayOptions": {
                "size_mm": 115,
                "base_mm": 5.0,
                "z_scale": 1.8,
                "margin_pct": 16,
                "insert_width_mm": 2.4,
                "clearance_mm": 0.2,
                "protrude_mm": 0.6,
                "mount_type": "magnet_center",
                "magnet_enabled": True,
                "magnet_diameter_mm": 10,
                "magnet_depth_mm": 2.2,
                "shape": "rounded_rect",
                "corner_radius_mm": 8,
                "keychain_hole_enabled": False,
                "keychain_hole_diameter_mm": 4.5,
                "rotation_deg": 0,
                "offset_x_pct": 0,
                "offset_y_pct": 0,
                "square_crop": False,
                "label": {
                    "enabled": True,
                    "title": "Babia Góra",
                    "subtitle": "1725 m · Beskid Żywiecki",
                    "placement": "front_plaque",
                    "font_size_mm": 5.5,
                    "depth_mm": 0.8,
                },
                "peak_markers": {
                    "enabled": True,
                    "style": "cone",
                    "height_mm": 2.4,
                    "size_mm": 2.6,
                },
            },
            "colorOptions": {
                "enable_rock": True,
                "rock_min_elevation_m": 1450,
                "rock_min_slope_deg": 28,
                "enable_water": True,
                "water_level_pct": 0,
                "color_depth_mm": 1.2,
            },
            "palette": {
                "terrain": "#5f7a54",
                "rock": "#8e949e",
                "water": "#3b82f6",
                "label": "#f8fafc",
            },
            "baseColor": "#e6e1d6",
            "insertColor": "#ef4444",
            "activePresetId": None,
            "demSource": "terrarium",
        },
    },
    {
        "slug": "sniezka",
        "name": "Śnieżka przez Samotnię",
        "region": "Karkonosze",
        "description": "Widokowa trasa obok Kotła Małego Stawu i schroniska Samotnia na najwyższy szczyt Sudetów (1603 m n.p.m.).",
        "tags": ["Karkonosze", "KGP", "Jeziora"],
        "waypoints": [
            [15.70261, 50.74903],
            [15.70838, 50.75080],
            [15.72896, 50.73952],
            [15.73961, 50.73603],
            [15.73032, 50.74664],
        ],
        "default_studio_config": {
            "mode": "multicolor",
            "inlayOptions": {
                "size_mm": 120,
                "base_mm": 5.5,
                "z_scale": 1.9,
                "margin_pct": 18,
                "insert_width_mm": 2.4,
                "clearance_mm": 0.2,
                "protrude_mm": 0.6,
                "mount_type": "magnet_center",
                "magnet_enabled": True,
                "magnet_diameter_mm": 10,
                "magnet_depth_mm": 2.2,
                "shape": "rectangle",
                "corner_radius_mm": 8,
                "keychain_hole_enabled": False,
                "keychain_hole_diameter_mm": 4.5,
                "rotation_deg": 0,
                "offset_x_pct": 0,
                "offset_y_pct": 0,
                "square_crop": False,
                "label": {
                    "enabled": True,
                    "title": "Śnieżka",
                    "subtitle": "1603 m · Karkonosze",
                    "placement": "front_plaque",
                    "font_size_mm": 5.5,
                    "depth_mm": 0.8,
                },
                "peak_markers": {
                    "enabled": True,
                    "style": "cone",
                    "height_mm": 2.4,
                    "size_mm": 2.6,
                },
            },
            "colorOptions": {
                "enable_rock": True,
                "rock_min_elevation_m": 1360,
                "rock_min_slope_deg": 25,
                "enable_water": True,
                "water_level_pct": 0,
                "color_depth_mm": 1.2,
            },
            "palette": {
                "terrain": "#5f7a54",
                "rock": "#8e949e",
                "water": "#3b82f6",
                "label": "#f8fafc",
            },
            "baseColor": "#e6e1d6",
            "insertColor": "#ef4444",
            "activePresetId": None,
            "demSource": "terrarium",
        },
    },
]


def haversine_m(a: list[float], b: list[float]) -> float:
    r = 6_371_000.0
    lat1, lat2 = math.radians(a[1]), math.radians(b[1])
    dlat = lat2 - lat1
    dlon = math.radians(b[0] - a[0])
    s = math.sin(dlat / 2) ** 2 + math.cos(lat1) * math.cos(lat2) * math.sin(dlon / 2) ** 2
    return 2.0 * r * math.asin(min(1.0, math.sqrt(s)))


def compute_ascent_m(profile: list[dict[str, float]] | None) -> float | None:
    if not profile or len(profile) < 2:
        return None
    total = 0.0
    for i in range(1, len(profile)):
        diff = profile[i]["elevation_m"] - profile[i - 1]["elevation_m"]
        if diff > 0:
            total += diff
    return round(total, 1)


def simplify_rdp(coords: list[list[float]], tolerance: float, max_points: int) -> list[list[float]]:
    if len(coords) <= 2:
        return list(coords)
    tol_sq = tolerance * tolerance
    keep = [False] * len(coords)
    keep[0] = True
    keep[-1] = True
    stack = [(0, len(coords) - 1)]
    while stack:
        start, end = stack.pop()
        if end <= start + 1:
            continue
        ax, ay = coords[start]
        bx, by = coords[end]
        abx, aby = bx - ax, by - ay
        ab_len_sq = abx * abx + aby * aby
        max_d_sq = -1.0
        max_idx = start
        for i in range(start + 1, end):
            px, py = coords[i]
            if ab_len_sq > 1e-18:
                t = max(0.0, min(1.0, ((px - ax) * abx + (py - ay) * aby) / ab_len_sq))
                dx = px - (ax + t * abx)
                dy = py - (ay + t * aby)
            else:
                dx = px - ax
                dy = py - ay
            d_sq = dx * dx + dy * dy
            if d_sq > max_d_sq:
                max_d_sq = d_sq
                max_idx = i
        if max_d_sq > tol_sq and start < max_idx < end:
            keep[max_idx] = True
            stack.append((start, max_idx))
            stack.append((max_idx, end))

    out = [pt for pt, k in zip(coords, keep) if k]
    if len(out) > max_points >= 2:
        step = (len(out) - 1) / (max_points - 1)
        out = [out[min(len(out) - 1, round(i * step))] for i in range(max_points)]
    return out


def format_svg_num(val: float) -> str:
    rounded = round(val * 10.0) / 10.0
    if abs(rounded) < 0.05:
        rounded = 0.0
    if abs(rounded - round(rounded)) < 1e-9:
        return str(int(round(rounded)))
    return f"{rounded:.1f}"


def build_thumbnail_path(coords: list[list[float]]) -> str | None:
    if len(coords) < 2:
        return None
    viewbox = 44.0
    padding = 5.0
    min_lon = min(c[0] for c in coords)
    max_lon = max(c[0] for c in coords)
    min_lat = min(c[1] for c in coords)
    max_lat = max(c[1] for c in coords)
    mid_lat = 0.5 * (min_lat + max_lat)
    cos_lat = max(abs(math.cos(math.radians(mid_lat))), 1e-4)
    span_x = (max_lon - min_lon) * cos_lat
    span_y = max_lat - min_lat
    span = max(span_x, span_y)
    if span < 1e-9:
        return "M22 22L22 22"
    drawable = viewbox - 2.0 * padding
    geo_span = max(max_lon - min_lon, max_lat - min_lat)
    tol = (geo_span / drawable) * 0.65
    simplified = simplify_rdp(coords, tol, 36)
    scale = drawable / span
    offset_x = padding + (drawable - span_x * scale) * 0.5
    offset_y = padding + (drawable - span_y * scale) * 0.5

    parts: list[str] = []
    prev_q: tuple[int, int] | None = None
    for idx, (lon, lat) in enumerate(simplified):
        px = offset_x + (lon - min_lon) * cos_lat * scale
        py = viewbox - (offset_y + (lat - min_lat) * scale)
        q = (round(px * 10.0), round(py * 10.0))
        if 0 < idx < len(simplified) - 1 and prev_q == q:
            continue
        prev_q = q
        cmd = "M" if not parts else "L"
        parts.append(f"{cmd}{format_svg_num(px)} {format_svg_num(py)}")
    return "".join(parts) if parts else None


def point_in_ring(px: float, py: float, ring: list[list[float]]) -> bool:
    inside = False
    for i in range(len(ring) - 1):
        x1, y1 = ring[i]
        x2, y2 = ring[i + 1]
        if ((y1 > py) != (y2 > py)) and (px < (x2 - x1) * (py - y1) / (y2 - y1) + x1):
            inside = not inside
    return inside


def point_to_polyline_dist_m(pt: list[float], poly: list[list[float]]) -> float:
    best_sq = float("inf")
    px, py = pt
    for i in range(len(poly) - 1):
        ax, ay = poly[i]
        bx, by = poly[i + 1]
        abx, aby = bx - ax, by - ay
        ab_sq = abx * abx + aby * aby
        t = 0.0 if ab_sq <= 1e-12 else max(0.0, min(1.0, ((px - ax) * abx + (py - ay) * aby) / ab_sq))
        dx = px - (ax + t * abx)
        dy = py - (ay + t * aby)
        d_sq = dx * dx + dy * dy
        if d_sq < best_sq:
            best_sq = d_sq
    return math.sqrt(best_sq) if math.isfinite(best_sq) else 1e9


def build_local_projection(coords: list[list[float]], crop: dict[str, Any]) -> tuple[dict[str, float], list[list[float]]]:
    min_lon = min(c[0] for c in coords)
    max_lon = max(c[0] for c in coords)
    min_lat = min(c[1] for c in coords)
    max_lat = max(c[1] for c in coords)
    center_lon = 0.5 * (min_lon + max_lon)
    center_lat = 0.5 * (min_lat + max_lat)
    meters_per_deg_lon = METERS_PER_DEG_LAT * max(math.cos(math.radians(center_lat)), 1e-6)
    theta = math.radians(float(crop["rotationDeg"]))
    cos_rot, sin_rot = math.cos(theta), math.sin(theta)

    rotated = []
    min_x = min_y = float("inf")
    max_x = max_y = float("-inf")
    for lon, lat in coords:
        gx = (lon - center_lon) * meters_per_deg_lon
        gy = (lat - center_lat) * METERS_PER_DEG_LAT
        rx = gx * cos_rot + gy * sin_rot
        ry = -gx * sin_rot + gy * cos_rot
        min_x, max_x = min(min_x, rx), max(max_x, rx)
        min_y, max_y = min(min_y, ry), max(max_y, ry)
        rotated.append([rx, ry])

    raw_x = max(max_x - min_x, MIN_SPAN_M)
    raw_y = max(max_y - min_y, MIN_SPAN_M)
    if crop["squareCrop"]:
        span_x = span_y = max(raw_x, raw_y)
    else:
        span_x, span_y = raw_x, raw_y
    margin_m = max(max(span_x, span_y) * (float(crop["marginPct"]) / 100.0), MIN_MARGIN_M)
    width_m = span_x + 2.0 * margin_m
    depth_m = span_y + 2.0 * margin_m
    shift_x = (float(crop["offsetXPct"]) / 100.0) * width_m
    shift_y = (float(crop["offsetYPct"]) / 100.0) * depth_m
    origin_x = 0.5 * (min_x + max_x) - 0.5 * span_x - margin_m + shift_x
    origin_y = 0.5 * (min_y + max_y) - 0.5 * span_y - margin_m + shift_y

    proj = {
        "center_lon": center_lon,
        "center_lat": center_lat,
        "meters_per_deg_lon": meters_per_deg_lon,
        "cos_rot": cos_rot,
        "sin_rot": sin_rot,
        "origin_x": origin_x,
        "origin_y": origin_y,
        "width_m": width_m,
        "depth_m": depth_m,
    }
    route_local = [[rx - origin_x, ry - origin_y] for rx, ry in rotated]
    return proj, route_local


def proj_point(proj: dict[str, float], lon: float, lat: float) -> list[float]:
    gx = (lon - proj["center_lon"]) * proj["meters_per_deg_lon"]
    gy = (lat - proj["center_lat"]) * METERS_PER_DEG_LAT
    rx = gx * proj["cos_rot"] + gy * proj["sin_rot"]
    ry = -gx * proj["sin_rot"] + gy * proj["cos_rot"]
    return [rx - proj["origin_x"], ry - proj["origin_y"]]


def unproj_point(proj: dict[str, float], x_local: float, y_local: float) -> tuple[float, float]:
    rx = proj["origin_x"] + x_local
    ry = proj["origin_y"] + y_local
    gx = rx * proj["cos_rot"] - ry * proj["sin_rot"]
    gy = rx * proj["sin_rot"] + ry * proj["cos_rot"]
    return (
        proj["center_lon"] + gx / proj["meters_per_deg_lon"],
        proj["center_lat"] + gy / METERS_PER_DEG_LAT,
    )


def decode_png_rgb(data: bytes) -> tuple[int, int, bytearray]:
    """Pure-stdlib 8-bit RGB/RGBA PNG decoder for AWS Terrarium elevation tiles."""
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise RuntimeError("Invalid PNG header")
    pos = 8
    width = height = 0
    color_type = 0
    idat = bytearray()
    while pos < len(data):
        length, ctype = struct.unpack_from(">I4s", data, pos)
        pos += 8
        chunk = data[pos : pos + length]
        pos += length + 4
        if ctype == b"IHDR":
            width, height, bit_depth, color_type, _, _, interlace = struct.unpack(">IIBBBBB", chunk)
            if bit_depth != 8 or interlace != 0 or color_type not in (2, 6):
                raise RuntimeError(f"Unsupported PNG format: depth={bit_depth}, color={color_type}")
        elif ctype == b"IDAT":
            idat.extend(chunk)
        elif ctype == b"IEND":
            break

    bpp = 3 if color_type == 2 else 4
    stride = width * bpp
    raw = zlib.decompress(bytes(idat))
    recon = bytearray(height * stride)
    src = 0
    for y in range(height):
        flt = raw[src]
        src += 1
        row_out = y * stride
        prev_out = (y - 1) * stride
        for i in range(stride):
            x = raw[src + i]
            a = recon[row_out + i - bpp] if i >= bpp else 0
            b = recon[prev_out + i] if y > 0 else 0
            c = recon[prev_out + i - bpp] if (y > 0 and i >= bpp) else 0
            if flt == 0:
                val = x
            elif flt == 1:
                val = (x + a) & 0xFF
            elif flt == 2:
                val = (x + b) & 0xFF
            elif flt == 3:
                val = (x + ((a + b) >> 1)) & 0xFF
            elif flt == 4:
                p = a + b - c
                pa, pb, pc = abs(p - a), abs(p - b), abs(p - c)
                pr = a if (pa <= pb and pa <= pc) else (b if pb <= pc else c)
                val = (x + pr) & 0xFF
            else:
                raise RuntimeError(f"Unsupported PNG filter {flt}")
            recon[row_out + i] = val
        src += stride

    if bpp == 3:
        return width, height, recon
    rgb = bytearray(width * height * 3)
    for i in range(width * height):
        rgb[i * 3 : i * 3 + 3] = recon[i * 4 : i * 4 + 3]
    return width, height, rgb


class TerrariumSampler:
    def __init__(self, zoom: int = TERRARIUM_ZOOM) -> None:
        self.zoom = zoom
        self.tiles: dict[tuple[int, int], tuple[int, int, bytearray]] = {}

    def _get_tile(self, tx: int, ty: int) -> tuple[int, int, bytearray]:
        key = (tx, ty)
        if key not in self.tiles:
            url = TERRARIUM_URL.format(z=self.zoom, x=tx, y=ty)
            req = urllib.request.Request(url, headers={"User-Agent": "ridge-showcase-generator/1.0"})
            with urllib.request.urlopen(req, timeout=30) as resp:
                png_bytes = resp.read()
            self.tiles[key] = decode_png_rgb(png_bytes)
        return self.tiles[key]

    def sample(self, lon: float, lat: float) -> float:
        n = 1 << self.zoom
        lat_rad = math.radians(max(-85.0511, min(85.0511, lat)))
        fx = (lon + 180.0) / 360.0 * n
        fy = (1.0 - math.asinh(math.tan(lat_rad)) / math.pi) * 0.5 * n
        px_global = fx * 256.0
        py_global = fy * 256.0

        def pixel_elev(gx: int, gy: int) -> float:
            tx = (gx // 256) % n
            ty = max(0, min(n - 1, gy // 256))
            px = gx - (gx // 256) * 256
            py = gy - (gy // 256) * 256
            w, _, rgb = self._get_tile(tx, ty)
            idx = (py * w + px) * 3
            return (rgb[idx] * 256.0 + rgb[idx + 1] + rgb[idx + 2] / 256.0) - 32768.0

        x0 = math.floor(px_global - 0.5)
        y0 = math.floor(py_global - 0.5)
        tx = (px_global - 0.5) - x0
        ty = (py_global - 0.5) - y0
        z00 = pixel_elev(x0, y0)
        z10 = pixel_elev(x0 + 1, y0)
        z01 = pixel_elev(x0, y0 + 1)
        z11 = pixel_elev(x0 + 1, y0 + 1)
        return (z00 + (z10 - z00) * tx) * (1.0 - ty) + (z01 + (z11 - z01) * tx) * ty


def rasterize_water_polygons(
    polygons: list[list[list[float]]],
    cell_cols: int,
    cell_rows: int,
    proj: dict[str, float],
) -> bytes:
    mask = bytearray(cell_cols * cell_rows)
    dx_m = proj["width_m"] / cell_cols
    dy_m = proj["depth_m"] / cell_rows
    for raw_ring in polygons:
        ring = [proj_point(proj, p[0], p[1]) for p in raw_ring]
        if len(ring) < 4:
            continue
        if ring[0] != ring[-1]:
            ring.append(ring[0])
        min_x = min(p[0] for p in ring)
        max_x = max(p[0] for p in ring)
        min_y = min(p[1] for p in ring)
        max_y = max(p[1] for p in ring)
        c0 = max(0, math.floor(min_x / dx_m))
        c1 = min(cell_cols - 1, max(0, math.ceil(max_x / dx_m)))
        r0 = max(0, math.floor(min_y / dy_m))
        r1 = min(cell_rows - 1, max(0, math.ceil(max_y / dy_m)))
        for r in range(r0, r1 + 1):
            cy = (r + 0.5) * dy_m
            row_off = r * cell_cols
            for c in range(c0, c1 + 1):
                if mask[row_off + c]:
                    continue
                if point_in_ring((c + 0.5) * dx_m, cy, ring):
                    mask[row_off + c] = 1
    return bytes(mask)


def build_profile_places(
    coords: list[list[float]], places_items: list[dict[str, Any]]
) -> list[dict[str, Any]]:
    if len(coords) < 2:
        return []
    cum = [0.0]
    for i in range(1, len(coords)):
        cum.append(cum[-1] + haversine_m(coords[i - 1], coords[i]))

    results: list[dict[str, Any]] = []
    for place in places_items:
        if place.get("kind") not in ("peak", "saddle", "hut"):
            continue
        p_lon = float(place["lon"])
        p_lat = float(place["lat"])
        best_dist = float("inf")
        best_route_m = 0.0
        for idx, c in enumerate(coords):
            d = haversine_m(c, [p_lon, p_lat])
            if d < best_dist:
                best_dist = d
                best_route_m = cum[idx]
        if best_dist > 180.0:
            continue
        results.append(
            {
                "id": place["id"],
                "name": place["name"],
                "kind": place["kind"],
                "elevation_m": place.get("elevation_m"),
                "lon": p_lon,
                "lat": p_lat,
                "route_distance_m": round(best_route_m, 1),
                "distance_to_route_m": round(best_dist, 1),
                "importance": int(place.get("importance", 0)),
                "priority_rank": 0,
            }
        )
    results.sort(key=lambda item: item["route_distance_m"])
    for idx, item in enumerate(results):
        item["priority_rank"] = idx + 1
    return results


def round_coord(coord: list[float]) -> list[float]:
    return [round(float(coord[0]), 6), round(float(coord[1]), 6)]


def generate_offline(out_dir: Path, graph_path: str, pbf_path: str) -> list[dict[str, Any]]:
    req_payload = json.dumps(
        [{"slug": s["slug"], "waypoints": s["waypoints"]} for s in SHOWCASE_ROUTES]
    )
    print(f"Running ridge-tools export-demo-routes ({graph_path}, {pbf_path})...")
    proc = subprocess.run(
        [
            "cargo",
            "run",
            "--release",
            "-p",
            "ridge-tools",
            "--bin",
            "export-demo-routes",
            "--",
            graph_path,
            pbf_path,
        ],
        input=req_payload,
        text=True,
        capture_output=True,
        cwd=str(ROOT),
        check=True,
    )
    if proc.stderr:
        print(proc.stderr.strip())
    routed_list = {item["slug"]: item for item in json.loads(proc.stdout)}

    sampler = TerrariumSampler(TERRARIUM_ZOOM)
    manifest_items: list[dict[str, Any]] = []

    for spec in SHOWCASE_ROUTES:
        slug = spec["slug"]
        route_id = f"demo-showcase-{slug}"
        routed = routed_list[slug]
        coords = [round_coord(c) for c in routed["coordinates"]]
        total_km = float(routed["distance_km"])
        print(f"\nSampling Terrarium DEM for '{slug}' ({spec['name']})...")

        # Sample route elevation profile
        cum_m = 0.0
        profile: list[dict[str, float]] = []
        for idx, c in enumerate(coords):
            if idx > 0:
                cum_m += haversine_m(coords[idx - 1], c)
            profile.append(
                {
                    "distance_m": round(cum_m, 1),
                    "elevation_m": round(sampler.sample(c[0], c[1]), 1),
                }
            )
        ascent_m = compute_ascent_m(profile)
        thumbnail_path = build_thumbnail_path(coords)

        proj, route_local = build_local_projection(coords, SHOWCASE_DEM_CROP)
        max_span = max(proj["width_m"], proj["depth_m"])
        cols = max(32, min(SHOWCASE_DEM_MAX_GRID, round((proj["width_m"] / max_span) * (SHOWCASE_DEM_MAX_GRID - 1)) + 1))
        rows = max(32, min(SHOWCASE_DEM_MAX_GRID, round((proj["depth_m"] / max_span) * (SHOWCASE_DEM_MAX_GRID - 1)) + 1))

        elevs = []
        for r in range(rows):
            y_local = (r / (rows - 1)) * proj["depth_m"]
            for c in range(cols):
                x_local = (c / (cols - 1)) * proj["width_m"]
                lon, lat = unproj_point(proj, x_local, y_local)
                elevs.append(sampler.sample(lon, lat))

        water_mask = rasterize_water_polygons(
            routed["water_polygons"], cols - 1, rows - 1, proj
        )
        water_cells = sum(1 for b in water_mask if b != 0)
        has_water = water_cells > 0
        flags = 1 if has_water else 0  # bits 1..2 == 0 => terrarium

        buf = bytearray()
        buf.extend(struct.pack("<IIIIdd", cols, rows, len(route_local), flags, proj["width_m"], proj["depth_m"]))
        buf.extend(struct.pack(f"<{len(elevs)}f", *elevs))
        flat_route = [v for pt in route_local for v in pt]
        buf.extend(struct.pack(f"<{len(flat_route)}f", *flat_route))
        if has_water:
            buf.extend(water_mask)

        # Project and rank places identically to server `find_route_places`
        pad_x = proj["width_m"] * 0.02
        pad_y = proj["depth_m"] * 0.02
        places_items: list[dict[str, Any]] = []
        for p in routed["places"]:
            x_m, y_m = proj_point(proj, float(p["lon"]), float(p["lat"]))
            if x_m < pad_x or x_m > proj["width_m"] - pad_x or y_m < pad_y or y_m > proj["depth_m"] - pad_y:
                continue
            dist_m = point_to_polyline_dist_m([x_m, y_m], route_local)
            places_items.append(
                {
                    "id": p["id"],
                    "name": p["name"],
                    "kind": p["kind"],
                    "elevation_m": p.get("elevation_m"),
                    "lon": round(float(p["lon"]), 6),
                    "lat": round(float(p["lat"]), 6),
                    "x_m": round(x_m, 1),
                    "y_m": round(y_m, 1),
                    "distance_to_route_m": round(dist_m),
                    "on_route": dist_m <= 250.0,
                    "importance": int(p.get("importance", 0)),
                }
            )

        def place_rank(item: dict[str, Any]) -> tuple[int, int, int, str]:
            on_r = item["on_route"]
            kind = item["kind"]
            group = (
                0 if (on_r and kind == "peak")
                else 1 if (on_r and kind == "hut")
                else 2 if on_r
                else 3 if kind == "peak"
                else 4 if kind == "hut"
                else 5
            )
            elev = item["elevation_m"] if item["elevation_m"] is not None else -1
            return (group, -elev, -item["importance"], item["name"])

        places_items.sort(key=place_rank)
        places_items = places_items[:SHOWCASE_PLACES_LIMIT]
        places_payload = {"items": places_items, "indexed": True}
        profile_places = build_profile_places(coords, places_items)

        studio_cfg = json.loads(json.dumps(spec["default_studio_config"]))
        peaks = [p for p in places_items if p["kind"] == "peak"]
        if studio_cfg["inlayOptions"]["peak_markers"]["enabled"] and peaks:
            top = peaks[0]
            studio_cfg["inlayOptions"]["peak_markers"]["points_geo"] = [
                {
                    "id": top["id"],
                    "name": top["name"],
                    "lon": top["lon"],
                    "lat": top["lat"],
                    "elevation_m": top.get("elevation_m"),
                }
            ]

        route_dir = out_dir / slug
        route_dir.mkdir(parents=True, exist_ok=True)
        (route_dir / "dem.bin").write_bytes(bytes(buf))
        (route_dir / "places.json").write_text(
            json.dumps(places_payload, ensure_ascii=False, separators=(",", ":")),
            encoding="utf-8",
        )
        route_payload = {
            "id": route_id,
            "slug": slug,
            "name": spec["name"],
            "region": spec["region"],
            "description": spec["description"],
            "distance_km": round(total_km, 2),
            "ascent_m": ascent_m,
            "tags": spec["tags"],
            "thumbnail_path": thumbnail_path,
            "waypoints": [round_coord(wp) for wp in spec["waypoints"]],
            "route_coords": coords,
            "elevation_profile": profile,
            "profile_places": profile_places,
            "dem_crop": SHOWCASE_DEM_CROP,
            "dem_source": "terrarium",
            "default_studio_config": studio_cfg,
        }
        (route_dir / "route.json").write_text(
            json.dumps(route_payload, ensure_ascii=False, separators=(",", ":")),
            encoding="utf-8",
        )
        manifest_items.append(
            {
                "id": route_id,
                "slug": slug,
                "name": spec["name"],
                "region": spec["region"],
                "description": spec["description"],
                "distance_km": round(total_km, 2),
                "ascent_m": ascent_m,
                "tags": spec["tags"],
                "thumbnail_path": thumbnail_path,
            }
        )
        print(
            f"  OK: {len(coords)} pts, {total_km:.2f} km, ascent={ascent_m} m, "
            f"DEM={cols}x{rows} ({len(buf) / 1024:.1f} KiB), "
            f"water_cells={water_cells}, places={len(places_items)}, "
            f"profile_places={len(profile_places)}"
        )

    return manifest_items


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate static Ridge demo showcase bundles.")
    parser.add_argument("--out-dir", type=Path, default=DEFAULT_OUT_DIR)
    parser.add_argument("--graph", default="data/poland-trails.bin")
    parser.add_argument("--pbf", default="data/poland-border.osm.pbf")
    args = parser.parse_args()

    out_dir: Path = args.out_dir
    out_dir.mkdir(parents=True, exist_ok=True)
    manifest_items = generate_offline(out_dir, args.graph, args.pbf)

    manifest = {
        "version": 1,
        "default_slug": SHOWCASE_ROUTES[0]["slug"],
        "routes": manifest_items,
    }
    (out_dir / "manifest.json").write_text(
        json.dumps(manifest, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )
    print(f"\nWrote {len(manifest_items)} showcase bundles to {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
