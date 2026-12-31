"""Decide what covers the ground and how it is painted. Produces ordered layers of flat polygons."""

from __future__ import annotations

import math
import random
from collections import Counter
from dataclasses import dataclass, field

import numpy as np
import shapely
from shapely import affinity
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import substring

from .osm import Feature, OsmData, parse_metres, polygons

# Surface codes, shared with assets/shaders/ground.gdshader.
PLAIN, GRASS, FOREST, CROP, ASPHALT, PAVING, MARKING, PITCH, TARTAN, BALLAST, SOIL, KERB, WALL = range(13)

ROAD_WIDTH = {"motorway": 12.5, "motorway_link": 6.5, "trunk": 11.0, "trunk_link": 6.0, "primary": 10.5,
              "primary_link": 6.0, "secondary": 9.5, "secondary_link": 6.0, "tertiary": 8.5, "tertiary_link": 6.0,
              "unclassified": 7.0, "residential": 7.5, "living_street": 6.5, "busway": 6.5, "service": 4.6, "road": 6.5}
MAJOR = {"motorway", "trunk", "primary", "secondary", "tertiary", "motorway_link", "trunk_link", "primary_link",
         "secondary_link", "tertiary_link"}
WALKS = {"footway", "path", "cycleway", "steps", "bridleway", "pedestrian", "corridor"}

COL = {
    "courtyard": (152, 134, 130),
    "asphalt": (92, 86, 104), "service": (104, 97, 112), "sidewalk": (190, 172, 170), "kerb": (238, 226, 218),
    "path": (202, 182, 170), "plaza": (184, 166, 162), "mark": (244, 240, 236), "grass": (104, 128, 66),
    "park": (92, 124, 62), "meadow": (128, 142, 74), "scrub": (96, 112, 62), "forest": (84, 94, 58),
    "soil": (150, 122, 100), "sand": (212, 186, 146), "ballast": (128, 112, 112), "tie": (98, 84, 86),
    "rail": (214, 206, 208), "garden": (122, 134, 80), "track": (164, 138, 112), "yard": (160, 146, 144),
    "tartan": (176, 74, 58), "pitch": (92, 146, 62), "court": (74, 128, 190), "clay": (190, 98, 66),
    "wall": (170, 158, 160), "parking_blue": (70, 130, 214), "brook": (126, 164, 160),
}
CROPS = [(214, 178, 92), (224, 196, 66), (118, 148, 66), (150, 116, 88), (196, 170, 112), (98, 134, 62), (178, 158, 86)]


@dataclass(slots=True)
class Layer:
    name: str
    offset: float
    shapes: list
    colour: tuple[int, int, int]
    code: int
    param: tuple[int, int, int, int] = (0, 0, 0, 0)
    detail: bool = False  # only built inside the playable area


@dataclass
class Landcover:
    layers: list[Layer] = field(default_factory=list)
    water: object = None
    road: object = None
    walk: object = None
    lines: list[tuple[LineString, float, str]] = field(default_factory=list)  # drivable centre lines
    cars: list[tuple[float, float, float]] = field(default_factory=list)      # x, y, heading
    forest: object = None
    crops: list = field(default_factory=list)
    rails: object = None
    green: object = None
    blocked_trees: object = None


def road_width(tags: dict[str, str]) -> float:
    width = parse_metres(tags.get("width") or tags.get("est_width"))
    if width and 2.5 <= width <= 30:
        return width
    base = ROAD_WIDTH.get(tags["highway"], 6.0)
    lanes = parse_metres(tags.get("lanes"))
    if lanes and lanes >= 1:
        base = max(lanes, 1) * 3.25 + 0.9
        if tags["highway"] in {"residential", "tertiary", "secondary", "living_street"}:
            base += 1.6
    return float(min(max(base, 4.0), 26.0))


def strip(line, width: float):
    return shapely.buffer(line, width / 2, cap_style="flat", join_style="round", quad_segs=3)


def dashes(line: LineString, dash: float, gap: float, width: float) -> list[Polygon]:
    out, d = [], gap / 2
    while d + dash <= line.length:
        out.append(strip(substring(line, d, d + dash), width))
        d += dash + gap
    return out


