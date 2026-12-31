"""Build one or more maps: uv run python -m mapgen.build [ids...]"""

from __future__ import annotations

import io
import json
import math
import multiprocessing
import random
import sys
import time
import zlib
from concurrent.futures import ProcessPoolExecutor
from dataclasses import dataclass
from pathlib import Path

import numpy as np
import shapely
from PIL import Image
from pyproj import Transformer
from shapely.geometry import Polygon, box

from . import buildings, fetch, landcover, osm, places, props, raster
from .ground import drape, quay_walls
from .landcover import GRASS, PLAIN, WALL
from .mesh import MeshBuilder
from .pack import Pack
from .terrain import build_terrain, cells, quadtree

HALF, PLAY = 1792.0, 768.0  # metres in the game
# Vehicles are drawn larger than life, so cities grow with them and small streets stay passable. Heights grow less, which
# keeps those streets in view from above.
CITY_SCALE = 1.4, 1.2  # on the ground, in height
TOWN_SCALE = 1.6, 1.3  # old towns have the narrowest streets
OUT = Path(__file__).resolve().parents[2] / "maps"
CONFIG = Path(__file__).with_name("maps.json")
OVER_WATER = {"road", "sidewalk", "kerb", "ballast", "ties", "rails", "paint", "path", "track"}


def png(array: np.ndarray) -> bytes:
    buffer = io.BytesIO()
    Image.fromarray(array).save(buffer, "PNG", optimize=True)
    return buffer.getvalue()


@dataclass(slots=True)
class _Context:
    terrain: object
    level: float | None
    lc: object
    decks: object
    near: list
    far: list
    base: tuple
    extruder: object
    centres: np.ndarray
    landmarks: list
    seed: int
    scale: float
    tall: float


_CONTEXT: _Context | None = None  # inherited by the forked chunk workers
WORKERS = 8
FAR_LIFT = 4.0  # distant ground uses coarser terrain cells, so its layers need more separation


def _index(layers, near: bool) -> list:
    out = []
    for layer in layers:
        if not near and (layer.detail or layer.name in {"kerb", "path", "sand", "pool_rim"}):
            continue
        shapes = [p for s in layer.shapes for p in osm.polygons(s if near else s.simplify(0.7))]
        shapes = np.array([p for p in shapes if near or p.area > 30], object)
        if len(shapes):
            out.append((layer, shapes, shapely.STRtree(shapes)))
    return out


def _is_near(cell, scale: float) -> bool:
    """The battlefield is cut into 128 m chunks, the scenery around it into 256 m ones."""
    return (cell[2] - cell[0]) * scale < 200


def scale_of(kind: str) -> tuple[float, float]:
    """How much a map is enlarged on the ground and in height."""
    return {"city": CITY_SCALE, "town": TOWN_SCALE, "fields": (1.0, 1.0)}[kind]


def _chunk(cell) -> dict:
    c = _CONTEXT
    near = _is_near(cell, c.scale)
    area = box(*cell)
    leaves = quadtree(c.terrain, cell) if near else quadtree(c.terrain, cell, 0.14)
    lift = 1.0 if near else FAR_LIFT
    ground, built, water = MeshBuilder(), MeshBuilder(), MeshBuilder()
    for layer, shapes, tree in c.near if near else c.far:
        hits = shapes[tree.query(area, predicate="intersects")]
        if len(hits):
            drape(ground, hits, leaves, c.terrain, layer.offset * lift, (*layer.colour, layer.code), layer.param)
    wet = c.lc.water.intersection(area)
    drape(ground, [area.difference(wet)], leaves, c.terrain, 0.0, c.base)
    if not wet.is_empty:
        drape(water, [wet], [cell], c.terrain, 0.0, (0, 0, 0, 0), height=c.level)
        quay_walls(ground, c.lc.water, cell, c.terrain, c.level, (168, 152, 152, WALL))
        bridge_sides(ground, c.lc, c.decks, cell, c.terrain, c.level)
    inside = (c.centres[:, 0] >= cell[0]) & (c.centres[:, 0] < cell[2]) & (c.centres[:, 1] >= cell[1]) & (c.centres[:, 1] < cell[3])
    rng = random.Random(c.seed + int(cell[0]) * 31 + int(cell[1]))
    for i in np.flatnonzero(inside):
        c.extruder.build(int(i), built, rng)
    for mark in c.landmarks:
        if cell[0] <= mark["x"] < cell[2] and cell[1] <= mark["y"] < cell[3] and mark["type"] == "tv_tower":
            buildings.tv_tower(built, mark["x"], mark["y"], float(c.terrain.height([mark["x"]], [mark["y"]])[0]), c.tall / c.scale)
    return {part: mesh.arrays(c.scale, c.tall) for part, mesh in (("g", ground), ("b", built), ("w", water))}


