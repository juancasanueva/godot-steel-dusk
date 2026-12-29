"""Extrude OSM buildings into toy-like houses, blocks, towers and landmarks."""

from __future__ import annotations

import math
import random
from dataclasses import dataclass

import numpy as np
import shapely
from shapely.geometry import Point, Polygon, box

from .ground import triangulate
from .mesh import MeshBuilder
from .osm import Feature, OsmData, parse_colour, parse_metres, polygons
from .terrain import Terrain

# Material codes (c0.a) and window styles (c1.b), shared with assets/shaders/building.gdshader.
M_WALL, M_FLAT, M_TILE, M_TRIM, M_SOLAR, M_METAL, M_GLASS = range(7)
W_NONE, W_HOME, W_OFFICE, W_GLASS, W_INDUSTRIAL, W_CHURCH = range(6)
SHOP_FLAG = 8
FLOOR = 3.2
SAME_PLANE = 0.08  # Surfaces closer than this are one surface; drawing both would flicker.

HOUSES = {"house", "detached", "semidetached_house", "terrace", "bungalow", "farm", "villa", "cabin", "residential"}
OFFICES = {"office", "commercial", "retail", "hotel", "government", "public", "bank", "supermarket", "university",
           "hospital", "school", "train_station", "transportation", "civic", "museum"}
SHEDS = {"garage", "garages", "shed", "carport", "roof", "service", "hut", "kiosk", "container", "greenhouse"}
BARNS = {"industrial", "warehouse", "barn", "farm_auxiliary", "hangar", "stable", "cowshed", "sty", "silo"}
CHURCHES = {"church", "cathedral", "chapel", "synagogue", "mosque", "monastery"}

# Maps without an entry of their own use the village colours of "fulda".
PALETTES = {
    "berlin": [(226, 206, 176), (214, 184, 140), (206, 198, 196), (232, 224, 212), (196, 148, 118), (180, 186, 198), (222, 190, 164)],
    "dresden": [(228, 204, 160), (216, 186, 140), (232, 220, 196), (204, 178, 146), (238, 226, 200), (210, 160, 126)],
    "cologne": [(232, 222, 210), (222, 196, 160), (200, 158, 130), (214, 208, 206), (236, 214, 176), (190, 128, 104)],
    "frankfurt": [(224, 214, 202), (206, 206, 214), (232, 206, 172), (190, 192, 204), (212, 176, 146), (236, 230, 222)],
    "hamburg": [(166, 82, 64), (182, 98, 74), (148, 74, 62), (174, 88, 68), (190, 112, 84), (228, 216, 200)],
    "fulda": [(238, 230, 214), (232, 212, 172), (226, 196, 160), (220, 220, 214), (244, 236, 220)],
}
TILES = {
    "berlin": [(168, 82, 62), (150, 76, 62), (120, 100, 104), (176, 92, 68)],
    "dresden": [(178, 86, 62), (164, 78, 58), (186, 98, 70), (112, 98, 104)],
    "cologne": [(112, 100, 110), (128, 96, 92), (150, 78, 62), (98, 92, 104)],
    "frankfurt": [(108, 98, 108), (132, 92, 84), (152, 82, 64), (96, 90, 102)],
    "hamburg": [(92, 118, 108), (110, 90, 92), (132, 74, 62), (86, 96, 104)],
    "fulda": [(180, 84, 60), (190, 98, 70), (166, 76, 58), (120, 96, 96)],
}
PITCHED_SHARE = {"berlin": 0.45, "dresden": 0.8, "cologne": 0.6, "frankfurt": 0.55, "hamburg": 0.5, "fulda": 0.95}
FLAT_TONES = [(168, 160, 168), (150, 146, 158), (184, 172, 170), (136, 132, 146), (176, 164, 156)]


@dataclass(slots=True)
class Solid:
    poly: Polygon
    ident: int
    low: float        # above ground
    eave: float
    roof: str
    roof_h: float
    use: str
    wall: tuple[int, int, int]
    top: tuple[int, int, int]
    style: int
    seed: int
    ground: float
    play: bool


def _ground_under(terrain: Terrain, poly: Polygon) -> tuple[float, float]:
    pts = np.asarray(poly.exterior.coords)[:, :2]
    h = terrain.height(pts[:, 0], pts[:, 1])
    return float(h.min()), float(h.mean())


def _soften(colour):
    """Pull tagged colours towards the palette's gentle range."""
    grey = sum(colour) / 3
    return tuple(int(min(240, max(48, (c * 0.72 + grey * 0.28) * 0.92 + 14))) for c in colour)


