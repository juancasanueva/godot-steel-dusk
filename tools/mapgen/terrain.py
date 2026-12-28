"""Smoothed ground surface on a regular grid. Rows run south to north, columns west to east."""

from __future__ import annotations

import numpy as np
import shapely
from scipy.ndimage import gaussian_filter
from shapely.geometry import box

LEAF_TOLERANCE = 0.025


class Terrain:
    def __init__(self, grid: np.ndarray, step: float, half: float, base: float = 0.0) -> None:
        self.base = base  # metres above sea level of height zero
        self.grid = np.asarray(grid, np.float64)
        self.step = step
        self.half = half

    def height(self, x, y) -> np.ndarray:
        gx = np.clip((np.asarray(x, np.float64) + self.half) / self.step, 0, self.grid.shape[1] - 1.0001)
        gy = np.clip((np.asarray(y, np.float64) + self.half) / self.step, 0, self.grid.shape[0] - 1.0001)
        ix, iy = gx.astype(int), gy.astype(int)
        fx, fy = gx - ix, gy - iy
        g = self.grid
        return (g[iy, ix] * (1 - fx) + g[iy, ix + 1] * fx) * (1 - fy) + \
               (g[iy + 1, ix] * (1 - fx) + g[iy + 1, ix + 1] * fx) * fy

    def normal(self, x, y) -> np.ndarray:
        """Unit normals in Godot space."""
        x, y = np.asarray(x, np.float64), np.asarray(y, np.float64)
        e = self.step * 0.5
        dx = (self.height(x + e, y) - self.height(x - e, y)) / (2 * e)
        dy = (self.height(x, y + e) - self.height(x, y - e)) / (2 * e)
        n = np.stack([-dx, np.ones_like(dx), dy], -1)
        return n / np.linalg.norm(n, axis=-1, keepdims=True)


def _planar(terrain: Terrain, cell, tolerance: float) -> bool:
    x0, y0, x1, y1 = cell
    n = int(round((x1 - x0) / terrain.step)) + 1
    xs, ys = np.linspace(x0, x1, n), np.linspace(y0, y1, n)
    gx, gy = np.meshgrid(xs, ys)
    h = terrain.height(gx, gy)
    u, v = (gx - x0) / (x1 - x0), (gy - y0) / (y1 - y0)
    a, b, c, d = h[0, 0], h[0, -1], h[-1, 0], h[-1, -1]
    if abs(a + d - b - c) / 4 > tolerance:
        return False
    fit = (a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v
    return float(np.abs(h - fit).max()) <= tolerance


def quadtree(terrain: Terrain, cell, tolerance: float = LEAF_TOLERANCE) -> list[tuple[float, float, float, float]]:
    """Split a square cell until every leaf is flat enough to hold untessellated polygons."""
    x0, y0, x1, y1 = cell
    if x1 - x0 <= terrain.step + 1e-6 or _planar(terrain, cell, tolerance):
        return [cell]
    mx, my = (x0 + x1) / 2, (y0 + y1) / 2
    return [leaf for sub in ((x0, y0, mx, my), (mx, y0, x1, my), (x0, my, mx, y1), (mx, my, x1, y1))
            for leaf in quadtree(terrain, sub, tolerance)]


def build_terrain(sample, to_lonlat, half: float, water, *, step: float = 8.0, smooth: float = 6.0):
    """Sample, smooth and level the ground. Returns (terrain, water_level or None).

    The ground under water is filled from its banks, so a bridge deck can follow the same surface.
    """
    n = int(round(2 * half / step)) + 1
    axis = np.linspace(-half, half, n)
    gx, gy = np.meshgrid(axis, axis)
    lon, lat = to_lonlat(gx, gy)
    raw = sample(lat, lon)
    level = None
    if not water.is_empty:
        shapely.prepare(water)
        wet = shapely.contains_xy(water.buffer(step), gx, gy)
        if wet.any():
            weight = gaussian_filter((~wet).astype(float), 14)
            filled = gaussian_filter(np.where(wet, 0, raw), 14) / np.maximum(weight, 1e-6)
            level = float(np.percentile(raw[wet], 25))
            raw = np.where(wet & (weight > 1e-4), filled, raw)
    grid = gaussian_filter(raw, smooth, mode="nearest")
    if level is not None:
        near = gaussian_filter(wet.astype(float), 3)
        bank = level + 2.6
        grid = np.where(grid < bank, bank, grid)
        grid = grid * (1 - np.clip(near * 1.2, 0, 1)) + np.clip(grid, bank, level + 4.5) * np.clip(near * 1.2, 0, 1)
        grid = gaussian_filter(grid, 2, mode="nearest")
    base = float(grid.min())
    return Terrain(grid - base, step, half, base), (None if level is None else level - base)


def cells(half: float, size: float):
    n = int(round(2 * half / size))
    for row in range(n):
        for col in range(n):
            x0, y0 = -half + col * size, -half + row * size
            yield (x0, y0, x0 + size, y0 + size)


def cell_box(cell):
    return box(*cell)