def _lines(geom) -> list[LineString]:
    if geom.is_empty:
        return []
    if geom.geom_type == "LineString":
        return [geom]
    return [g for part in getattr(geom, "geoms", []) for g in _lines(part)]


def _underground(tags: dict[str, str]) -> bool:
    layer = parse_metres(tags.get("layer")) or 0
    return tags.get("tunnel") not in (None, "no") or tags.get("covered") == "yes" or \
        tags.get("indoor") == "yes" or tags.get("location") == "underground" or layer <= -1


def _heading(line: LineString, at: float) -> float:
    a, b = line.interpolate(max(at - 1, 0)), line.interpolate(min(at + 1, line.length))
    return math.atan2(b.y - a.y, b.x - a.x)


def _oriented(poly) -> tuple[float, float, float, float, float]:
    """Centre, heading of the long side, long and short side length of the minimum rectangle."""
    rect = shapely.minimum_rotated_rectangle(poly)
    c = np.asarray(rect.exterior.coords)[:4]
    e0, e1 = c[1] - c[0], c[2] - c[1]
    l0, l1 = float(np.hypot(*e0)), float(np.hypot(*e1))
    long = e0 if l0 >= l1 else e1
    return float(c[:, 0].mean()), float(c[:, 1].mean()), math.atan2(long[1], long[0]), max(l0, l1), min(l0, l1)


def _place(shapes, cx, cy, heading):
    return [affinity.translate(affinity.rotate(s, heading, (0, 0), use_radians=True), cx, cy) for s in shapes]


def soccer_lines(length: float, width: float) -> list:
    w = 0.2
    hx, hy = length / 2 - 1.5, width / 2 - 1.5
    k = min(hx / 52.5, hy / 34)
    items = [LineString([(-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy), (-hx, -hy)]), LineString([(0, -hy), (0, hy)]),
             Point(0, 0).buffer(9.15 * k, 24).exterior]
    for s in (-1, 1):
        for depth, half in ((16.5, 20.15), (5.5, 9.16)):
            items.append(LineString([(s * hx, -half * k), (s * (hx - depth * k), -half * k),
                                     (s * (hx - depth * k), half * k), (s * hx, half * k)]))
        arc = Point(s * (hx - 11 * k), 0).buffer(9.15 * k, 24).exterior
        side = box(-hx, -hy, hx, hy)
        items.append(arc.intersection(side.difference(box(*sorted((s * hx, s * (hx - 16.5 * k)))[:1], -hy,
                                                          sorted((s * hx, s * (hx - 16.5 * k)))[1], hy))))
    return [shapely.buffer(i, w / 2, cap_style="flat") for i in items] + [Point(0, 0).buffer(0.35)]


def court_lines(length: float, width: float) -> list:
    hx, hy = length / 2 - 1, width / 2 - 1
    r = min(hy * 0.55, 6.0)
    items = [LineString([(-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy), (-hx, -hy)]), LineString([(0, -hy), (0, hy)]),
             Point(0, 0).buffer(min(hy * 0.3, 2.5), 16).exterior]
    for s in (-1, 1):
        items.append(Point(s * hx, 0).buffer(r, 16).exterior.intersection(box(-hx, -hy, hx, hy)))
    return [shapely.buffer(i, 0.08, cap_style="flat") for i in items]


def tennis_lines(length: float, width: float) -> list:
    hx, hy = min(11.9, length / 2 - 0.5), min(5.5, width / 2 - 0.4)
    sy = hy * 0.75
    items = [LineString([(-hx, -hy), (hx, -hy), (hx, hy), (-hx, hy), (-hx, -hy)]), LineString([(-hx, -sy), (hx, -sy)]),
             LineString([(-hx, sy), (hx, sy)]), LineString([(-hx * .54, -sy), (-hx * .54, sy)]),
             LineString([(hx * .54, -sy), (hx * .54, sy)]), LineString([(-hx * .54, 0), (hx * .54, 0)]),
             LineString([(0, -hy - .3), (0, hy + .3)])]
    return [shapely.buffer(i, 0.08, cap_style="flat") for i in items]


