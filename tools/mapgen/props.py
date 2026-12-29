"""Scatter trees, lamps, cars and field props. Every prop kind becomes instanced transforms."""

from __future__ import annotations

import math
import random

import numpy as np
import shapely
from shapely.geometry import box

from .landcover import MAJOR, _heading
from .osm import OsmData, parse_metres, polygons
from .raster import Raster
from .terrain import Terrain

TREE_KINDS = ("tree_round", "tree_oval", "tree_cone", "bush")
CAR_KINDS = ("car_hatch", "car_sedan", "car_van")
TINTS = {
    "tree_round": [(0.92, 1.0, 0.9), (1.0, 1.0, 1.0), (1.08, 1.04, 0.86), (0.86, 0.96, 0.96)],
    "tree_oval": [(1.0, 1.0, 1.0), (0.9, 1.02, 0.94), (1.1, 1.02, 0.8)],
    "tree_cone": [(0.8, 0.92, 0.94), (0.88, 0.98, 0.98)],
    "bush": [(1.0, 1.0, 1.0), (1.1, 1.06, 0.86), (0.9, 0.98, 0.92)],
    "car": [(0.95, 0.95, 0.97), (0.95, 0.95, 0.97), (0.32, 0.33, 0.38), (0.55, 0.57, 0.62), (0.78, 0.2, 0.17),
            (0.2, 0.36, 0.72), (0.16, 0.16, 0.2), (0.7, 0.68, 0.64)],
}


class Scatter:
    """Collects instances as rows of x, y, scale, yaw, r, g, b per kind."""

    def __init__(self) -> None:
        self.rows: dict[str, list[tuple]] = {}

    def add(self, kind: str, x: float, y: float, scale: float, yaw: float, tint=(1.0, 1.0, 1.0)) -> None:
        self.rows.setdefault(kind, []).append((x, y, scale, yaw, *tint))

    def transforms(self, kind: str, terrain: Terrain, ground: float = 1.0, height: float = 1.0) -> np.ndarray:
        """Godot MultiMesh rows: 3x4 row-major transform followed by RGBA colour.

        Places spread by the ground factor. The props themselves grow evenly, by the height factor.
        """
        r = np.asarray(self.rows.get(kind, []), np.float64).reshape(-1, 7)
        out = np.zeros((len(r), 16), np.float32)
        c, s = np.cos(r[:, 3]) * r[:, 2], np.sin(r[:, 3]) * r[:, 2]
        out[:, 0], out[:, 2], out[:, 3] = c, s, r[:, 0]
        out[:, 5], out[:, 7] = r[:, 2], terrain.height(r[:, 0], r[:, 1])
        out[:, 8], out[:, 10], out[:, 11] = -s, c, -r[:, 1]
        out[:, :12] *= height
        out[:, [3, 11]] *= ground / height
        out[:, 12:15], out[:, 15] = r[:, 4:7], 1.0
        return out


