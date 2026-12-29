"""Pick the named places: labels, street names, capture points and deployment zones."""

from __future__ import annotations

import math

import numpy as np
import shapely
from scipy.ndimage import distance_transform_edt

from .landcover import _heading
from .osm import OsmData, polygons
from .raster import COST, Raster

IDEAL = [(0, 0), (-330, 340), (330, -340), (-330, -340), (330, 340)]


def _category(t: dict[str, str]) -> tuple[str, float] | None:
    am, sh, le, to, hi, rw = (t.get(k) for k in ("amenity", "shop", "leisure", "tourism", "historic", "railway"))
    if t.get("building") in {"cathedral", "church"} or am == "place_of_worship":
        return "worship", 3.0
    if to in {"museum", "gallery", "attraction", "viewpoint", "theme_park"} or am in {"theatre", "cinema", "arts_centre", "concert_hall"}:
        return "culture", 3.4
    if rw in {"station", "halt"} or am == "bus_station":
        return "transit", 3.2
    if am in {"townhall", "courthouse", "police", "fire_station", "university", "library", "school", "embassy"} or t.get("office") == "government":
        return "civic", 2.4
    if hi in {"monument", "memorial", "castle", "ruins", "building", "tower"}:
        return "culture", 2.0 if hi in {"castle", "monument"} else 0.8
    if t.get("place") in {"square"}:
        return "civic", 2.6
    if t.get("place") in {"village", "hamlet", "isolated_dwelling", "locality", "suburb", "neighbourhood", "farm"}:
        return "home", 2.6 if t["place"] in {"village", "hamlet"} else 1.4
    if le in {"park", "stadium", "sports_centre", "garden", "marina"}:
        return "park", 2.2
    if am in {"hospital", "clinic", "pharmacy", "doctors"}:
        return "health", 2.6 if am == "hospital" else 0.6
    if to in {"hotel", "hostel"}:
        return "home", 1.4
    if am in {"restaurant", "cafe", "fast_food", "bar", "pub", "biergarten"}:
        return "food", 0.7
    if am == "fuel":
        return "transit", 1.0
    if sh in {"mall", "department_store", "supermarket"}:
        return "shop", 2.2
    if sh:
        return "shop", 0.4
    if t.get("man_made") in {"tower", "bridge", "lighthouse"}:
        return "culture", 2.4
    return None


def places(osm: OsmData, reach: float) -> list[dict]:
    """Named places inside the square of the given half size, most important first."""
    found: dict[str, dict] = {}
    for feature in (*osm.areas, *osm.points):
        t = feature.tags
        name = t.get("name")
        hit = _category(t) if name else None
        if hit is None or len(name) > 38:
            continue
        p = feature.geom.representative_point()
        if abs(p.x) > reach or abs(p.y) > reach:
            continue
        category, score = hit
        score += 2.0 * ("wikidata" in t) + 1.0 * ("wikipedia" in t)
        if feature.geom.geom_type != "Point":
            score += min(math.sqrt(feature.geom.area) / 60, 2.0)
        if name not in found or found[name]["score"] < score:
            found[name] = {"name": name, "kind": category, "x": p.x, "y": p.y, "score": score}
    return sorted(found.values(), key=lambda p: (-p["score"], p["name"]))


def spread(candidates: list[dict], gap: float, limit: int) -> list[dict]:
    chosen: list[dict] = []
    for c in candidates:
        if all(math.hypot(c["x"] - o["x"], c["y"] - o["y"]) > gap for o in chosen):
            chosen.append(c)
            if len(chosen) == limit:
                break
    return chosen


class Room:
    """Finds open, reachable ground on the navigation grid."""

    def __init__(self, raster: Raster, cost: np.ndarray) -> None:
        self.raster, self.cost = raster, cost
        self.room = distance_transform_edt(cost > 0) * raster.cell
        rows, cols = np.mgrid[0:raster.size, 0:raster.size]
        self.x = -raster.half + (cols + 0.5) * raster.cell
        self.y = raster.half - (rows + 0.5) * raster.cell

    def near(self, x: float, y: float, radius: float, want: float) -> tuple[float, float]:
        d = np.hypot(self.x - x, self.y - y)
        score = np.minimum(self.room, want) * 6 - d * 0.55 + (self.cost <= COST["walk"] + 4) * 12
        score[(d > radius) | (self.cost == 0)] = -1e9
        k = int(score.argmax())
        if score.flat[k] <= -1e8:
            return self.near(x, y, radius * 2, want)
        return float(self.x.flat[k]), float(self.y.flat[k])


