"""Rasterised views of the vector map: masks, navigation costs, light and minimap."""

from __future__ import annotations

import math

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_dilation, distance_transform_edt, gaussian_filter, label

from .osm import polygons

BLOCKED = 0
COST = {"open": 12, "road": 8, "walk": 9, "green": 12, "crop": 11, "forest": 26, "rail": 16, "bridge": 8}


class Raster:
    """Row 0 is the north edge, matching Godot's +z = south."""

    def __init__(self, half: float, size: int) -> None:
        self.half, self.size, self.cell = half, size, 2 * half / size

    def pixel(self, x, y):
        return (np.asarray(x) + self.half) / self.cell, (self.half - np.asarray(y)) / self.cell

    def fill(self, shapes, value=1, dtype=np.uint8, image: Image.Image | None = None) -> np.ndarray:
        image = image or Image.new("I" if dtype != np.uint8 else "L", (self.size, self.size))
        draw = ImageDraw.Draw(image)
        for i, shape in enumerate(shapes):
            v = value[i] if isinstance(value, (list, np.ndarray)) else value
            for poly in polygons(shape):
                if not poly.interiors:
                    self._ring(draw, poly.exterior, int(v))
                    continue
                hole = Image.new("1", image.size)
                pen = ImageDraw.Draw(hole)
                self._ring(pen, poly.exterior, 1)
                for ring in poly.interiors:
                    self._ring(pen, ring, 0)
                image.paste(int(v), mask=hole)
        return np.asarray(image).astype(dtype)

    def _ring(self, draw, ring, value) -> None:
        pts = np.asarray(ring.coords)[:, :2]
        px, py = self.pixel(pts[:, 0], pts[:, 1])
        draw.polygon(list(zip((px - 0.5).tolist(), (py - 0.5).tolist())), fill=value)


def nav_costs(raster: Raster, lc, footprints: dict, clearance: float = 1.7, roomy: float = 4.0):
    """Return (costs u8, building ids u16). Cost 0 is impassable. Only the largest connected region is kept."""
    fine = Raster(raster.half, raster.size * 2)

    def coverage(shapes):
        return fine.fill(shapes)[::2, ::2].astype(bool) | fine.fill(shapes)[1::2, 1::2].astype(bool)

    cost = np.full((raster.size, raster.size), COST["open"], np.uint8)
    cost[coverage([g for g, _, _ in lc.crops])] = COST["crop"]
    if lc.green is not None:
        cost[coverage([lc.green])] = COST["green"]
    if lc.forest is not None:
        cost[coverage([lc.forest])] = COST["forest"]
    if lc.rails is not None:
        cost[coverage([lc.rails])] = COST["rail"]
    cost[coverage([lc.walk])] = COST["walk"]
    road = raster.fill([lc.road]).astype(bool)
    cost[road] = COST["road"]
    wet = coverage([lc.water.buffer(1.0)]) & ~raster.fill([lc.road.buffer(-0.6)]).astype(bool)
    solid = fine.fill(list(footprints.values())).astype(bool)
    reach = int(math.ceil(clearance / fine.cell))
    yy, xx = np.mgrid[-reach:reach + 1, -reach:reach + 1]
    solid = binary_dilation(solid, (xx**2 + yy**2) * fine.cell**2 <= clearance**2)
    blocked = solid.reshape(raster.size, 2, raster.size, 2).mean((1, 3)) > 0.3
    cost[blocked | wet] = BLOCKED
    # Prefer the middle of open space so vehicles do not scrape along facades.
    room = distance_transform_edt(cost > 0) * raster.cell
    cost = np.where((cost > 0) & (room < roomy), np.minimum(cost + 4, 60), cost).astype(np.uint8)
    regions, _ = label(cost > 0)
    if regions.max():
        main = np.bincount(regions[regions > 0]).argmax()
        cost[regions != main] = BLOCKED
    ids = raster.fill(list(footprints.values()), np.array(list(footprints)), np.int32).astype(np.uint16)
    return cost, ids


def light_map(raster: Raster, lamps: np.ndarray, solid_shapes, radius: float = 19.0) -> np.ndarray:
    """RG bytes: warm lamp light with building shadows, and ambient occlusion near walls."""
    solid = raster.fill(solid_shapes).astype(bool)
    r = int(math.ceil(radius / raster.cell))
    # A margin as wide as a lamp reaches, so that lamps at the rim light the part that is on the map.
    walls = np.pad(solid, r)
    light = np.zeros(walls.shape, np.float32)
    yy, xx = np.mgrid[-r:r + 1, -r:r + 1]
    dist = np.hypot(xx, yy) * raster.cell
    blob = np.clip(1 - (dist / radius) ** 2, 0, 1) ** 2 * (1 / (1 + (dist / 6.0) ** 2)) * 1.15
    steps = np.linspace(0.15, 0.92, 6)
    px, py = raster.pixel(lamps[:, 0], lamps[:, 1])
    for cx, cy in zip(px.astype(int), py.astype(int)):
        if not (0 <= cx < raster.size and 0 <= cy < raster.size):
            continue
        around = slice(cy, cy + 2 * r + 1), slice(cx, cx + 2 * r + 1)
        window = walls[around]
        patch = blob
        if window.any() and raster.cell < 1.5:
            clear = np.ones_like(blob, bool)
            for t in steps:
                clear &= ~window[(yy * t).astype(int) + r, (xx * t).astype(int) + r]
            patch = blob * clear
        area = light[around]
        area += patch * np.clip(1.35 - area, 0.15, 1)
    light = gaussian_filter(light[r:-r, r:-r], 0.8 / raster.cell)
    shade = gaussian_filter(solid.astype(np.float32), 2.6 / raster.cell)
    ao = np.clip(1 - shade * 1.15, 0.35, 1)
    out = np.zeros((raster.size, raster.size, 3), np.uint8)
    out[..., 0] = np.clip(light / 1.5, 0, 1) * 255
    out[..., 1] = ao * 255
    return out


def minimap(raster: Raster, lc, solids, lamps_light: np.ndarray | None) -> np.ndarray:
    scale = 2
    big = Raster(raster.half, raster.size * scale)
    image = np.full((big.size, big.size, 3), (104, 88, 100), np.float32)

    def paint(shapes, colour):
        image[big.fill([s for s in shapes if s is not None and not s.is_empty]).astype(bool)] = colour

    for layer in lc.layers:
        if layer.name in {"garden", "crop", "meadow", "park", "grass", "scrub", "forest", "sand", "soil", "pitch", "yard"}:
            paint(layer.shapes, tuple(c * 0.62 + p for c, p in zip(layer.colour, (18, 10, 34))))
    paint([lc.walk], (126, 108, 124))
    paint([lc.road], (176, 142, 140))
    paint([lc.water, *(s for layer in lc.layers if layer.name == "brook" for s in layer.shapes)], (58, 92, 142))
    paint([lc.road.intersection(lc.water)] if not lc.water.is_empty else [], (196, 166, 156))
    paint([s.poly for s in solids], (70, 56, 82))
    if lamps_light is not None:
        glow = np.asarray(Image.fromarray(lamps_light[..., 0]).resize((big.size, big.size), Image.BILINEAR), np.float32) / 255
        image += glow[..., None] * np.array([70, 40, 0], np.float32)
    small = np.clip(image, 0, 255).astype(np.uint8)
    return np.asarray(Image.fromarray(small).resize((raster.size, raster.size), Image.LANCZOS))
