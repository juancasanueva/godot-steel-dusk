"""The campaign map: Germany cut into one territory per battlefield, with its neighbours, relief, rivers and towns.

Territories follow from `maps.json` alone: every German district joins the nearest battlefield. A new place needs no other entry.

    cd tools && uv run python -m mapgen.campaign

One unit is four kilometres, so a vehicle from the battlefield stands on it like a token on a board.
"""

from __future__ import annotations

import io
import json
import math
import urllib.parse
from pathlib import Path

import numpy as np
import pyproj
import shapely
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, gaussian_filter
from shapely.geometry import shape

from . import fetch
from .ground import drape
from .mesh import MeshBuilder
from .osm import polygons
from .pack import Pack
from .terrain import Terrain, cells, quadtree

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "maps" / "campaign" / "germany.map"
MAPS = Path(__file__).with_name("maps.json")

UNIT = 4000.0  # metres
CENTRE = (51.15, 10.4)
HALF = 256.0
SKIN = (200.0, 130.0)  # half extent of the painted area around the centre
PIXELS = 6.4  # per unit
RELIEF = 5.2  # units per kilometre of height, far steeper than life
DEPTH = 5.0  # how far the pieces reach below their surface
GROOVE = 0.30
CONTACT = 5.0  # shorter shared borders do not count as neighbours

NATURAL_EARTH = "https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/{}.geojson"
SIDES = {
    "west": ("nato", {"NLD", "BEL", "LUX", "FRA", "DNK", "GBR", "NOR", "SWE"}),
    "east": ("russia", {"POL", "CZE", "SVK", "HUN", "LTU", "LVA", "EST", "UKR", "BLR", "RUS"}),
}
DISTRICTS = ("https://sgx.geodatenzentrum.de/wfs_vg2500?service=WFS&version=2.0.0&request=GetFeature"
             "&typeNames=vg2500:vg2500_krs&outputFormat=application/json&srsName=EPSG:4326")
FOREIGN = 1.3  # a place in another state counts as this much farther away
LANDS = {"DENMARK": (9.1, 56.0), "NETHERLANDS": (5.6, 52.25), "BELGIUM": (4.7, 50.65), "FRANCE": (5.2, 48.2),
         "SWITZERLAND": (8.1, 46.85), "AUSTRIA": (13.9, 47.45), "CZECHIA": (14.9, 49.75), "POLAND": (17.2, 52.4)}
RIVERS = {"Donau": 1.0, "Elbe": 1.1, "Rhein": 1.3, "Rhine": 1.3, "Rhin": 1.3, "Oder": 1.0, "Weser": 1.0, "Main": 0.8, "Mosel": 0.7,
          "Inn": 0.7, "Ems": 0.7, "Neckar": 0.6, "Isar": 0.6, "Saale": 0.6, "Spree": 0.6, "Maas": 0.8, "Vltava": 0.7, "Warta": 0.7}

_PROJECT = pyproj.Transformer.from_crs(
    "EPSG:4326", f"+proj=laea +lat_0={CENTRE[0]} +lon_0={CENTRE[1]} +datum=WGS84 +units=m", always_xy=True)


def project(lon, lat) -> tuple[np.ndarray, np.ndarray]:
    x, y = _PROJECT.transform(lon, lat)
    return np.asarray(x) / UNIT, np.asarray(y) / UNIT


def _to_map(geom):
    return shapely.transform(geom, lambda c: np.stack(project(c[:, 0], c[:, 1]), -1))


def _features(name: str) -> list[dict]:
    path = fetch.fetch_file(NATURAL_EARTH.format(name), f"campaign/{name}.geojson")
    return [f for f in json.loads(path.read_bytes())["features"] if f["geometry"]]


def _towns() -> list[dict]:
    query = '[out:json][timeout:120];node[place~"^(city|town)$"](45.5,2.5,56.5,19.5);out;'
    url = fetch.OVERPASS[0] + "?" + urllib.parse.urlencode({"data": query})
    return json.loads(fetch.fetch_file(url, "campaign/towns.json").read_bytes())["elements"]


