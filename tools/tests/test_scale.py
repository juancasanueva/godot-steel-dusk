"""Cities are enlarged on the way into the map file: more on the ground than in height, so streets open up."""
import json
import random
import struct

import numpy as np
import pytest
from shapely.geometry import box

from mapgen import build, buildings, props
from mapgen.mesh import MeshBuilder
from mapgen.osm import Feature, OsmData
from mapgen.terrain import Terrain

FLAT = Terrain(np.zeros((41, 41)), 8.0, 160.0)


def house(ground, height):
    data = OsmData(areas=[Feature("way/1", box(0, 0, 34, 12), {"building": "apartments", "height": "12", "roof:shape": "flat"})])
    solids, _ = buildings.collect(data, FLAT, "berlin", 160, 160, [], 1)
    mesh = MeshBuilder()
    buildings.Extruder(solids, FLAT, height / ground).build(0, mesh, random.Random(1))
    return mesh.arrays(ground, height)


def test_towns_and_cities_are_enlarged_and_more_on_the_ground_than_in_height():
    ground, height = build.scale_of("city")
    assert ground > height > 1
    assert build.scale_of("town")[0] > ground > build.scale_of("town")[1] > 1.0
    assert build.scale_of("fields") == (1.0, 1.0)


def test_buildings_grow_by_the_two_factors():
    plain, grown = house(1.0, 1.0), house(1.4, 1.2)
    size = lambda a: np.ptp(a["pos"], axis=0)  # noqa: E731
    assert size(grown) == pytest.approx(size(plain) * [1.4, 1.2, 1.4], abs=0.05)


def test_windows_keep_their_shape():
    def shape(a, ground, height):
        wall = np.abs(a["nrm"][:, 2]) > 0.9
        bays, storeys = np.ptp(a["uv"][wall], axis=0)
        return (34 * ground / bays) / (np.ptp(a["pos"][wall][:, 1]) / storeys)

    assert shape(house(1.4, 1.2), 1.4, 1.2) == pytest.approx(shape(house(1.0, 1.0), 1.0, 1.0), rel=0.06)


def test_slopes_keep_true_normals_when_height_grows_less():
    mesh = MeshBuilder()
    n = np.array([1.0, 1.0, 0.0]) / np.sqrt(2)
    mesh.add([(0, 1, 0), (1, 0, 0), (0, 1, 1)], n, (0, 0), (0, 0, 0, 0), (0, 0, 0, 0), [0, 1, 2])
    a = mesh.arrays(1.4, 1.2)
    edge = a["pos"][1] - a["pos"][0]
    assert float(edge @ a["nrm"][0]) == pytest.approx(0, abs=0.02)
    assert np.linalg.norm(a["nrm"][0]) == pytest.approx(1, abs=0.02)


def test_props_spread_with_the_streets_but_only_grow_as_much_as_the_buildings():
    scatter = props.Scatter()
    scatter.add("lamp", 10, -20, 1.0, 0.0)
    row = scatter.transforms("lamp", FLAT, 1.4, 1.2)[0]
    assert (row[3], row[11]) == pytest.approx((14, 28))
    assert (row[0], row[5], row[10]) == pytest.approx((1.2, 1.2, 1.2))


@pytest.mark.parametrize("path", sorted(build.OUT.glob("*.map")), ids=lambda p: p.stem)
def test_shipped_maps_use_the_current_scale(path):
    raw = path.open("rb").read(1 << 22)
    meta = json.loads(raw[8:8 + struct.unpack("<I", raw[4:8])[0]])
    assert tuple(meta["scale"]) == build.scale_of(meta["kind"])
    assert meta["nav_cell"] == pytest.approx(2 * meta["play"] / meta["nav_size"])
    for at in [*meta["objectives"], *({"x": x, "z": z} for x, z in meta["spawns"].values())]:
        assert max(abs(at["x"]), abs(at["z"])) < meta["play"] - 20