def _use(tags: dict[str, str]) -> str:
    kind = tags.get("building") or tags.get("building:part") or "yes"
    if kind in CHURCHES or tags.get("amenity") == "place_of_worship":
        return "church"
    if kind in SHEDS:
        return "shed"
    if kind in BARNS:
        return "barn"
    if kind in HOUSES:
        return "house"
    if kind in OFFICES or "office" in tags or tags.get("shop") in {"mall", "supermarket", "department_store"} \
            or tags.get("tourism") in {"hotel", "museum"} or tags.get("amenity") in {"theatre", "townhall", "school"}:
        return "office"
    return "home" if kind == "apartments" else "any"


def _levels(tags, use, area, near) -> float:
    levels = parse_metres(tags.get("building:levels"))
    if levels and levels > 0:
        return levels
    if use == "shed" or area < 45:
        return 1
    if use == "barn":
        return 2
    if use == "church":
        return 5
    if near:
        return max(1, round(near))
    return {"house": 2, "home": 4, "office": 3}.get(use, 3 if area > 150 else 2)


def _hosts(outlines: list[Feature], owned: dict[int, list[Feature]]) -> dict[int, int]:
    """Buildings that stand mostly inside a larger one, share a part with it, or are mapped twice: they belong to it."""
    shapes = np.array([o.geom for o in outlines], object)
    if not len(shapes):
        return {}
    a, b = shapely.STRtree(shapes).query(shapes, predicate="intersects")
    a, b = a[a != b], b[a != b]
    size = shapely.area(shapes)
    larger = (size[b] > size[a]) | ((size[b] == size[a]) & (b < a))
    a, b = a[larger], b[larger]
    inside = shapely.area(shapely.intersection(shapes[a], shapes[b])) > 0.5 * size[a]
    parts = {i: {id(p) for p in hits} for i, hits in owned.items()}
    inside |= np.array([not parts.get(i, set()).isdisjoint(parts.get(j, ())) for i, j in zip(a.tolist(), b.tolist())], bool)
    hosts: dict[int, int] = {}
    for i, j in zip(a[inside].tolist(), b[inside].tolist()):
        if i not in hosts or size[j] > size[hosts[i]]:
            hosts[i] = j
    for i in hosts:
        while hosts[i] in hosts:
            hosts[i] = hosts[hosts[i]]
    return hosts


def _tidy(solids: list[Solid]) -> list[Solid]:
    """Drop solids that another one of the same building hides, and part roofs that would lie in one plane."""
    shapes = np.array([s.poly for s in solids], object)
    gone: set[int] = set()
    if not len(shapes):
        return solids
    a, b = shapely.STRtree(shapes).query(shapes, predicate="intersects")
    a, b = a[a != b], b[a != b]
    overlap = shapely.area(shapely.intersection(shapes[a], shapes[b])) > 0.5 * shapely.area(shapes[a])
    a, b = a[overlap], b[overlap]
    inside = shapely.covers(shapely.buffer(shapes[b], 0.6, join_style="mitre"), shapes[a])
    for i, j, within in zip(a.tolist(), b.tolist(), inside.tolist()):
        s, by = solids[i], solids[j]
        if j in gone or s.ident != by.ident or by.ground + by.low > s.ground + s.low + 0.1:
            continue
        top, eave = s.ground + s.eave + s.roof_h, by.ground + by.eave
        twin = s.poly.area > 0.9 * by.poly.area and eave > s.ground + s.eave - 0.1 and eave + by.roof_h > top - 0.1
        if within and (twin or top < eave - 0.1):
            gone.add(i)
        elif "flat" not in (s.roof, by.roof) and abs(eave + by.roof_h - top) < 0.1 and s.poly.area < by.poly.area:
            s.eave += 0.15
    return [s for k, s in enumerate(solids) if k not in gone]