def assign(districts: list[tuple[object, str]], places: list[dict]) -> dict[str, list]:
    """Give every district (area, state) to the nearest place, prefer the same state, and keep each territory in one piece."""
    at = np.array([[p["x"], p["y"]] for p in places], float)
    points = shapely.points(at)
    parts: list[tuple[object, str, int]] = []  # area, state, place that must have it or -1
    for area, state in districts:
        held = [n for n, point in enumerate(points) if area.contains(point)]
        if len(held) > 1:
            cells_ = shapely.voronoi_polygons(shapely.MultiPoint(at[held]), extend_to=area)
            for n in held:
                cell = next(c for c in cells_.geoms if c.contains(points[n]))
                parts.append((area.intersection(cell), state, n))
        else:
            parts.append((area, state, held[0] if held else -1))
    home = {n: state for _, state, n in parts if n >= 0}
    owner = []
    for area, state, forced in parts:
        middle = area.representative_point()
        gap = np.hypot(at[:, 0] - middle.x, at[:, 1] - middle.y) * [1.0 if home.get(n) == state else FOREIGN for n in range(len(places))]
        owner.append(forced if forced >= 0 else int(gap.argmin()))
    geoms = np.array([p[0] for p in parts], object)
    left, right = shapely.STRtree(geoms).query(geoms.tolist(), predicate="dwithin", distance=0.01)
    beside: dict[int, set[int]] = {n: set() for n in range(len(parts))}
    for a, b in zip(left.tolist(), right.tolist()):
        if a != b and geoms[a].boundary.intersection(geoms[b].buffer(0.02)).length > 0.3:
            beside[a].add(b)
    for _ in range(4):
        joined: set[int] = set()
        for n in range(len(places)):
            queue = [k for k, part in enumerate(parts) if part[2] == n]
            while queue:
                k = queue.pop()
                if k not in joined:
                    joined.add(k)
                    queue += [m for m in beside[k] if owner[m] == n and m not in joined]
        lost = [k for k in range(len(parts)) if k not in joined and beside[k] & joined]
        if not lost:
            break
        for k in lost:
            near = [m for m in beside[k] & joined]
            owner[k] = owner[max(near, key=lambda m: geoms[k].boundary.intersection(geoms[m].buffer(0.02)).length)]
    out: dict[str, list] = {p["id"]: [] for p in places}
    for k, n in enumerate(owner):
        out[places[n]["id"]].append(geoms[k])
    return out


def _districts() -> list[tuple[object, str]]:
    features = json.loads(fetch.fetch_file(DISTRICTS, "campaign/districts.geojson").read_bytes())["features"]
    land = [f for f in features if f["properties"]["gf"] == 9]
    areas = shapely.coverage_simplify(np.array([shapely.make_valid(_to_map(shape(f["geometry"]))) for f in land], object), 0.10)
    return [(area, f["properties"]["lkz"]) for area, f in zip(areas, land)]


def _around(germany) -> dict[str, object]:
    """The lands on both sides and the bystanders, fitted to the German border without gaps."""
    window = shapely.box(-3, 44.0, 24, 58.5)
    groups: dict[str, list] = {}
    for feature in _features("ne_10m_admin_1_states_provinces"):
        area = shape(feature["geometry"])
        if not area.intersects(window):
            continue
        country = feature["properties"]["adm0_a3"]
        side = "germany" if country == "DEU" else next((name for name, (_, lands) in SIDES.items() if country in lands), "neutral")
        groups.setdefault(side, []).append(area.intersection(window))
    names = list(groups)
    areas = shapely.coverage_simplify(np.array([_to_map(shapely.make_valid(shapely.union_all(groups[n]))) for n in names], object), 0.32)
    rough = dict(zip(names, areas))
    old = rough.pop("germany")
    taken = germany
    out = {}
    for name, area in rough.items():
        others = shapely.union_all([a for n, a in rough.items() if n != name])
        strip = area.buffer(1.4).intersection(old).difference(others)
        out[name] = shapely.union_all([area, strip]).difference(taken)
        taken = taken.union(out[name])
    return out


def territories(config: list[dict]) -> dict[str, object]:
    places = []
    for entry in config:
        x, y = project(entry["lon"], entry["lat"])
        places.append({"id": entry["id"], "x": float(x), "y": float(y)})
    out = {name: shapely.union_all(parts, grid_size=0.001) for name, parts in assign(_districts(), places).items()}
    return out | _around(shapely.union_all(list(out.values())))