def bridge_decks(lc):
    if lc.water.is_empty:
        return Polygon()
    return shapely.union_all([part.intersection(lc.water.buffer(1.0)) for part in (lc.road, lc.walk, lc.rails) if part is not None])


def bridge_sides(mesh, lc, decks, cell, terrain, level) -> None:
    """Deck edges, parapets and piers where streets cross water."""
    area = box(*cell)
    deck = decks.intersection(area)
    if deck.is_empty:
        return
    colour, c1 = (188, 172, 172, WALL), (0, 0, 0, 0)
    inner = lc.water.intersection(area)
    shapely.prepare(inner)
    for line in landcover._lines(deck.boundary):
        pts = np.asarray(shapely.segmentize(line, 8.0).coords)[:, :2]
        h = terrain.height(pts[:, 0], pts[:, 1])
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            d = b - a
            n = float(np.hypot(*d))
            mid = (a + b) / 2
            if n < 0.05 or not inner.contains(shapely.Point(mid)):
                continue
            out = np.array([d[1], -d[0]]) / n
            if deck.contains(shapely.Point(mid + out * 0.1)):
                a, b, out = b, a, -out
                ha, hb = h[i + 1], h[i]
            else:
                ha, hb = h[i], h[i + 1]
            for side, x0, x1 in ((1, a, b), (-1, b, a)):
                y0, y1 = (ha, hb) if side == 1 else (hb, ha)
                mesh.quad((x0[0], y0 - 1.5, -x0[1]), (x1[0], y1 - 1.5, -x1[1]), (x1[0], y1 + 1.0, -x1[1]),
                          (x0[0], y0 + 1.0, -x0[1]), (side * out[0], 0, -side * out[1]), (0, 0), colour, c1)
    for road, width, cls in lc.lines:
        if cls == "service" or not road.intersects(inner):
            continue
        for d in np.arange(11, road.length, 24):
            p = road.interpolate(d)
            if inner.contains(p.buffer(3)):
                a = landcover._heading(road, d)
                top = float(terrain.height([p.x], [p.y])[0]) - 0.6
                buildings.Extruder._box(mesh, p.x, p.y, level - 1.5, top - level + 1.5, 2.2, width * 0.9, a, (150, 138, 146, WALL), c1)


