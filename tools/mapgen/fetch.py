"""Download and cache the raw open data for one map."""

from __future__ import annotations

import io
import json
import math
import time
import urllib.parse
import urllib.request
from pathlib import Path

import numpy as np
from PIL import Image

CACHE = Path(__file__).resolve().parent.parent / ".cache"
USER_AGENT = "steel-dusk-mapgen/0.1"
OVERPASS = [
    "https://overpass-api.de/api/interpreter",
    "https://overpass.private.coffee/api/interpreter",
    "https://maps.mail.ru/osm/tools/overpass/api/interpreter",
]
TERRAIN_URL = "https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{x}/{y}.png"
TERRAIN_ZOOM = 13

FEATURES = [
    "building", "building:part", "highway", "railway", "landuse", "natural", "leisure",
    "waterway", "water", "amenity", "tourism", "shop", "man_made", "place", "barrier",
    "power", "historic", "office", "public_transport",
]


def _get(url: str, data: bytes | None = None, timeout: int = 240) -> bytes:
    request = urllib.request.Request(url, data=data, headers={"User-Agent": USER_AGENT, "Accept": "*/*"})
    with urllib.request.urlopen(request, timeout=timeout) as response:
        return response.read()


def fetch_osm(map_id: str, bbox: tuple[float, float, float, float]) -> list[dict]:
    """Return OSM elements with inline geometry. bbox is south, west, north, east."""
    path = CACHE / map_id / "osm.json"
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        area = ",".join(f"{v:.6f}" for v in bbox)
        clauses = "".join(f'nwr["{key}"]({area});' for key in FEATURES)
        query = f"[out:json][timeout:200][maxsize:1073741824];({clauses});out geom;"
        body = urllib.parse.urlencode({"data": query}).encode()
        error: Exception | None = None
        for attempt in range(6):
            host = OVERPASS[attempt % len(OVERPASS)]
            try:
                raw = _get(host, body)
                if json.loads(raw).get("elements"):
                    path.write_bytes(raw)
                    break
                error = RuntimeError(f"{host} returned no elements")
            except Exception as exc:  # noqa: BLE001 - try the next mirror
                error = exc
            print(f"  overpass retry after: {error}")
            time.sleep(5 * (attempt + 1))
        else:
            raise RuntimeError(f"Overpass failed for {map_id}: {error}")
    return json.loads(path.read_bytes())["elements"]


def _tile(lat: float, lon: float, zoom: int) -> tuple[float, float]:
    n = 2**zoom
    x = (lon + 180.0) / 360.0 * n
    y = (1.0 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2.0 * n
    return x, y


def fetch_elevation(map_id: str, bbox: tuple[float, float, float, float], zoom: int = TERRAIN_ZOOM):
    """Return a sampler f(lat[], lon[]) -> metres backed by cached Terrarium tiles."""
    south, west, north, east = bbox
    x0, y0 = (int(v) for v in _tile(north, west, zoom))
    x1, y1 = (int(v) for v in _tile(south, east, zoom))
    rows = []
    for y in range(y0, y1 + 1):
        row = []
        for x in range(x0, x1 + 1):
            path = CACHE / "terrain" / f"{zoom}_{x}_{y}.png"
            if not path.exists():
                path.parent.mkdir(parents=True, exist_ok=True)
                path.write_bytes(_get(TERRAIN_URL.format(z=zoom, x=x, y=y)))
            rgb = np.asarray(Image.open(io.BytesIO(path.read_bytes())).convert("RGB"), dtype=np.float64)
            row.append(rgb[..., 0] * 256.0 + rgb[..., 1] + rgb[..., 2] / 256.0 - 32768.0)
        rows.append(np.hstack(row))
    grid = np.vstack(rows)

    def sample(lat: np.ndarray, lon: np.ndarray) -> np.ndarray:
        from scipy.ndimage import map_coordinates

        n = 2**zoom
        px = ((lon + 180.0) / 360.0 * n - x0) * 256.0 - 0.5
        py = ((1.0 - np.arcsinh(np.tan(np.radians(lat))) / np.pi) / 2.0 * n - y0) * 256.0 - 0.5
        return map_coordinates(grid, [py, px], order=1, mode="nearest")

    return sample


def fetch_file(url: str, name: str) -> Path:
    """Download once and return the cached file."""
    path = CACHE / name
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(_get(url))
    return path
