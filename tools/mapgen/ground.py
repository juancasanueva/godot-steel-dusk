"""Everything painted on the ground: land cover, paving, roads, kerbs, markings, pitches and water."""

from __future__ import annotations

import mapbox_earcut as earcut
import numpy as np
import shapely
from shapely.geometry import Polygon, box

from .mesh import MeshBuilder
from .osm import polygons
from .terrain import Terrain


def triangulate(poly: Polygon) -> tuple[np.ndarray, np.ndarray]:
    """Return (points[n, 2], triangle indices), counter-clockwise."""
    poly = shapely.orient_polygons(poly)
    rings = [np.asarray(poly.exterior.coords)[:-1, :2]] + [np.asarray(r.coords)[:-1, :2] for r in poly.interiors]
    points = np.concatenate(rings)
    ends = np.cumsum([len(r) for r in rings]).astype(np.uint32)
    idx = earcut.triangulate_float64(points, ends).astype(np.int32)
    if len(idx):
        t = points[idx.reshape(-1, 3)]
        cross = (t[:, 1, 0] - t[:, 0, 0]) * (t[:, 2, 1] - t[:, 0, 1]) - (t[:, 1, 1] - t[:, 0, 1]) * (t[:, 2, 0] - t[:, 0, 0])
        tris = idx.reshape(-1, 3)[np.abs(cross) > 1e-5]
        cross = cross[np.abs(cross) > 1e-5]
        tris[cross < 0] = tris[cross < 0][:, [0, 2, 1]]
        idx = tris.ravel()
    return points, idx


def drape(mesh: MeshBuilder, shapes, leaves, terrain: Terrain, offset: float, c0, c1=(0, 0, 0, 0), height=None) -> None:
    """Lay polygons over the terrain. Shapes are cut along the leaves so every triangle hugs the ground."""
    shapes = [p for s in shapes for p in polygons(s)]
    if not shapes:
        return
    boxes = shapely.box(*np.asarray(leaves, np.float64).T)
    geoms = np.asarray(shapes, object)
    tree = shapely.STRtree(boxes)
    gi, bi = tree.query(geoms, predicate="intersects")
    if len(gi) == 0:
        return
    inside = shapely.contains_properly(boxes[bi], geoms[gi])
    pieces = np.empty(len(gi), object)
    pieces[inside] = geoms[gi[inside]]
    cut = ~inside
    if cut.any():
        pieces[cut] = shapely.intersection(geoms[gi[cut]], boxes[bi[cut]])
    for piece in pieces:
        for poly in polygons(piece):
            if poly.area < 0.004:
                continue
            pts, idx = triangulate(poly)
            if len(idx) == 0:
                continue
            h = terrain.height(pts[:, 0], pts[:, 1]) if height is None else np.full(len(pts), height)
            pos = np.stack([pts[:, 0], h + offset, -pts[:, 1]], -1)
            nrm = terrain.normal(pts[:, 0], pts[:, 1]) if height is None else (0, 1, 0)
            mesh.add(pos, nrm, (0, 0), c0, c1, idx.reshape(-1, 3)[:, ::-1])


def quay_walls(mesh: MeshBuilder, water, cell, terrain: Terrain, level: float, c0, c1=(0, 0, 0, 0)) -> None:
    """Vertical banks from the ground down to just below the water surface."""
    edge = water.boundary.intersection(box(*cell))
    for line in getattr(edge, "geoms", [edge]):
        if line.geom_type != "LineString" or line.length < 0.05:
            continue
        pts = np.asarray(shapely.segmentize(line, 16.0).coords)[:, :2]
        top = terrain.height(pts[:, 0], pts[:, 1])
        for i in range(len(pts) - 1):
            a, b = pts[i], pts[i + 1]
            d = b - a
            length = float(np.hypot(*d))
            if length < 0.01:
                continue
            n = (d[1] / length, 0.0, d[0] / length)
            mid = (a + b) / 2 + np.array([n[0], -n[2]]) * 0.05
            if not water.contains(shapely.Point(mid)):
                a, b, n = b, a, (-n[0], 0.0, -n[2])
                ta, tb = top[i + 1], top[i]
            else:
                ta, tb = top[i], top[i + 1]
            low = level - 1.0
            mesh.quad((a[0], low, -a[1]), (b[0], low, -b[1]), (b[0], tb + 0.02, -b[1]), (a[0], ta + 0.02, -a[1]),
                      n, (0, 0), c0, c1)