def collect(osm: OsmData, terrain: Terrain, map_id: str, half: float, play: float, landmarks: list[dict], seed: int):
    """Return (solids, footprints) where footprints maps a building id to its outline polygon."""
    rng = random.Random(seed)
    outlines: list[Feature] = []
    parts: list[Feature] = []
    keep_out = shapely.union_all([Point(m["x"], m["y"]).buffer(m.get("clear", 18)) for m in landmarks]) if landmarks else Polygon()
    for area in osm.areas:
        t = area.tags
        if t.get("location") == "underground" or t.get("building") in {"no", "underground"} or \
                (parse_metres(t.get("layer")) or 0) < 0 or t.get("building:part") == "no":
            continue
        c = area.geom.representative_point()
        if abs(c.x) > half - 6 or abs(c.y) > half - 6 or area.geom.area < 9 or keep_out.contains(c):
            continue
        if "building:part" in t and "building" not in t:
            parts.append(area)
        elif "building" in t:
            outlines.append(area)
    part_index = shapely.STRtree([p.geom.representative_point() for p in parts]) if parts else None
    owned: dict[int, list[Feature]] = {}
    for i, outline in enumerate(outlines):
        if part_index is not None:
            hits = [parts[j] for j in part_index.query(outline.geom, predicate="contains")]
            low = [h for h in hits if (parse_metres(h.tags.get("min_height")) or 0) < 4 and not parse_metres(h.tags.get("building:min_level"))]
            if hits and shapely.union_all([h.geom for h in low] or [Polygon()]).area > 0.55 * outline.geom.area:
                owned[i] = hits

    index = shapely.STRtree([o.geom for o in outlines])
    known = np.array([parse_metres(o.tags.get("building:levels")) or 0 for o in outlines])
    solids: list[Solid] = []
    footprints: dict[int, Polygon] = {}
    next_id, hosts, idents = 1, _hosts(outlines, owned), {}
    palette, tiles = PALETTES.get(map_id, PALETTES["fulda"]), TILES.get(map_id, TILES["fulda"])
    for i, outline in enumerate(outlines):
        near = [known[j] for j in index.query(outline.geom.buffer(45)) if known[j] > 0]
        median = float(np.median(near)) if near else 0
        inside = outline.geom.representative_point()
        in_play = abs(inside.x) < play - 4 and abs(inside.y) < play - 4 and next_id < 65000
        ident, whole = 0, hosts.get(i, i)
        if in_play:
            if whole not in idents:
                idents[whole], next_id = next_id, next_id + 1
            ident = idents[whole]
            footprints[ident] = shapely.union(footprints[ident], outline.geom) if ident in footprints else outline.geom
        low, mean = _ground_under(terrain, polygons(outline.geom)[0])
        style_seed = rng.randrange(256)
        base_wall = parse_colour(outline.tags.get("building:colour"))
        # Buildings of one block share a colour family, like real estates do.
        block = random.Random(int((inside.x + 5000) // 90) * 7919 + int((inside.y + 5000) // 90) * 104729 + seed)
        family = palette[block.randrange(len(palette))] if block.random() < 0.6 else palette[rng.randrange(len(palette))]
        tile = tiles[block.randrange(len(tiles))] if block.random() < 0.7 else tiles[rng.randrange(len(tiles))]
        flat_tone = FLAT_TONES[rng.randrange(len(FLAT_TONES))]
        for source in owned.get(i, [outline]):
            tags = {**{k: v for k, v in outline.tags.items() if k in ("building", "amenity", "office", "tourism", "shop")}, **source.tags}
            if source is not outline and "building:levels" not in tags and "height" not in tags:
                tags.update({k: outline.tags[k] for k in ("building:levels", "height") if k in outline.tags})
            use = _use(tags)
            area = source.geom.area
            levels = _levels(tags, use, area, median)
            height = parse_metres(tags.get("height"))
            floor_h = 4.6 if use == "church" else (3.7 if use == "office" else FLOOR)
            min_h = parse_metres(tags.get("min_height"))
            if min_h is None:
                min_h = (parse_metres(tags.get("building:min_level")) or 0) * floor_h
            shape = _roof_shape(tags, use, area, levels, map_id, block)
            for poly in polygons(source.geom.simplify(0.18 if in_play else 0.8)):
                if poly.area < 5:
                    continue
                roof_h = _roof_height(tags, shape, poly, use)
                top = height if height and height > 1.5 else levels * floor_h + (roof_h if shape != "flat" else 0) + (0.6 if use != "shed" else 0)
                eave = max(top - roof_h, min_h + 0.3) if shape != "flat" else max(top, min_h + 0.3)
                wall = base_wall or parse_colour(tags.get("building:colour"))
                roof_colour = parse_colour(tags.get("roof:colour"))
                wall = _soften(wall) if wall else tuple(int(min(245, c * rng.uniform(0.95, 1.05))) for c in family)
                if use == "barn" and not base_wall:
                    wall = [(196, 190, 196), (176, 158, 144), (206, 196, 184)][block.randrange(3)]
                if use == "church" and not base_wall:
                    wall = (206, 184, 156) if map_id != "hamburg" else (168, 86, 66)
                roof_col = _soften(roof_colour) if roof_colour else (flat_tone if shape == "flat" else tile)
                if use == "church" and not roof_colour and shape in {"onion", "dome", "pyramidal", "cone"}:
                    roof_col = (96, 146, 130)
                style = _window_style(use, levels, area, eave, min_h, rng, outline.tags)
                solids.append(Solid(shapely.orient_polygons(poly), ident, min_h, eave, shape, roof_h, use, wall, roof_col,
                                    style, style_seed, min(low, mean) if mean - low > 3 else low, in_play))
    return _tidy(solids), footprints


def _window_style(use, levels, area, eave, min_h, rng, tags) -> int:
    if use == "shed":
        return W_NONE
    if use == "barn":
        return W_INDUSTRIAL
    if use == "church":
        return W_CHURCH
    if use == "office":
        style = W_GLASS if eave > 58 or (levels >= 9 and rng.random() < 0.5) else W_OFFICE
    else:
        style = W_GLASS if eave > 90 else W_HOME
    shop = min_h < 1 and area > 120 and (use == "office" or rng.random() < 0.28 or "shop" in tags)
    return style | (SHOP_FLAG if shop else 0)


def _roof_shape(tags, use, area, levels, map_id, rng) -> str:
    raw = tags.get("roof:shape")
    known = {"flat": "flat", "gabled": "gabled", "hipped": "hipped", "half-hipped": "hipped", "pyramidal": "pyramidal",
             "cone": "pyramidal", "conical": "pyramidal", "dome": "dome", "onion": "onion", "mansard": "mansard",
             "gambrel": "mansard", "skillion": "flat", "round": "mansard", "side_hipped": "hipped",
             "cross_gabled": "gabled", "saltbox": "gabled", "double_saltbox": "gabled", "quadruple_saltbox": "mansard"}
    if raw:
        return known.get(raw, "flat")
    if use == "shed":
        return "flat"
    if use == "church":
        return "gabled"
    if use in {"house", "barn"}:
        return "gabled" if rng.random() < 0.96 else "flat"
    if use == "office" or levels > 7 or area > 1600 or area < 45:
        return "flat"
    return "gabled" if rng.random() < PITCHED_SHARE.get(map_id, 0.9) else "flat"


def _roof_height(tags, shape, poly, use) -> float:
    if shape == "flat":
        return 0.0
    tagged = parse_metres(tags.get("roof:height"))
    if tagged and tagged > 0.2:
        return tagged
    span = 2 * poly.area / poly.length  # about the width of a long wing, half the width of a square
    if shape in {"dome", "onion"}:
        return math.sqrt(poly.area / math.pi) * (1.0 if shape == "dome" else 1.9)
    if shape == "pyramidal":
        return min(span * 1.3, 14.0)
    return float(min(max(span * (0.62 if use == "church" else 0.5), 1.4), 9.0 if use == "church" else 5.4))


def _rect(poly: Polygon) -> np.ndarray | None:
    rect = shapely.minimum_rotated_rectangle(poly)
    if rect.geom_type != "Polygon" or poly.area / max(rect.area, 1e-6) < 0.86 or poly.interiors:
        return None
    return np.asarray(shapely.orient_polygons(rect).exterior.coords)[:4, :2]


class Extruder:
    def __init__(self, solids: list[Solid], terrain: Terrain, stretch: float = 1.0) -> None:
        """`stretch` is how much the finished map grows in height for each metre it grows on the ground."""
        self.stretch = stretch
        self.solids = solids
        self.terrain = terrain
        self.index = shapely.STRtree([s.poly for s in solids])
        self.polys = np.array([s.poly for s in solids], object)

    def build(self, i: int, mesh: MeshBuilder, rng: random.Random) -> None:
        s = self.solids[i]
        c1 = (s.ident & 255, s.ident >> 8, s.style, s.seed)
        plain = (c1[0], c1[1], 0, s.seed)
        g = s.ground
        parapet = self._parapet(s)
        party = self._walls(i, mesh, s, g, parapet, c1)
        if s.roof == "flat":
            self._flat(i, mesh, s, g + s.eave, parapet, plain, rng)
            return
        z0 = g + s.eave
        rect = _rect(s.poly)
        if s.roof in {"dome", "onion"}:
            self._lathe_roof(mesh, s, z0, plain)
        elif s.roof == "pyramidal" and not s.poly.interiors:
            self._fan(mesh, s, z0, plain)
        elif rect is not None and s.roof in {"gabled", "hipped"}:
            self._ridge(i, mesh, s, rect, z0, plain, party)
        else:
            self._mansard(mesh, s, z0, plain)
        if s.play and s.use in {"house", "home", "any"} and s.poly.area > 60:
            p = s.poly.representative_point()
            for _ in range(1 if s.poly.area < 220 else 2):
                x, y = p.x + rng.uniform(-1.5, 1.5), p.y + rng.uniform(-1.5, 1.5)
                self._box(mesh, x, y, z0 + s.roof_h * 0.35, s.roof_h * 0.65 + 1.1, 0.9, 0.7, 0, (150, 96, 82, M_TRIM), plain)

    @staticmethod
    def _parapet(s: Solid) -> float:
        return 0.7 if s.roof == "flat" and s.play and s.poly.area > 60 and s.use != "shed" else 0.0

    def _walls(self, i, mesh, s: Solid, g, parapet, c1) -> list[tuple[np.ndarray, np.ndarray]]:
        """Emit the visible walls. Returns the edges shared with a neighbour of similar height."""
        party = []
        storey = 4.6 if s.use == "church" else (3.7 if s.use == "office" else FLOOR)
        bottom = g + s.low - (1.2 if s.low < 0.5 else 0)
        wall = (*s.wall, M_WALL)
        for ring in [s.poly.exterior, *s.poly.interiors]:
            pts = np.asarray(ring.coords)[:, :2]
            for a, b in zip(pts[:-1], pts[1:]):
                d = b - a
                length = float(np.hypot(*d))
                if length < 0.05:
                    continue
                out = np.array([d[1], -d[0]]) / length
                hidden = self._hidden_up_to(i, a, b, out, g)
                top = g + s.eave + parapet
                if hidden >= g + s.eave - 0.4:
                    party.append((a, b))
                    if hidden >= top - 0.1:
                        continue
                low = bottom if hidden <= bottom else hidden - 0.05
                claims = self._claims(i, a, b)
                bays = max(1, round(length / (3.4 if s.style & 7 != W_GLASS else 2.4) / self.stretch)) if length > 2.0 else 0
                v0 = (low - g - s.low) / storey
                v1 = (top - g - s.low) / storey
                style = c1 if bays and (hidden <= bottom + 1 or top - low > 6.5) else (c1[0], c1[1], 0, c1[3])
                if claims:
                    self._upright(mesh, a, b, box(0, low, length, top), claims, wall, style, bays / length, (g + s.low, storey))
                    continue
                mesh.quad((a[0], low, -a[1]), (b[0], low, -b[1]), (b[0], top, -b[1]), (a[0], top, -a[1]),
                          (out[0], 0, -out[1]), [(0, v0), (bays, v0), (bays, v1), (0, v1)], wall, style)
        return party

    def _top(self, i: int) -> float:
        s = self.solids[i]
        return s.ground + s.eave + self._parapet(s)

    def _claims(self, i, a, b) -> list[Polygon]:
        """What taller neighbours already show in the plane of the wall a-b, in metres along the wall and height."""
        length = float(np.hypot(*(b - a)))
        along = (b - a) / length
        out = np.array([along[1], -along[0]])
        claims = []
        for j in self.index.query(shapely.linestrings([a, b]), predicate="dwithin", distance=SAME_PLANE):
            if j == i or (self._top(j), -j) < (self._top(i), -i):
                continue
            other = self.solids[j]
            bottom = other.ground + other.low - (1.2 if other.low < 0.5 else 0)
            for ring in [other.poly.exterior, *other.poly.interiors]:
                pts = np.asarray(ring.coords)[:, :2] - a
                x, y = pts @ along, pts @ out
                x0, x1, y0, y1 = x[:-1], x[1:], y[:-1], y[1:]
                start, end = np.maximum(x0, 0), np.minimum(x1, length)
                for k in np.flatnonzero(end - start > 0.05):  # Only walls that face the same way run in the same direction.
                    slope = (y1[k] - y0[k]) / (x1[k] - x0[k])
                    if abs(slope) > 0.05:
                        continue
                    lo, hi = start[k], end[k]
                    if abs(slope) > 1e-4:  # Lines that cross at a small angle share a plane only near the crossing.
                        near = sorted(x0[k] + (side * SAME_PLANE - y0[k]) / slope for side in (-1, 1))
                        lo, hi = max(lo, near[0]), min(hi, near[1])
                    elif abs(y0[k]) > SAME_PLANE:
                        continue
                    if hi - lo > 0.05:
                        claims.append(box(lo, bottom, hi, self._top(j)))
        return claims

    @staticmethod
    def _upright(mesh, a, b, face, claims, colour, c1, bays=0.0, storeys=(0.0, 1.0)) -> None:
        """A standing face on the line a-b without the claimed parts. `face` is in metres along the line and height."""
        along = (b - a) / float(np.hypot(*(b - a)))
        for poly in polygons(face.difference(shapely.union_all(claims))):
            pts, idx = triangulate(poly)
            if len(idx):
                at = a + pts[:, :1] * along
                uv = np.column_stack([pts[:, 0] * bays, (pts[:, 1] - storeys[0]) / storeys[1]])
                mesh.add(np.column_stack([at[:, 0], pts[:, 1], -at[:, 1]]), (along[1], 0, along[0]), uv, colour, c1, idx.reshape(-1, 3)[:, ::-1])

    def _hidden_up_to(self, i, a, b, out, g) -> float:
        best = -1e9
        probe = shapely.points([a + (b - a) * t + out * 0.45 for t in (0.12, 0.5, 0.88)])
        hits = self.index.query(probe, predicate="intersects")
        if hits.shape[1] < 3:
            return best
        for j in np.unique(hits[1]):
            if j == i or (hits[1] == j).sum() < 3:
                continue
            other = self.solids[j]
            if other.low < 1.0 or other.low <= self.solids[i].low:
                best = max(best, other.ground + other.eave + self._parapet(other))
        return best

    @staticmethod
    def _facet(mesh, tri_pts, colour, c1) -> None:
        """Flat-shaded polygon fan, counter-clockwise from outside, points in (x, y north, height)."""
        p = np.asarray(tri_pts, np.float64)
        godot = np.stack([p[:, 0], p[:, 2], -p[:, 1]], -1)
        n = np.cross(godot[1] - godot[0], godot[2] - godot[0])
        length = np.linalg.norm(n)
        if length < 1e-6:
            return
        n /= length
        side = np.array([n[2], 0, -n[0]])
        ls = np.linalg.norm(side)
        side = side / ls if ls > 1e-3 else np.array([1.0, 0, 0])
        up = np.cross(n, side)
        uv = np.stack([godot @ side, godot @ up], -1)
        k = len(p)
        idx = [v for t in range(1, k - 1) for v in (0, t + 1, t)]
        mesh.add(godot, n, uv, colour, c1, idx)

    def _ridge(self, i, mesh, s: Solid, rect, z0, plain, party) -> None:
        c = rect
        l0, l1 = np.hypot(*(c[1] - c[0])), np.hypot(*(c[2] - c[1]))
        along_first = l0 >= l1
        # Row houses keep the ridge parallel to the street: it runs from one party wall to the other.
        votes = [0.0, 0.0]
        for a, b in party:
            d = b - a
            for k, e in enumerate((c[1] - c[0], c[2] - c[1])):
                votes[k] += abs(float(d @ e) / np.hypot(*e))
        if max(votes) > 0.6 * min(l0, l1) and s.roof == "gabled" and max(l0, l1) < 2.4 * min(l0, l1):
            along_first = votes[1] >= votes[0]
        if not along_first:
            c = np.roll(c, -1, axis=0)
        span = float(np.hypot(*(c[2] - c[1])))
        length = float(np.hypot(*(c[1] - c[0])))
        axis = (c[1] - c[0]) / max(length, 1e-6)
        across = (c[2] - c[1]) / max(span, 1e-6)
        h = min(s.roof_h, span * 0.75)
        z1 = z0 + h
        over = 0.45 if s.play else 0.0
        drop = over * h / (span / 2)
        e = [c[0] - across * over, c[1] - across * over, c[2] + across * over, c[3] + across * over]
        inset = min(span / 2, length / 2 - 0.05) if s.roof == "hipped" else -0.2
        r0, r1 = (c[0] + c[3]) / 2 + axis * inset, (c[1] + c[2]) / 2 - axis * inset
        if s.roof == "gabled":
            # In a row the next roof starts where this one ends.
            ends = [float(((p + q) / 2 - c[0]) @ axis) for p, q in party if abs((q - p) @ across) > 0.7 * np.hypot(*(q - p))]
            back, front = (0.0 if any(abs(x - at) < 0.5 for x in ends) else 0.2 for at in (0, length))
            e = [e[0] - axis * back, e[1] + axis * front, e[2] + axis * front, e[3] - axis * back]
            r0, r1 = r0 + axis * (0.2 - back), r1 - axis * (0.2 - front)
        P = lambda q, z: (q[0], q[1], z)  # noqa: E731
        tile = (*s.top, M_TILE)
        ze = z0 - drop
        self._facet(mesh, [P(e[0], ze), P(e[1], ze), P(r1, z1), P(r0, z1)], tile, plain)
        self._facet(mesh, [P(e[2], ze), P(e[3], ze), P(r0, z1), P(r1, z1)], tile, plain)
        if s.roof == "hipped":
            self._facet(mesh, [P(e[1], ze), P(e[2], ze), P(r1, z1)], tile, plain)
            self._facet(mesh, [P(e[3], ze), P(e[0], ze), P(r0, z1)], tile, plain)
        else:
            wall = (*s.wall, M_WALL)
            m0, m1 = (c[0] + c[3]) / 2, (c[1] + c[2]) / 2
            for a, b, m in ((c[1], c[2], m1), (c[3], c[0], m0)):
                if claims := self._claims(i, a, b):
                    self._upright(mesh, a, b, Polygon([(0, z0), (span, z0), (span / 2, z1)]), claims, wall, plain)
                else:
                    self._facet(mesh, [P(a, z0), P(b, z0), P(m, z1)], wall, plain)

    def _mansard(self, mesh, s: Solid, z0, c1) -> None:
        span = 2 * s.poly.area / s.poly.length
        depth = min(span * 0.45, 4.2)
        inner = s.poly.buffer(-depth, join_style="mitre", mitre_limit=2.5).simplify(0.1)
        tile, top = (*s.top, M_TILE), (*tuple(int(c * 0.86 + 14) for c in s.top), M_FLAT)
        z1 = z0 + min(s.roof_h, depth * 1.15)
        if inner.is_empty:
            self._cap(mesh, s.poly, z0, top, c1)
            return
        rim = s.poly.exterior if not s.poly.interiors else s.poly.boundary
        for ring in polygons(s.poly.difference(inner)):
            pts, idx = triangulate(ring)
            z = np.where(shapely.distance(shapely.points(pts), rim) < 0.05, z0, z1)
            p3 = np.column_stack([pts, z])
            for t in idx.reshape(-1, 3):
                self._facet(mesh, p3[t], tile, c1)
        for poly in polygons(inner):
            self._cap(mesh, poly, z1, top, c1)

    @staticmethod
    def _cap(mesh, poly, z, colour, c1) -> None:
        pts, idx = triangulate(poly)
        if len(idx):
            pos = np.column_stack([pts[:, 0], np.full(len(pts), z), -pts[:, 1]])
            mesh.add(pos, (0, 1, 0), pts, colour, c1, idx.reshape(-1, 3)[:, ::-1])

    def _fan(self, mesh, s: Solid, z0, c1) -> None:
        pts = np.asarray(s.poly.exterior.coords)[:-1, :2]
        centre = s.poly.centroid
        apex = (centre.x, centre.y, z0 + s.roof_h)
        for a, b in zip(pts, np.roll(pts, -1, axis=0)):
            self._facet(mesh, [(a[0], a[1], z0), (b[0], b[1], z0), apex], (*s.top, M_TILE), c1)

    def _lathe_roof(self, mesh, s: Solid, z0, c1) -> None:
        pts = np.asarray(shapely.segmentize(s.poly.exterior, 4.0).simplify(0.05).coords)[:-1, :2]
        centre = np.array([s.poly.centroid.x, s.poly.centroid.y])
        if s.roof == "dome":
            profile = [(math.cos(t), math.sin(t)) for t in np.linspace(0, math.pi / 2 * 0.98, 7)]
        else:
            profile = [(1, 0), (1.14, 0.12), (1.12, 0.24), (0.86, 0.4), (0.45, 0.56), (0.2, 0.7), (0.07, 0.86), (0.01, 1)]
        rings = [(centre + (pts - centre) * k, z0 + s.roof_h * z) for k, z in profile]
        for (lo, zl), (hi, zh) in zip(rings, rings[1:]):
            for k in range(len(pts)):
                n = (k + 1) % len(pts)
                self._facet(mesh, [(*lo[k], zl), (*lo[n], zl), (*hi[n], zh), (*hi[k], zh)], (*s.top, M_FLAT), c1)

    @staticmethod
    def _box(mesh, x, y, z, h, w, d, heading, colour, c1) -> None:
        ca, sa = math.cos(heading), math.sin(heading)
        corner = [(x + px * ca - py * sa, y + px * sa + py * ca)
                  for px, py in ((-w / 2, -d / 2), (w / 2, -d / 2), (w / 2, d / 2), (-w / 2, d / 2))]
        for k in range(4):
            a, b = corner[k], corner[(k + 1) % 4]
            dx, dy = b[0] - a[0], b[1] - a[1]
            n = math.hypot(dx, dy)
            mesh.quad((a[0], z, -a[1]), (b[0], z, -b[1]), (b[0], z + h, -b[1]), (a[0], z + h, -a[1]),
                      (dy / n, 0, dx / n), (0, 0), colour, c1)
        mesh.quad(*[(p[0], z + h, -p[1]) for p in corner], (0, 1, 0), (0, 0), colour, c1)

    def _flat(self, i, mesh, s: Solid, z, parapet, c1, rng) -> None:
        top, area = (*s.top, M_FLAT), s.poly
        for j in self.index.query(s.poly, predicate="intersects"):
            other = self.solids[j]
            if j != i and other.roof == "flat" and other.ground + other.eave - z < 1 and (self._top(j), -j) > (self._top(i), -i):
                area = area.difference(other.poly)
        if parapet == 0:
            for poly in polygons(area):
                self._cap(mesh, poly, z, top, c1)
            return
        inner = area.buffer(-0.45, join_style="mitre", mitre_limit=2)
        trim = tuple(int(min(250, c * 0.55 + 118)) for c in s.top)
        for poly in polygons(area.difference(inner)):
            self._cap(mesh, poly, z + parapet, (*trim, M_TRIM), c1)
        for poly in polygons(inner):
            self._cap(mesh, poly, z, top, c1)
            for ring in [poly.exterior, *poly.interiors]:
                pts = np.asarray(ring.coords)[:, :2]
                if shapely.is_ccw(ring) != (ring is poly.exterior):
                    pts = pts[::-1]
                for a, b in zip(pts[:-1], pts[1:]):
                    d = b - a
                    n = float(np.hypot(*d))
                    if n > 0.3:
                        mesh.quad((b[0], z, -b[1]), (a[0], z, -a[1]), (a[0], z + parapet, -a[1]), (b[0], z + parapet, -b[1]),
                                  (-d[1] / n, 0, -d[0] / n), (0, 0), (*trim, M_TRIM), c1)
        self._roof_furniture(mesh, s, z, c1, rng)

    def _roof_furniture(self, mesh, s: Solid, z, c1, rng) -> None:
        area = s.poly.area
        inner = s.poly.buffer(-2.2)
        if area < 110 or inner.is_empty:
            return
        shapely.prepare(inner)
        rect = np.asarray(shapely.minimum_rotated_rectangle(s.poly).exterior.coords)[:4, :2]
        e0, e1 = rect[1] - rect[0], rect[2] - rect[1]
        if np.hypot(*e0) < np.hypot(*e1):
            e0, e1 = e1, e0
        heading = math.atan2(e0[1], e0[0])
        x0, y0, x1, y1 = inner.bounds
        metal = (176, 172, 184, M_METAL)
        for _ in range(min(7, 1 + int(area / 320))):
            x, y = rng.uniform(x0, x1), rng.uniform(y0, y1)
            if inner.contains(Point(x, y)):
                big = rng.random() < 0.3
                w, d, h = (rng.uniform(3, 5), rng.uniform(2.6, 3.6), rng.uniform(2, 2.8)) if big else \
                          (rng.uniform(1.2, 2.4), rng.uniform(1.0, 1.8), rng.uniform(0.8, 1.4))
                self._box(mesh, x, y, z, h, w, d, heading, (*s.wall, M_TRIM) if big else metal, c1)
        if rng.random() > (0.42 if area < 3000 else 0.65):
            return
        ca, sa = math.cos(heading), math.sin(heading)
        cx, cy = rect.mean(0)
        lx, ly = np.hypot(*e0), np.hypot(*e1)
        part = rng.uniform(0.35, 0.9)
        tables = 0
        for gy in np.arange(-ly / 2 + 2.5, ly / 2 - 2.5, 3.0):
            for gx in np.arange(-lx / 2 + 4, (-0.5 + part) * lx, 6.6):
                corner = [(cx + px * ca - py * sa, cy + px * sa + py * ca) for px, py in
                          ((gx, gy - 1.1), (gx + 6.0, gy - 1.1), (gx + 6.0, gy + 1.1), (gx, gy + 1.1))]
                if tables < 90 and all(inner.contains(Point(p)) for p in corner):
                    tables += 1
                    zs = (z + 0.35, z + 0.35, z + 0.95, z + 0.95)
                    mesh.quad(*[(p[0], h, -p[1]) for p, h in zip(corner, zs)], (0, 0.96, 0.27),
                              [(0, 0), (5, 0), (5, 2), (0, 2)], (40, 58, 112, M_SOLAR), c1)


def tv_tower(mesh: MeshBuilder, x: float, y: float, ground: float, stretch: float = 1.0) -> None:
    """Berlin's Fernsehturm: flared shaft, tiled steel sphere and striped antenna. `stretch` keeps the sphere round."""
    grey, steel = (206, 198, 200, M_TRIM), (188, 194, 212, M_GLASS)
    profile = [(16, 0, grey), (11, 8, grey), (8.6, 30, grey), (7, 90, grey), (5.6, 185, grey), (5.4, 200, grey)]
    sphere = [(math.cos(t) * 16.0, 215 + math.sin(t) * 16.0, steel) for t in np.linspace(-1.2, 1.25, 11)]
    mast = [(3.4, 232, grey), (3.2, 250, grey)]
    for k in range(9):
        colour = (206, 66, 58, M_TRIM) if k % 2 == 0 else (238, 232, 232, M_TRIM)
        r = 2.4 - k * 0.2
        mast += [(r, 250 + k * 13, colour), (r - 0.1, 263 + k * 13, colour)]
    rings = [(r * stretch, z, colour) for r, z, colour in profile + sphere + mast]
    seg = 24
    ang = np.linspace(0, 2 * math.pi, seg, endpoint=False)
    for (r0, z0, _), (r1, z1, colour) in zip(rings, rings[1:]):
        slope = (r0 - r1) / max(math.hypot(z1 - z0, r0 - r1), 1e-6)
        for k in range(seg):
            a, b = ang[k], ang[(k + 1) % seg]
            pt = lambda r, z, t: (x + r * math.cos(t), ground + z, -(y + r * math.sin(t)))  # noqa: E731
            n = [(math.cos(t), slope, -math.sin(t)) for t in (a, b, b, a)]
            mesh.quad(pt(r0, z0, a), pt(r0, z0, b), pt(r1, z1, b), pt(r1, z1, a), n, (-1, -1), colour, (0, 0, 0, 0))