def objectives(named: list[dict], room: Room, wanted: list, elevation, scale: float = 1.0) -> list[dict]:
    """Five capture points: the configured landmarks, or the best named places near an even spread.

    `scale` is how much the finished map is enlarged. Distances here are what they are in the game.
    """
    if wanted:
        index = {p["name"]: p for p in named}
        picks = [index[w] if isinstance(w, str) else w for w in wanted]
        out = []
        for letter, p in zip("ABCDE", sorted(picks, key=lambda p: p["x"])):
            x, y = room.near(p["x"], p["y"], 120 / scale, 22 / scale)
            out.append({"id": letter, "name": p["name"], "kind": p["kind"], "x": x, "y": y})
        return out
    out: list[dict] = []
    for letter, (ix, iy) in zip("CABED", (np.array(IDEAL) / scale).tolist()):
        def fit(p):
            return p["score"] * 45 - math.hypot(p["x"] - ix, p["y"] - iy)

        pool = [p for p in named if math.hypot(p["x"] - ix, p["y"] - iy) < 230 / scale and p["score"] >= 1.2
                and all(math.hypot(p["x"] - o["x"], p["y"] - o["y"]) > 260 / scale and p["name"] != o["name"] for o in out)]
        best = max(pool, key=fit) if pool else {"name": f"Hill {elevation(ix, iy):.0f}", "x": ix, "y": iy, "kind": "park"}
        x, y = room.near(best["x"], best["y"], 110 / scale, 22 / scale)
        out.append({"id": letter, "name": best["name"], "kind": best["kind"], "x": x, "y": y})
    return sorted(out, key=lambda o: o["id"])


def street_names(lc_lines, osm: OsmData, play: float) -> list[dict]:
    out: list[dict] = []
    placed: dict[str, list[tuple[float, float]]] = {}
    roads = [f for f in osm.lines if f.tags.get("name") and f.tags.get("highway") in
             {"primary", "secondary", "tertiary", "residential", "trunk", "unclassified", "living_street"}]
    for road in sorted(roads, key=lambda f: -f.geom.length):
        name = road.tags["name"].upper()
        size = 5.0 if road.tags["highway"] in {"primary", "secondary", "trunk"} else 3.6
        need = len(name) * size * 0.62
        d = need / 2 + 6
        while d < road.geom.length - need / 2 - 6:
            a, b = road.geom.interpolate(d - need / 2), road.geom.interpolate(d + need / 2)
            m = road.geom.interpolate(d)
            straight = math.hypot(a.x - b.x, a.y - b.y) > need * 0.995
            near = any(math.hypot(m.x - x, m.y - y) < 330 for x, y in placed.get(name, []))
            if straight and not near and max(abs(m.x), abs(m.y)) < play:
                heading = _heading(road.geom, d)
                if math.cos(heading) < 0:
                    heading += math.pi
                out.append({"name": name, "x": m.x, "y": m.y, "heading": heading, "size": size})
                placed.setdefault(name, []).append((m.x, m.y))
            d += 25
    return out[:90]


def pitch_masts(lc, play: float) -> np.ndarray:
    """Floodlight positions around grass pitches."""
    out = []
    for layer in lc.layers:
        if layer.name != "pitch" or layer.colour != (92, 146, 62):
            continue
        for shape in layer.shapes:
            for poly in polygons(shape):
                if poly.area < 2500 or max(abs(poly.centroid.x), abs(poly.centroid.y)) > play:
                    continue
                c = np.asarray(shapely.minimum_rotated_rectangle(poly.buffer(3)).exterior.coords)[:4, :2]
                if np.hypot(*(c[1] - c[0])) < np.hypot(*(c[2] - c[1])):
                    c = np.roll(c, -1, axis=0)
                for t in (0.08, 0.5, 0.92):
                    out += [c[0] + (c[1] - c[0]) * t, c[3] + (c[2] - c[3]) * t]
    return np.asarray(out, np.float64).reshape(-1, 2)