def scatter(osm: OsmData, lc, terrain: Terrain, solids, half: float, play: float, kind: str, seed: int):
    """Return (Scatter, lamps[n, 2])."""
    rng = random.Random(seed + 17)
    out = Scatter()
    mask = Raster(half, int(half * 2))
    busy = mask.fill([lc.road.buffer(0.8), lc.water.buffer(1.5)] + [s.poly.buffer(1.6) for s in solids])
    hard = mask.fill([layer_shape for layer in lc.layers if layer.name in {"pitch", "tartan", "parking", "ballast", "pool"}
                      for layer_shape in layer.shapes], image=None)
    busy = (busy | hard).astype(bool)
    taken = np.zeros((int(half * 2 / 3), int(half * 2 / 3)), bool)

    def free(x, y) -> bool:
        if abs(x) >= half - 3 or abs(y) >= half - 3:
            return False
        px, py = mask.pixel(x, y)
        return not busy[int(py), int(px)]

    def claim(x, y) -> bool:
        i, j = int((x + half) / 3), int((y + half) / 3)
        if not (0 <= i < taken.shape[1] and 0 <= j < taken.shape[0]) or taken[j, i]:
            return False
        taken[j, i] = True
        return True

    def tree(x, y, conifer=0.06, size=1.0) -> None:
        if not free(x, y) or not claim(x, y):
            return
        roll = rng.random()
        name = "tree_cone" if roll < conifer else ("tree_oval" if roll < conifer + 0.3 else "tree_round")
        out.add(name, x, y, size * rng.uniform(0.8, 1.25), rng.uniform(0, math.tau), rng.choice(TINTS[name]))

    for p in osm.points:
        if p.tags.get("natural") == "tree":
            height = parse_metres(p.tags.get("height"))
            size = min(max(height / 11, 0.6), 1.7) if height else 1.0
            tree(p.geom.x, p.geom.y, 0.7 if p.tags.get("leaf_type") == "needleleaved" else 0.02, size)
    for line in osm.lines:
        if line.tags.get("natural") == "tree_row":
            for d in np.arange(0, line.geom.length, 9.0):
                q = line.geom.interpolate(d)
                tree(q.x, q.y, 0.0)
        elif line.tags.get("barrier") == "hedge" or line.tags.get("natural") == "hedge":
            for d in np.arange(0, line.geom.length, 2.4):
                q = line.geom.interpolate(d)
                if free(q.x, q.y):
                    out.add("bush", q.x, q.y, rng.uniform(0.7, 1.0), rng.uniform(0, math.tau), rng.choice(TINTS["bush"]))

    def fill(geom, per_hectare, conifer=0.06, bushes=0.12, size=1.0) -> None:
        for poly in polygons(geom):
            if poly.area < 60:
                continue
            shapely.prepare(poly)
            x0, y0, x1, y1 = poly.bounds
            n = int(poly.area / 10000 * per_hectare)
            tries = int(n * min((x1 - x0) * (y1 - y0) / poly.area, 6)) + 1
            xs = np.array([rng.uniform(x0, x1) for _ in range(tries)])
            ys = np.array([rng.uniform(y0, y1) for _ in range(tries)])
            for x, y in zip(xs[ok := shapely.contains_xy(poly, xs, ys)], ys[ok]):
                if rng.random() < bushes:
                    if free(x, y):
                        out.add("bush", x, y, rng.uniform(0.8, 1.5), rng.uniform(0, math.tau), rng.choice(TINTS["bush"]))
                else:
                    tree(x, y, conifer, size)

    for layer in lc.layers:
        rate = {"forest": (150 if kind == "city" else 170, 0.28), "park": (22, 0.05), "scrub": (70, 0.05), "garden": (20, 0.12),
                "grass": (9, 0.05), "meadow": (2.0, 0.02)}.get(layer.name)
        if rate:
            for shape in layer.shapes:
                fill(shape, rate[0], rate[1], 0.75 if layer.name == "scrub" else 0.12)
    if kind != "fields":
        courtyards = box(-half, -half, half, half).difference(shapely.union_all([lc.road.buffer(3), lc.walk, lc.water, lc.green]))
        fill(courtyards, 9, 0.05, 0.3, 0.85)

    detail = box(-play, -play, play, play)
    for x, y, a in lc.cars:
        if abs(x) < play and abs(y) < play:
            name = rng.choices(CAR_KINDS, (5, 4, 1.3))[0]
            out.add(name, x, y, 1.0, a - math.pi / 2, rng.choice(TINTS["car"]))
    lamps = _lamps(osm, lc, half, kind, rng)
    for x, y in lamps:
        if abs(x) < play + 60 and abs(y) < play + 60:
            out.add("lamp", x, y, 1.0, rng.uniform(0, math.tau))
    for crop, code, heading in lc.crops:
        if code == 4 and crop.intersects(detail):
            for poly in polygons(crop.intersection(detail).buffer(-8)):
                shapely.prepare(poly)
                x0, y0, x1, y1 = poly.bounds
                for _ in range(int(poly.area / 1400)):
                    x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
                    if shapely.contains_xy(poly, x, y) and free(x, y):
                        out.add("bale", x, y, 1.0, heading + rng.uniform(-0.3, 0.3))
    return out, lamps


def _lamps(osm: OsmData, lc, half: float, kind: str, rng: random.Random) -> np.ndarray:
    """Mapped street lamps first, then evenly spaced ones along streets the mappers have not covered."""
    known = [(p.geom.x, p.geom.y) for p in osm.points if p.tags.get("highway") == "street_lamp"
             and abs(p.geom.x) < half and abs(p.geom.y) < half]
    lamps = list(known)
    grid = {(int(x // 45), int(y // 45)) for x, y in lamps}
    for line, width, cls in lc.lines:
        if cls in {"track", "service", "motorway"} or (kind == "fields" and line.distance(lc.walk) > 1 if not lc.walk.is_empty else kind == "fields"):
            continue
        side, d = 1, rng.uniform(4, 14)
        spacing = 24 if cls in MAJOR else 27
        while d < line.length:
            p = line.interpolate(d)
            a = _heading(line, d)
            off = side * (width / 2 + 1.1)
            x, y = p.x - math.sin(a) * off, p.y + math.cos(a) * off
            cell = (int(x // 45), int(y // 45))
            mapped = any((cell[0] + i, cell[1] + j) in grid for i in (-1, 0, 1) for j in (-1, 0, 1))
            if not mapped and abs(x) < half and abs(y) < half:
                lamps.append((x, y))
            side, d = -side, d + spacing
    pts = np.asarray(lamps, np.float64).reshape(-1, 2)
    if len(pts):
        shapely.prepare(lc.road)
        pts = pts[~shapely.contains_xy(lc.road, pts[:, 0], pts[:, 1])]
        keep, seen = [], set()
        for i, (x, y) in enumerate(pts):
            cell = (round(x / 9), round(y / 9))
            if cell not in seen:
                seen.add(cell)
                keep.append(i)
        pts = pts[keep]
    return pts
