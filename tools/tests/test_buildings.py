import random

import numpy as np
import pytest
from shapely.geometry import Polygon, box

from mapgen import buildings as b
from mapgen.mesh import MeshBuilder
from mapgen.osm import Feature, OsmData
from mapgen.terrain import Terrain

FLAT = Terrain(np.zeros((41, 41)), 8.0, 160.0)


def collect(*areas):
    data = OsmData(areas=[Feature(f"way/{i}", g, t) for i, (g, t) in enumerate(areas)])
    return b.collect(data, FLAT, "berlin", 160, 160, [], 1)


def build(solids):
    mesh = MeshBuilder()
    extruder = b.Extruder(solids, FLAT)
    for i in range(len(solids)):
        extruder.build(i, mesh, random.Random(1))
    return mesh


def outward_error(mesh):
    """Godot front faces are clockwise, so the geometric normal must oppose the stored one."""
    a = mesh.arrays()
    t = a["pos"][a["idx"].reshape(-1, 3)]
    geo = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0])
    size = np.linalg.norm(geo, axis=1)
    dot = (geo * a["nrm"][a["idx"].reshape(-1, 3)[:, 0]]).sum(1)[size > 1e-3] / size[size > 1e-3]
    return (dot > 0.05).mean()


def test_height_tag_includes_the_roof_and_levels_do_not():
    solids, _ = collect((box(0, 0, 10, 8), {"building": "house", "height": "9", "roof:shape": "gabled", "roof:height": "3"}))
    assert solids[0].eave == pytest.approx(6)
    solids, _ = collect((box(0, 0, 10, 8), {"building": "house", "building:levels": "2", "roof:shape": "gabled", "roof:height": "3"}))
    assert solids[0].eave == pytest.approx(2 * b.FLOOR + 0.6)


def test_parts_replace_an_outline_they_cover():
    solids, footprints = collect(
        (box(0, 0, 20, 20), {"building": "yes", "building:levels": "3"}),
        (box(0, 0, 20, 10), {"building:part": "yes", "height": "10", "roof:shape": "flat"}),
        (box(0, 10, 20, 20), {"building:part": "yes", "height": "30", "roof:shape": "flat"}),
    )
    assert sorted(s.eave for s in solids) == [10, 30]
    assert len(footprints) == 1 and {s.ident for s in solids} == {1}


@pytest.mark.parametrize("shape", ["flat", "gabled", "hipped", "pyramidal", "dome", "onion", "mansard"])
@pytest.mark.parametrize("poly", [box(0, 0, 24, 12), Polygon([(0, 0), (30, 0), (30, 12), (12, 12), (12, 30), (0, 30)])])
def test_every_roof_closes_the_building_and_faces_outward(shape, poly):
    solids, _ = collect((poly, {"building": "house", "building:levels": "3", "roof:shape": shape}))
    mesh = build(solids)
    assert mesh.positions()[:, 1].max() > solids[0].eave - 0.01
    assert outward_error(mesh) == 0


def test_shared_walls_between_equal_neighbours_are_dropped():
    tags = {"building": "apartments", "height": "12", "roof:shape": "flat"}
    alone = build(collect((box(0, 0, 10, 10), tags))[0]).count
    row = build(collect((box(0, 0, 10, 10), tags), (box(10, 0, 20, 10), tags))[0]).count
    assert row < alone * 2