def _is_left(a, b, line) -> bool:
    """Whether `a` lies to the left of the line. Many samples vote, because borders wind."""
    pts = np.asarray(shapely.segmentize(line, 0.5).coords)
    ahead = np.diff(pts, axis=0)
    left = np.stack([-ahead[:, 1], ahead[:, 0]], -1) / np.maximum(np.linalg.norm(ahead, axis=1, keepdims=True), 1e-9)
    middle = (pts[:-1] + pts[1:]) / 2
    votes = 0
    for sign in (1, -1):
        x, y = (middle + left * sign * 0.3).T
        votes += sign * (int(shapely.contains_xy(a, x, y).sum()) - int(shapely.contains_xy(b, x, y).sum()))
    return votes > 0


def borders(areas: dict[str, object]) -> list[dict]:
    """Lines shared by two territories, drawn so that the first one lies on the left."""
    out = []
    names = sorted(areas)
    for i, a in enumerate(names):
        for b in names[i + 1:]:
            if areas[a].distance(areas[b]) > 0.02:
                continue
            shared = areas[a].boundary.intersection(areas[b].buffer(0.03))
            lines = [g for g in getattr(shared, "geoms", [shared]) if g.geom_type == "LineString" and not g.is_empty]
            if not lines:
                continue
            merged = shapely.line_merge(shapely.MultiLineString(lines))
            runs = [g for g in getattr(merged, "geoms", [merged]) if g.length > 1.0]
            for run in runs:
                run = shapely.simplify(run, 0.25)
                if not _is_left(areas[a], areas[b], run):
                    run = run.reverse()
                out.append({"a": a, "b": b, "line": run})
    return out


def neighbours(lines: list[dict]) -> dict[str, list[str]]:
    length: dict[tuple[str, str], float] = {}
    for entry in lines:
        length[entry["a"], entry["b"]] = length.get((entry["a"], entry["b"]), 0.0) + entry["line"].length
    out: dict[str, set[str]] = {}
    for (a, b), total in length.items():
        if total >= CONTACT:
            out.setdefault(a, set()).add(b)
            out.setdefault(b, set()).add(a)
    return {name: sorted(others) for name, others in out.items()}


def relief() -> Terrain:
    n = int(HALF * 2) + 1
    axis = np.linspace(-HALF, HALF, n)
    gx, gy = np.meshgrid(axis, axis)
    lon, lat = _PROJECT.transform(gx * UNIT, gy * UNIT, direction="INVERSE")
    lat, lon = np.clip(lat, 40.5, 61.0), np.clip(lon, -9.0, 30.0)
    raw = fetch.fetch_elevation("campaign", (40.5, -9.0, 61.0, 30.0), 6)(lat, lon)
    metres = np.maximum(gaussian_filter(raw, 0.7), 0.0)
    return Terrain((metres / 1000.0) ** 0.86 * RELIEF, 1.0, HALF)


def _skirt(mesh: MeshBuilder, area, terrain: Terrain) -> None:
    for poly in polygons(area):
        for ring in [poly.exterior, *poly.interiors]:
            pts = np.asarray(shapely.segmentize(ring, 1.5).coords)[:, :2]
            if (ring is poly.exterior) != ring.is_ccw:
                pts = pts[::-1]
            a, b = pts[:-1], pts[1:]
            d = b - a
            length = np.maximum(np.hypot(d[:, 0], d[:, 1]), 1e-9)
            normal = np.stack([d[:, 1] / length, np.zeros(len(d)), d[:, 0] / length], -1)
            ha, hb = terrain.height(a[:, 0], a[:, 1]), terrain.height(b[:, 0], b[:, 1])
            low = np.full(len(a), -DEPTH)
            quad = np.stack([np.stack([a[:, 0], low, -a[:, 1]], -1), np.stack([b[:, 0], low, -b[:, 1]], -1),
                             np.stack([b[:, 0], hb, -b[:, 1]], -1), np.stack([a[:, 0], ha, -a[:, 1]], -1)], 1)
            first = np.arange(len(a))[:, None] * 4
            mesh.add(quad.reshape(-1, 3), np.repeat(normal, 4, 0), (0, 0), (255, 0, 0, 0), (0, 0, 0, 0),
                     (first + np.array([0, 2, 1, 0, 3, 2])).ravel())


def piece(area, terrain: Terrain, leaves, least: float = 0.5) -> dict[str, np.ndarray]:
    """One territory as a solid board piece with rounded corners and a groove around it."""
    shaped = area.buffer(-GROOVE - 0.35).buffer(0.35, quad_segs=3)
    shaped = shapely.simplify(shapely.MultiPolygon([p for p in polygons(shaped) if p.area > least]), 0.04)
    mesh = MeshBuilder()
    drape(mesh, [shaped], leaves, terrain, 0.0, (0, 0, 0, 0))
    _skirt(mesh, shaped, terrain)
    return mesh.arrays()


