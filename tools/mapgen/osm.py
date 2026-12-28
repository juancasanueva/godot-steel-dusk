"""Turn raw Overpass elements into projected points, lines and areas."""

from __future__ import annotations

import re
from collections.abc import Callable
from dataclasses import dataclass, field

import shapely
from PIL import ImageColor
from shapely.geometry import LineString, MultiPolygon, Point, Polygon
from shapely.ops import polygonize

AREA_KEYS = {"building", "building:part", "landuse", "leisure", "water", "amenity", "tourism", "place", "shop",
             "historic", "office", "public_transport"}
AREA_NATURAL = {"water", "wood", "scrub", "grassland", "heath", "sand", "beach", "wetland", "bare_rock"}
LINE_LEISURE = {"track", "slipway"}


@dataclass(slots=True)
class Feature:
    id: str
    geom: object
    tags: dict[str, str]


@dataclass(slots=True)
class OsmData:
    points: list[Feature] = field(default_factory=list)
    lines: list[Feature] = field(default_factory=list)
    areas: list[Feature] = field(default_factory=list)


def parse_metres(raw: str | None) -> float | None:
    if not raw:
        return None
    match = re.match(r"\s*(-?\d+(?:[.,]\d+)?)\s*(ft|')?", raw)
    if not match:
        return None
    value = float(match.group(1).replace(",", "."))
    return value * 0.3048 if match.group(2) else value


def parse_colour(raw: str | None) -> tuple[int, int, int] | None:
    if not raw:
        return None
    try:
        return ImageColor.getrgb(raw.strip().replace("_", "").lower())[:3]
    except ValueError:
        return None


def is_area(tags: dict[str, str]) -> bool:
    if tags.get("area") == "yes":
        return True
    if tags.get("area") == "no" or "highway" in tags or "railway" in tags or "barrier" in tags:
        return False
    if tags.get("natural") in AREA_NATURAL or tags.get("waterway") in {"riverbank", "dock"}:
        return True
    if tags.get("leisure") in LINE_LEISURE:
        return False
    return any(key in tags for key in AREA_KEYS) or tags.get("man_made") in {"tower", "chimney", "storage_tank", "bridge"}


def _polygons(geom) -> list[Polygon]:
    if geom.is_empty:
        return []
    if isinstance(geom, Polygon):
        return [geom]
    return [g for g in getattr(geom, "geoms", []) if isinstance(g, Polygon) and g.area > 0]


def polygons(geom) -> list[Polygon]:
    """Every polygon inside any geometry, ignoring points and lines."""
    if geom is None or geom.is_empty:
        return []
    if geom.geom_type == "GeometryCollection":
        return [p for g in geom.geoms for p in polygons(g)]
    return _polygons(geom)


def _assemble(members: list[dict], project: Callable) -> object:
    rings: dict[str, list[LineString]] = {"outer": [], "inner": []}
    for member in members:
        points = [project(p["lon"], p["lat"]) for p in member.get("geometry") or [] if p]
        if member["type"] == "way" and len(points) >= 2:
            rings["inner" if member.get("role") == "inner" else "outer"].append(LineString(points))
    outer = shapely.union_all(list(polygonize(shapely.node(shapely.union_all(rings["outer"])))) if rings["outer"] else [])
    if rings["inner"]:
        outer = outer.difference(shapely.union_all(list(polygonize(shapely.union_all(rings["inner"])))))
    return outer


def parse(elements: list[dict], project: Callable[[float, float], tuple[float, float]]) -> OsmData:
    data = OsmData()
    for element in elements:
        tags = element.get("tags")
        if not tags:
            continue
        ident = f"{element['type']}/{element['id']}"
        if element["type"] == "node":
            data.points.append(Feature(ident, Point(project(element["lon"], element["lat"])), tags))
        elif element["type"] == "way":
            points = [project(p["lon"], p["lat"]) for p in element.get("geometry") or [] if p]
            if len(points) >= 4 and points[0] == points[-1] and is_area(tags):
                geom = shapely.make_valid(Polygon(points))
                parts = polygons(geom)
                if parts:
                    data.areas.append(Feature(ident, parts[0] if len(parts) == 1 else MultiPolygon(parts), tags))
            elif len(points) >= 2:
                data.lines.append(Feature(ident, LineString(points), tags))
        elif tags.get("type") == "multipolygon" or "building" in tags:
            geom = _assemble(element.get("members", []), project)
            if not geom.is_empty:
                data.areas.append(Feature(ident, geom, tags))
    return data