def parking_lot(poly, rng: random.Random, blocked) -> tuple[list, list]:
    """White bay lines and parked cars for one open-air car park."""
    cx, cy, heading, length, width = _oriented(poly)
    inner = poly.buffer(-0.6)
    lines, cars = [], []
    if inner.is_empty or length < 10 or width < 7:
        return lines, cars
    shapely.prepare(inner)
    module = 16.0
    rows = max(1, int((width + 5) // module))
    start = -((rows - 1) * module) / 2 if width >= 15 else 0
    ca, sa = math.cos(heading), math.sin(heading)

    def world(px, py):
        return cx + px * ca - py * sa, cy + px * sa + py * ca

    for r in range(rows):
        for side in (-1, 1):
            if width < 15 and side == 1:
                continue
            yc = start + r * module + side * 5.5 if width >= 15 else 0
            n = int(length // 2.7)
            for i in range(n + 1):
                px = -length / 2 + i * 2.7
                a, b = world(px, yc - 2.4), world(px, yc + 2.4)
                seg = LineString([a, b])
                if inner.contains(seg):
                    lines.append(strip(seg, 0.16))
                    c = world(px + 1.35, yc)
                    if rng.random() < 0.58 and inner.contains(Point(c)) and not blocked(c):
                        cars.append((c[0], c[1], heading + math.pi / 2 * (1 if rng.random() < 0.5 else -1)))
    return lines, cars


def _courtyards(osm: OsmData, bounds):
    """Paved ground between houses that stand close together. Detached houses keep their gardens."""
    houses = [a.geom for a in osm.areas if "building" in a.tags and a.geom.intersects(bounds)]
    if not houses:
        return Polygon()
    blocks = shapely.union_all(houses).buffer(4.5, quad_segs=2).buffer(-3.5, quad_segs=2)
    return shapely.union_all([p for p in polygons(blocks) if p.area > 1400]).simplify(0.4).intersection(bounds)


def build_landcover(osm: OsmData, half: float, play: float, kind: str, seed: int, brooks: float = 0.0) -> Landcover:
    """`brooks` is how wide streams are, in real metres, where OpenStreetMap only has a line. They are shallow and stop nobody."""
    rng = random.Random(seed)
    lc = Landcover()
    bounds, detail = box(-half, -half, half, half), box(-play, -play, play, play)
    groups: dict[str, list] = {}

    def put(name, geom):
        groups.setdefault(name, []).append(geom)

    water, crops = [], []
    for area in osm.areas:
        t, g = area.tags, area.geom
        if _underground(t) or not g.intersects(bounds):
            continue
        use, nat, lei, ame = t.get("landuse"), t.get("natural"), t.get("leisure"), t.get("amenity")
        if nat == "water" or t.get("waterway") in {"riverbank", "dock"} or use in {"basin", "reservoir"}:
            if t.get("water") not in {"pool", "fountain"} and t.get("intermittent") != "yes":
                water.append(g)
        elif use in {"farmland", "vineyard", "orchard"}:
            crops.append(area)
        elif use == "forest" or nat == "wood":
            put("forest", g)
        elif use in {"grass", "village_green", "recreation_ground", "cemetery", "allotments", "flowerbed", "greenfield"}:
            put("grass", g)
        elif use == "meadow" or nat in {"grassland", "wetland"}:
            put("meadow", g)
        elif nat in {"scrub", "heath"}:
            put("scrub", g)
        elif nat in {"sand", "beach", "bare_rock"} or lei == "playground":
            put("sand", g)
        elif lei in {"park", "garden", "golf_course", "dog_park"}:
            put("park", g)
        elif lei == "pitch":
            put("pitch", area)
        elif lei == "swimming_pool":
            put("pool", g)
        elif ame == "parking" and t.get("parking") in {None, "surface", "yes"} and "building" not in t:
            put("parking", g)
        elif use in {"construction", "brownfield", "landfill", "quarry"}:
            put("soil", g)
        elif use == "railway":
            put("ballast_area", g)
        elif use in {"industrial", "commercial", "retail"} or ame in {"fuel", "marketplace", "bus_station"}:
            put("yard", g)
        elif use in {"residential", "farmyard"} and kind != "city":
            put("garden", g)
        elif t.get("place") == "square" or t.get("highway") in {"pedestrian", "footway"}:
            put("plaza", g)
    lc.water = shapely.union_all(water).intersection(bounds).buffer(0) if water else Polygon()

    roads, side, tracks, walks = [], [], [], []
    marked: list[tuple[LineString, float, dict]] = []
    vertex_use: Counter = Counter()
    for line in osm.lines:
        t, g = line.tags, line.geom
        hw = t.get("highway")
        if not hw or _underground(t) or not g.intersects(bounds):
            continue
        if hw in ROAD_WIDTH:
            w = road_width(t)
            roads.append(strip_round(g, w))
            if hw != "service" and (kind != "fields" or t.get("sidewalk") not in {None, "no", "none"}):
                side.append(strip_round(g, w + 5.4))
            lc.lines.append((g, w, hw))
            coords = list(g.coords)
            if hw != "service":
                marked.append((g, w, t))
                for i, c in enumerate(coords):
                    vertex_use[c] += 1 if i in (0, len(coords) - 1) else 2
        elif hw == "track":
            tracks.append(strip_round(g, 3.4))
            lc.lines.append((g, 3.4, hw))
        elif hw in WALKS and t.get("footway") not in {"sidewalk", "crossing"}:
            if t.get("area") == "yes":
                put("plaza", shapely.make_valid(Polygon(g.coords)) if g.is_ring else strip_round(g, 3))
            else:
                walks.append(strip_round(g, 6.0 if hw == "pedestrian" else 2.4))

    road = shapely.union_all(roads)
    road = road.buffer(3.5, quad_segs=4).buffer(-3.5, quad_segs=4).simplify(0.1) if roads else Polygon()
    parking = shapely.union_all(groups.get("parking", []) or [Polygon()])
    walk = shapely.union_all(side).buffer(1.5, quad_segs=3).buffer(-1.5, quad_segs=3).simplify(0.12) if side else Polygon()
    walk = walk.difference(road)
    walk = shapely.union_all([p for p in polygons(walk) if p.area > 6])
    kerb = shapely.union_all([road.buffer(0.42, quad_segs=3), parking.buffer(0.35)]).difference(road).difference(parking) \
        if kind != "fields" else (road.buffer(0.3).difference(road).intersection(walk.buffer(1)) if side else Polygon())
    kerb = kerb.simplify(0.05)
    lc.road, lc.walk = road, walk

    add = lc.layers.append
    green = []
    if "yard" in groups:
        add(Layer("yard", 0.02, [shapely.union_all(groups["yard"])], COL["yard"], PLAIN))
    if "garden" in groups:
        add(Layer("garden", 0.02, [shapely.union_all(groups["garden"])], COL["garden"], GRASS))
    if kind == "town":
        add(Layer("courtyard", 0.025, [_courtyards(osm, bounds)], COL["courtyard"], PLAIN))
    taken = Polygon()
    for area in sorted(crops, key=lambda a: a.geom.area):
        g = area.geom.intersection(bounds).difference(taken)
        if g.area < 50:
            continue
        _, _, heading, _, _ = _oriented(area.geom)
        crop = rng.randrange(len(CROPS))
        tone = rng.uniform(0.92, 1.08)
        colour = tuple(int(min(255, c * tone)) for c in CROPS[crop])
        add(Layer("crop", 0.03, [g], colour, CROP, (int((heading % math.pi) / math.pi * 255), crop, rng.randrange(256), 0)))
        lc.crops.append((g, crop, heading))
        taken = shapely.union_all([taken, g]) if area.geom.area < 2000 else taken
    for name, offset, code in (("meadow", 0.05, GRASS), ("park", 0.07, GRASS), ("grass", 0.09, GRASS),
                               ("scrub", 0.10, GRASS), ("forest", 0.11, FOREST), ("soil", 0.08, SOIL),
                               ("sand", 0.12, SOIL), ("ballast_area", 0.06, BALLAST)):
        if name in groups:
            merged = shapely.union_all(groups[name]).intersection(bounds)
            add(Layer(name, offset, [merged], COL["ballast" if name == "ballast_area" else name], code))
            if code in (GRASS, FOREST):
                green.append(merged)
            if name == "forest":
                lc.forest = merged
    if "plaza" in groups:
        add(Layer("plaza", 0.13, [shapely.union_all(groups["plaza"])], COL["plaza"], PAVING))
    streams = [strip_round(f.geom, brooks) for f in osm.lines if f.tags.get("waterway") in {"stream", "river"} and not _underground(f.tags)] if brooks else []
    if streams:
        add(Layer("brook", 0.14, [shapely.union_all(streams).intersection(bounds).difference(lc.water).difference(road)], COL["brook"], PLAIN))
    if walks:
        add(Layer("path", 0.15, [shapely.union_all(walks).difference(road)], COL["path"], PLAIN))
    if tracks:
        add(Layer("track", 0.15, [shapely.union_all(tracks).difference(road)], COL["track"], SOIL))
    if not parking.is_empty:
        add(Layer("parking", 0.17, [parking.difference(road)], COL["service"], ASPHALT))
    add(Layer("sidewalk", 0.19, [walk], COL["sidewalk"], PAVING))
    add(Layer("kerb", 0.22, [kerb], COL["kerb"], KERB))
    add(Layer("road", 0.20, [road], COL["asphalt"], ASPHALT))
    if "pool" in groups:
        add(Layer("pool_rim", 0.2, [shapely.union_all(groups["pool"]).buffer(1.2)], COL["kerb"], PLAIN))
        add(Layer("pool", 0.23, groups["pool"], (70, 178, 226), PLAIN))

    _rails(osm, lc, bounds, detail)
    _markings(osm, lc, marked, vertex_use, road, detail)
    _sports(groups.get("pitch", []), osm, lc, detail)
    _parked_cars(groups.get("parking", []), lc, marked, vertex_use, road, detail, rng, kind)
    lc.green = shapely.union_all(green) if green else Polygon()
    return lc


def strip_round(line, width: float):
    return shapely.buffer(line, width / 2, cap_style="round", join_style="round", quad_segs=4)


def _rails(osm: OsmData, lc: Landcover, bounds, detail) -> None:
    beds, rails, ties = [], [], []
    for line in osm.lines:
        t, g = line.tags, line.geom
        mode = t.get("railway")
        if mode not in {"rail", "light_rail", "tram", "narrow_gauge"} or _underground(t) or not g.intersects(bounds):
            continue
        if mode != "tram":
            beds.append(strip_round(g, 4.4))
        for part in _lines(g.intersection(detail)):
            for side in (-0.75, 0.75):
                rails.append(strip(part.offset_curve(side), 0.2))
            if mode != "tram":
                ties += dashes(part, 0.5, 1.1, 2.6)
    if beds:
        lc.rails = shapely.union_all(beds)
        lc.layers.append(Layer("ballast", 0.24, [lc.rails], COL["ballast"], BALLAST))
        lc.layers.append(Layer("ties", 0.27, ties, COL["tie"], PLAIN, detail=True))
    if rails:
        lc.layers.append(Layer("rails", 0.30, rails, COL["rail"], MARKING, detail=True))


def _junctions(marked, vertex_use):
    radius: dict = {}
    for g, w, _ in marked:
        for c in g.coords:
            if vertex_use[c] >= 3:
                radius[c] = max(radius.get(c, 0), w * 0.75 + 2.5)
    if not radius:
        return Polygon()
    return shapely.union_all(shapely.buffer(shapely.points(list(radius)), list(radius.values()), quad_segs=3))


def _markings(osm: OsmData, lc: Landcover, marked, vertex_use, road, detail) -> None:
    paint = []
    junctions = _junctions(marked, vertex_use)
    trees = [g for g, _, _ in marked]
    index = shapely.STRtree(trees)
    zebra_zones = []
    for point in osm.points:
        t = point.tags
        if t.get("highway") != "crossing" or t.get("crossing") in {"unmarked", "no"} or not detail.contains(point.geom):
            continue
        near = index.nearest(point.geom)
        if near is None or trees[near].distance(point.geom) > 1.5:
            continue
        line, width, tags = marked[near]
        heading = _heading(line, line.project(point.geom))
        n = int(width // 1.05)
        bars = [box(-1.6, -width / 2 + 0.3 + i * 1.05, 1.6, -width / 2 + 0.85 + i * 1.05) for i in range(n)]
        paint += _place(bars, point.geom.x, point.geom.y, heading)
        zebra_zones.append(point.geom.buffer(3.4))
    clear = shapely.union_all([junctions, *zebra_zones])
    for line, width, tags in marked:
        if not line.intersects(detail):
            continue
        lanes = int(parse_metres(tags.get("lanes")) or 0)
        oneway = tags.get("oneway") == "yes" or tags.get("junction") == "roundabout"
        if tags["highway"] not in MAJOR and (width < 6.5 or oneway):
            continue
        lanes = lanes or (1 if oneway else 2)
        for i in range(1, lanes):
            offset = (i - lanes / 2) * (width - 0.8) / lanes
            path = line if abs(offset) < 0.05 else line.offset_curve(offset)
            for part in _lines(path.difference(clear).intersection(detail)):
                centre = not oneway and lanes >= 4 and i == lanes // 2
                paint += [strip(part, 0.24)] if centre else dashes(part, 3.2, 4.2, 0.2)
    lc.layers.append(Layer("paint", 0.25, paint, COL["mark"], MARKING, detail=True))


def _sports(pitches: list[Feature], osm: OsmData, lc: Landcover, detail) -> None:
    fill: dict[tuple, list] = {}
    paint = []
    for pitch in pitches:
        g, sport = pitch.geom, pitch.tags.get("sport", "")
        cx, cy, heading, length, width = _oriented(g)
        if "tennis" in sport and "table" not in sport:
            key, lines = (COL["clay"], TARTAN), tennis_lines(length, width) if length < 45 else []
        elif "soccer" in sport or "american_football" in sport or "rugby" in sport:
            grass = length > 45 and pitch.tags.get("surface") not in {"asphalt", "tartan"}
            key, lines = (COL["pitch"], PITCH) if grass else (COL["court"], TARTAN), soccer_lines(length, width)
        elif any(s in sport for s in ("basketball", "multi", "handball", "hockey", "volleyball")) and "beach" not in sport:
            key, lines = (COL["court"], TARTAN), court_lines(length, width) if width > 8 else []
        elif "beach" in sport or "table" in sport or "boules" in sport:
            key, lines = (COL["sand"], SOIL), []
        else:
            key, lines = (COL["pitch"], PITCH), []
        angle = int((heading % math.pi) / math.pi * 255)
        fill.setdefault((*key, angle), []).append(g)
        if g.intersects(detail):
            shapely.prepare(g)
            paint += [p.intersection(g) for p in _place(lines, cx, cy, heading)]
    for (colour, code, angle), shapes in fill.items():
        lc.layers.append(Layer("pitch", 0.21, shapes, colour, code, (angle, 0, 0, 0)))
    for line in osm.lines:
        if line.tags.get("leisure") == "track" and line.geom.is_ring and line.geom.length > 180:
            lc.layers.append(Layer("tartan", 0.205, [strip(line.geom, 9.0)], COL["tartan"], TARTAN))
            for k in range(-3, 4):
                paint.append(strip(line.geom.offset_curve(k * 1.25), 0.12))
    if paint:
        lc.layers.append(Layer("pitch_paint", 0.245, paint, COL["mark"], MARKING, detail=True))


def _parked_cars(parkings, lc: Landcover, marked, vertex_use, road, detail, rng, kind) -> None:
    shapely.prepare(road)
    bay_lines = []
    for poly in parkings:
        if not poly.intersects(detail):
            continue
        for part in polygons(poly):
            lines, cars = parking_lot(part, rng, lambda c: road.contains(Point(c)))
            bay_lines += lines
            lc.cars += cars
    if bay_lines:
        lc.layers.append(Layer("bays", 0.235, bay_lines, COL["mark"], MARKING, detail=True))
    clear = _junctions(marked, vertex_use).buffer(3)
    shapely.prepare(clear)
    for line, width, tags in marked:
        if tags["highway"] not in {"residential", "tertiary", "living_street", "secondary", "unclassified"} or width < 6.4:
            continue
        if kind == "fields" and tags["highway"] not in {"residential", "living_street"}:
            continue
        d = 5.0
        while d < line.length - 4:
            p = line.interpolate(d)
            if detail.contains(p) and not clear.contains(p):
                a = _heading(line, d)
                for side in (-1, 1):
                    if rng.random() < 0.34:
                        off = side * (width / 2 - 1.15)
                        lc.cars.append((p.x - math.sin(a) * off, p.y + math.cos(a) * off, a + (math.pi if side > 0 else 0)))
            d += 6.4