def _canvas() -> tuple[int, int]:
    return round(SKIN[0] * 2 * PIXELS), round(SKIN[1] * 2 * PIXELS)


def _pixels(coords: np.ndarray, zoom: int = 1) -> list[tuple[float, float]]:
    xy = np.stack([(coords[:, 0] + SKIN[0]) * PIXELS * zoom, (SKIN[1] - coords[:, 1]) * PIXELS * zoom], -1)
    return [tuple(p) for p in xy.tolist()]


def _png(image: Image.Image) -> bytes:
    out = io.BytesIO()
    image.save(out, "PNG")
    return out.getvalue()


def skin(areas: dict[str, object], terrain: Terrain, towns: np.ndarray) -> tuple[bytes, bytes]:
    """The painted layers, and a picture that tells which territory lies where.

    Red: town light. Green: water. Blue: forest. Alpha: closeness to the edge of a territory."""
    w, h = _canvas()
    glow = np.zeros((h, w))
    col = ((towns[:, 0] + SKIN[0]) * PIXELS).astype(int)
    row = ((SKIN[1] - towns[:, 1]) * PIXELS).astype(int)
    seen = (col >= 0) & (col < w) & (row >= 0) & (row < h)
    np.add.at(glow, (row[seen], col[seen]), np.sqrt(towns[seen, 2] / 1000.0))
    light = gaussian_filter(glow, 1.2) * 1.0 + gaussian_filter(glow, 4.0) * 2.6 + gaussian_filter(glow, 13.0) * 5.0
    roads = Image.new("L", (w * 2, h * 2))
    pen = ImageDraw.Draw(roads)
    window = shapely.box(2, 45, 20, 57)
    for feature in _features("ne_10m_roads"):
        line = shape(feature["geometry"])
        if feature["properties"]["type"] in ("Major Highway", "Secondary Highway") and line.intersects(window):
            for part in getattr(_to_map(line), "geoms", [_to_map(line)]):
                pen.line(_pixels(np.asarray(part.coords), 2), fill=255, width=2)
    light = light * 0.34 + gaussian_filter(np.asarray(roads.resize((w, h), Image.Resampling.BOX), float) / 255, 0.6) * 0.30

    wet = Image.new("L", (w * 2, h * 2))
    pen = ImageDraw.Draw(wet)
    for name in ("ne_10m_rivers_lake_centerlines", "ne_10m_rivers_europe"):
        for feature in _features(name):
            line = shape(feature["geometry"])
            if line.intersects(window):
                width = RIVERS.get(feature["properties"].get("name"), 0.42)
                for part in getattr(_to_map(line), "geoms", [_to_map(line)]):
                    pen.line(_pixels(np.asarray(part.coords)[:, :2], 2), fill=255, width=max(2, round(width * 0.62 * PIXELS * 2 * 0.5)), joint="curve")
    for feature in _features("ne_10m_lakes"):
        area = shape(feature["geometry"])
        if area.intersects(window):
            for poly in polygons(_to_map(area)):
                pen.polygon(_pixels(np.asarray(poly.exterior.coords)[:, :2], 2), fill=255)
    water = np.asarray(wet.resize((w, h), Image.Resampling.BOX), float)

    xs, ys = np.meshgrid((np.arange(w) + 0.5) / PIXELS - SKIN[0], SKIN[1] - (np.arange(h) + 0.5) / PIXELS)
    height = terrain.height(xs, ys)
    rough = gaussian_filter(height, 10) - gaussian_filter(height, 60)
    grain = np.random.default_rng(3).normal(size=(h, w))
    patches = sum(gaussian_filter(grain, s) / gaussian_filter(grain, s).std() * k for s, k in ((3, 0.35), (9, 0.5), (24, 0.5)))
    forest = np.clip((rough * 1.5 + patches * 0.55 - 0.15) * 1.6, 0, 1) * np.clip(1.5 - light * 2.0, 0, 1)

    ids = Image.new("L", (w, h))
    pen = ImageDraw.Draw(ids)
    for n, area in enumerate(areas.values(), 1):
        for poly in polygons(area):
            pen.polygon(_pixels(np.asarray(poly.exterior.coords)), fill=n)
    grid = np.asarray(ids)
    edge = np.zeros_like(grid, bool)
    edge[1:] |= grid[1:] != grid[:-1]
    edge[:, 1:] |= grid[:, 1:] != grid[:, :-1]
    near = np.clip(1.0 - distance_transform_edt(~edge) / PIXELS / 5.0, 0, 1)
    layers = np.stack([np.clip(light, 0, 1) * 255, water, forest * 255, np.maximum(near * 255, 1)], -1)
    return _png(Image.fromarray(layers.round().astype(np.uint8), "RGBA")), _png(ids.resize((w // 2, h // 2), Image.Resampling.NEAREST))


def _town_table() -> np.ndarray:
    """x, y, inhabitants of every town, largest first."""
    rows = []
    for node in _towns():
        digits = "".join(c for c in node["tags"].get("population", "") if c.isdigit())
        people = min(int(digits), 4_000_000) if digits else 6000
        x, y = project(node["lon"], node["lat"])
        rows.append((float(x), float(y), people))
    return np.array(sorted(rows, key=lambda r: -r[2]))


def build() -> Pack:
    config = json.loads(MAPS.read_text())
    areas = territories(config)
    terrain = relief()
    fine, coarse = ([leaf for cell in cells(HALF, 16.0) for leaf in quadtree(terrain, cell, flat)] for flat in (0.06, 0.3))
    pack = Pack()
    for name, area in areas.items():
        battlefield = any(name == entry["id"] for entry in config)
        for key, value in piece(area, terrain, fine if battlefield else coarse, 0.5 if battlefield else 6.0).items():
            pack.put(f"{name}/{key}", value)
    lines = borders(areas)
    listed = []
    for n, entry in enumerate(lines):
        pts = np.asarray(shapely.segmentize(entry["line"], 0.9).coords)[:, :2]
        ground = terrain.height(pts[:, 0], pts[:, 1])
        pack.put(f"border{n}", np.stack([pts[:, 0], ground, -pts[:, 1]], -1).astype(np.float32))
        listed.append({"a": entry["a"], "b": entry["b"], "blob": f"border{n}"})
    towns = _town_table()
    painted, ids = skin(areas, terrain, towns)
    pack.put("skin", painted, False)
    pack.put("ids", ids, False)
    top = float(terrain.grid.max())
    pack.put("height", np.round(terrain.grid[::-1] / top * 65535).astype("<u2"))
    big = towns[(towns[:, 2] >= 25_000) & (np.abs(towns[:, 0]) < SKIN[0]) & (np.abs(towns[:, 1]) < SKIN[1])]
    pack.put("towns", np.stack([big[:, 0], terrain.height(big[:, 0], big[:, 1]), -big[:, 1], big[:, 2]], -1).astype(np.float32))
    beside = neighbours(lines)
    west, south, east, north = shapely.union_all([areas[entry["id"]] for entry in config]).bounds
    places = []
    for entry in config:
        x, y = (float(v) for v in project(entry["lon"], entry["lat"]))
        places.append({"id": entry["id"], "name": entry["name"], "subtitle": entry["subtitle"], "kind": entry["kind"],
                       "x": round(x, 2), "y": round(float(terrain.height(x, y)), 2), "z": round(-y, 2)})
    pack.meta = {
        "places": places,
        "sides": {name: side for name, (side, _) in SIDES.items()} | {"neutral": ""},
        "neighbours": beside,
        "borders": listed,
        "pieces": list(areas),
        "lands": [{"name": name, "x": round(float(x), 1), "z": round(-float(y), 1)}
                  for name, (x, y) in ((name, project(*at)) for name, at in LANDS.items())],
        "skin": list(SKIN),
        "bounds": [round(v, 1) for v in (west, -north, east, -south)],
        "half": HALF,
        "top": round(top, 3),
        "attribution": "Map data © OpenStreetMap contributors (ODbL). Districts: © BKG (2026) dl-de/by-2-0. Borders and rivers: Natural Earth. Elevation: Terrain Tiles, Mapzen/AWS open data.",
    }
    return pack


def main() -> None:
    pack = build()
    size = pack.write(OUT)
    print(f"{OUT.relative_to(ROOT)}: {size / 1e6:.1f} MB")
    for name, others in pack.meta["neighbours"].items():
        print(f"  {name}: {', '.join(others)}")


if __name__ == "__main__":
    main()