def build(config: dict) -> str:
    """Everything is laid out in real metres and enlarged on the way out."""
    started = time.time()
    map_id, kind = config["id"], config["kind"]
    scale, tall = scale_of(kind)
    half, play = HALF / scale, PLAY / scale
    seed = zlib.crc32(map_id.encode())
    crs = f"+proj=tmerc +lat_0={config['lat']} +lon_0={config['lon']} +k=1 +x_0=0 +y_0=0 +ellps=WGS84"
    forward = Transformer.from_crs(4326, crs, always_xy=True)
    back = Transformer.from_crs(crs, 4326, always_xy=True)
    corners = [back.transform(x, y) for x in (-half - 58, half + 58) for y in (-half - 58, half + 58)]
    bbox = (min(c[1] for c in corners), min(c[0] for c in corners), max(c[1] for c in corners), max(c[0] for c in corners))

    data = osm.parse(fetch.fetch_osm(map_id, bbox), forward.transform)
    wanted, central = config.get("objectives", []), places.places(data, 640 / scale)
    if missing := places.unknown(central, wanted):
        sys.exit(f"{map_id}: no place in reach is called {', '.join(missing)}. Check the names under objectives in {CONFIG.name}")
    lc = landcover.build_landcover(data, half, play, kind, seed, config.get("brooks", 0.0))
    terrain, level = build_terrain(fetch.fetch_elevation(map_id, bbox), back.transform, half, lc.water,
                                   step=8.0 / scale, smooth={"city": 11.0, "town": 8.0, "fields": 5.0}[kind])
    landmarks = [{**m, **dict(zip("xy", forward.transform(m["lon"], m["lat"])))} for m in config.get("landmarks", [])]
    solids, footprints = buildings.collect(data, terrain, map_id, half, play, landmarks, seed)
    scatter, lamps = props.scatter(data, lc, terrain, solids, half, play, kind, seed)
    masts = places.pitch_masts(lc, play)
    for x, y in masts:
        scatter.add("mast", x, y, 1.0, math.atan2(y, x))

    pack = Pack()
    base = ((152, 134, 130, PLAIN) if kind == "city" else (116, 130, 72, GRASS))
    layers = sorted(lc.layers, key=lambda l: -l.offset)
    for layer in layers:
        if layer.name not in OVER_WATER and not lc.water.is_empty:
            layer.shapes = [s.difference(lc.water) for s in layer.shapes if s is not None and not s.is_empty]
    for mark in landmarks:
        if mark["type"] == "tv_tower":
            footprints[max(footprints, default=0) + 1] = shapely.Point(mark["x"], mark["y"]).buffer(16 * tall / scale)
    context = _Context(terrain, level, lc, bridge_decks(lc), _index(layers, True), _index(layers, False), base,
                       buildings.Extruder(solids, terrain, tall / scale),
                       np.array([[s.poly.centroid.x, s.poly.centroid.y] for s in solids]).reshape(-1, 2), landmarks, seed, scale, tall)
    targets, side = [], 128 / scale
    for cell in cells(half, 2 * side):
        if max(abs(cell[0] + side), abs(cell[1] + side)) < play:
            targets += [(cell[0] + i * side, cell[1] + j * side, cell[0] + (i + 1) * side, cell[1] + (j + 1) * side) for i in (0, 1) for j in (0, 1)]
        else:
            targets.append(cell)
    chunks, stats = [], [0, 0]
    global _CONTEXT
    _CONTEXT = context
    with ProcessPoolExecutor(WORKERS, mp_context=multiprocessing.get_context("fork")) as pool:
        for n, (cell, meshes) in enumerate(zip(targets, pool.map(_chunk, targets, chunksize=4))):
            for part, arrays in meshes.items():
                for key, value in arrays.items():
                    pack.put(f"{n}{part}/{key}", value)
            stats[0] += len(meshes["g"]["pos"])
            stats[1] += len(meshes["b"]["pos"])
            chunks.append([round(cell[0] * scale), round(-cell[3] * scale), round((cell[2] - cell[0]) * scale), int(_is_near(cell, scale))])

    nav = raster.Raster(play, 512)
    cost, ids = raster.nav_costs(nav, lc, footprints, clearance=1.7 / scale, roomy=4 / scale)
    room = places.Room(nav, cost)
    named = places.places(data, play - 20)
    goals = places.objectives(central, room, wanted,
                              lambda x, y: float(terrain.height([x], [y])[0]) + terrain.base, scale)
    taken = {g["name"] for g in goals}
    labels = places.spread([p for p in named if p["name"] not in taken], 62 / scale, 80)
    all_lights = np.vstack([lamps, masts]) if len(masts) else lamps
    light_in = raster.light_map(raster.Raster(play, 2048), all_lights, [s.poly for s in solids if s.low < 2])
    light_out = raster.light_map(raster.Raster(half, 1024), all_lights, [s.poly for s in solids if s.low < 2])
    mini_light = raster.light_map(raster.Raster(play, 512), lamps, [])
    pack.put("light_in", png(light_in), False)
    pack.put("light_out", png(light_out), False)
    pack.put("minimap", png(raster.minimap(raster.Raster(play, 512), lc, solids, mini_light)), False)
    pack.put("nav", cost)
    pack.put("ids", ids)
    pack.put("height", (terrain.grid[::-1] * tall).astype(np.float32))

    tops: dict[int, list[float]] = {}
    for s in solids:
        if s.ident:
            t = tops.setdefault(s.ident, [s.ground, 0.0])
            t[0] = min(t[0], s.ground)
            t[1] = max(t[1], s.eave + s.roof_h)
    table = np.zeros((max(footprints, default=0) + 1, 6), np.float32)
    for ident, poly in footprints.items():
        c = poly.representative_point()
        ground, top = tops.get(ident, [float(terrain.height([c.x], [c.y])[0]), 0.0])
        table[ident] = (c.x * scale, -c.y * scale, ground * tall, top * tall, math.sqrt(poly.area / math.pi) * scale, poly.area * scale**2)
    pack.put("buildings", table)

    counts = {}
    for name in sorted(scatter.rows):
        rows = scatter.transforms(name, terrain, scale, tall)
        inner = (np.abs(rows[:, 3]) < PLAY) & (np.abs(rows[:, 11]) < PLAY)
        size = np.where(inner, 256, 512)
        tile_x, tile_z = np.floor((rows[:, 3] + HALF) / size).astype(int), np.floor((rows[:, 11] + HALF) / size).astype(int)
        key = inner * 10000 + tile_z * 100 + tile_x
        for k in np.unique(key):
            part = rows[key == k]
            pack.put(f"p/{name}/{int(k >= 10000)}/{k % 10000}", part)
        counts[name] = len(rows)

    turbines = [[round(p.geom.x * scale, 1), round(-p.geom.y * scale, 1)] for p in data.points if p.tags.get("generator:source") == "wind"
                or p.tags.get("man_made") == "windmill"]
    if kind == "town":
        west, east = places.bases(room, goals, scale)
    else:  # Balanced by hand: the capture points were chosen for bases in the middle of the edge.
        west, east = (room.near(side * (PLAY - 95) / scale, 0, 220 / scale, 30 / scale) for side in (-1, 1))
    xz = lambda p: {**{k: v for k, v in p.items() if k not in "xy" and k != "score"}, "x": round(p["x"] * scale, 1), "z": round(-p["y"] * scale, 1)}  # noqa: E731
    pack.meta = {
        "id": map_id, "name": config["name"], "subtitle": config["subtitle"], "kind": kind, "lat": config["lat"], "lon": config["lon"],
        "scale": [scale, tall], "half": HALF, "play": PLAY, "height_step": terrain.step * scale, "nav_size": nav.size, "nav_cell": nav.cell * scale,
        "water": None if level is None else level * tall, "chunks": chunks, "objectives": [xz(g) for g in goals], "labels": [xz(p) for p in labels],
        "streets": [{**xz(s), "heading": round(s["heading"], 3), "size": round(s["size"] * scale, 2)} for s in places.street_names(lc.lines, data, play)],
        "spawns": {side: [round(at[0] * scale, 1), round(-at[1] * scale, 1)] for side, at in (("nato", west), ("russia", east))},
        "turbines": turbines, "props": counts,
        "attribution": "Map data © OpenStreetMap contributors (ODbL). Elevation: Terrain Tiles, Mapzen/AWS open data.",
    }
    size = pack.write(OUT / f"{map_id}.map")
    return (f"{map_id}: {size / 1e6:.1f} MB, ground {stats[0] / 1e3:.0f}k verts, buildings {stats[1] / 1e3:.0f}k verts, "
            f"{len(footprints)} destructible, props {counts}, open nav {np.mean(cost > 0):.0%}, "
            f"objectives {[g['name'] for g in goals]}, {time.time() - started:.0f}s")


def main() -> None:
    configs = json.loads(CONFIG.read_text())
    known = [c["id"] for c in configs]
    wanted = sys.argv[1:] or known
    unknown = [name for name in wanted if name not in known]
    if unknown:
        sys.exit(f"Unknown map: {', '.join(unknown)}. Known maps: {', '.join(known)}")
    for config in configs:
        if config["id"] in wanted:
            print(build(config), flush=True)


if __name__ == "__main__":
    main()
