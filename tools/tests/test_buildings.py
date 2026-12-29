import random

import numpy as np
import pytest
from faces import doubled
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


def triangles(mesh):
    return mesh.positions()[mesh.indices().reshape(-1, 3)]


def wall_area(mesh, z):
    """Square metres of wall that stand in the plane y = z (north) and face south."""
    t = triangles(mesh)
    normal = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]) / 2
    return -normal[(np.abs(t[:, :, 2] + z) < 0.01).all(1), 2].clip(max=0).sum()


def test_a_tower_and_its_base_share_one_wall():
    whole = {"building": "yes"}
    solids, _ = collect(
        (box(0, 0, 40, 20), whole),
        (box(0, 0, 40, 20), {"building:part": "yes", "height": "10", "roof:shape": "flat"}),
        (box(10, 0, 20, 10), {"building:part": "yes", "height": "30", "roof:shape": "flat"}),
    )
    mesh = build(solids)
    assert len(doubled(triangles(mesh))) == 0
    # Both have a parapet of 0.7 m and walls that reach 1.2 m into the ground.
    assert wall_area(mesh, 0) == pytest.approx(30 * 11.9 + 10 * 31.9, rel=1e-3)
    assert outward_error(mesh) == 0


def test_a_base_keeps_its_wall_below_a_tower_that_starts_higher():
    solids, _ = collect(
        (box(0, 0, 40, 20), {"building": "yes"}),
        (box(0, 0, 40, 20), {"building:part": "yes", "height": "10", "roof:shape": "flat"}),
        (box(10, 0, 20, 10), {"building:part": "yes", "height": "30", "min_height": "6", "roof:shape": "flat"}),
    )
    mesh = build(solids)
    assert len(doubled(triangles(mesh))) == 0
    assert wall_area(mesh, 0) == pytest.approx(30 * 11.9 + 10 * 31.9, rel=1e-3)


def test_a_gable_makes_room_for_a_tower_in_the_same_front():
    solids, _ = collect(
        (box(0, 0, 12, 40), {"building": "church"}),
        (box(0, 0, 12, 40), {"building:part": "yes", "height": "16", "roof:height": "6", "roof:shape": "gabled"}),
        (box(4, 0, 8, 4), {"building:part": "yes", "height": "30", "roof:shape": "flat"}),
    )
    mesh = build(solids)
    assert len(doubled(triangles(mesh))) == 0
    assert outward_error(mesh) == 0


def test_flat_roofs_of_one_height_do_not_overlap():
    solids, _ = collect(
        (box(0, 0, 40, 20), {"building": "yes"}),
        (box(0, 0, 25, 20), {"building:part": "yes", "height": "10", "roof:shape": "flat"}),
        (box(15, 0, 40, 20), {"building:part": "yes", "height": "10", "roof:shape": "flat"}),
    )
    assert len(solids) == 2
    assert len(doubled(triangles(build(solids)))) == 0


@pytest.mark.parametrize("shape", ["flat", "gabled", "hipped"])
def test_a_building_that_is_mapped_twice_is_built_once(shape):
    tags = {"building": "house", "building:levels": "3", "roof:shape": shape}
    solids, footprints = collect((box(0, 0, 24, 12), tags), (box(0, 0, 24, 12), tags))
    assert len(solids) == len(footprints) == 1


def test_a_building_inside_another_belongs_to_it():
    hall = (box(0, 0, 40, 40), {"building": "office", "height": "12", "roof:shape": "flat"})
    tower = (box(0, 0, 10, 10), {"building": "office", "height": "40", "roof:shape": "flat"})
    beside = (box(40, 0, 60, 40), {"building": "office", "height": "12", "roof:shape": "flat"})
    for order in ([hall, tower, beside], [tower, hall, beside]):
        solids, footprints = collect(*order)
        by_height = {(s.eave, s.poly.area): s.ident for s in solids}
        assert by_height[40, 100] == by_height[12, 1600] != by_height[12, 800]
        assert sorted(footprints) == [1, 2]


def test_roofs_in_a_row_do_not_overlap():
    tags = {"building": "terrace", "building:levels": "2", "roof:shape": "gabled", "roof:height": "3"}
    solids, _ = collect(*[(box(x, 0, x + 8, 10), tags) for x in (0, 8, 16)])
    mesh = build(solids)
    assert len(doubled(triangles(mesh))) == 0
    x = mesh.positions()[:, 0]
    assert x.min() < -0.1 and x.max() > 24.1, "the free ends of the row keep their overhang"


def test_two_buildings_that_share_a_part_are_one():
    part = {"building:part": "yes", "height": "20", "roof:shape": "gabled", "roof:height": "4"}
    solids, footprints = collect(
        (box(0, 0, 30, 20), {"building": "church"}),
        (Polygon([(18, 0), (70, 0), (70, 20), (18, 20)]), {"building": "church"}),
        (box(0, 0, 18.5, 20), part), (box(18, 0, 30, 20), part), (box(30, 0, 70, 20), part),
    )
    assert len(solids) == 3 and len(footprints) == 1


def test_walls_that_cross_at_a_small_angle_are_cut_where_they_touch():
    solids, _ = collect(
        (box(0, -1, 40, 20), {"building": "yes"}),
        (Polygon([(0, 0.2), (40, -0.2), (40, 20), (0, 20)]), {"building:part": "yes", "height": "10", "roof:shape": "flat"}),
        (box(5, 0, 35, 10), {"building:part": "yes", "height": "20", "roof:shape": "flat"}),
    )
    mesh = build(solids)
    assert len(doubled(triangles(mesh))) == 0
    assert outward_error(mesh) == 0


def test_a_roof_inside_a_roof_does_not_lie_in_its_plane():
    roof = {"building:part": "yes", "height": "24", "roof:height": "6", "roof:shape": "gabled"}
    solids, _ = collect((box(0, 0, 12, 40), {"building": "church"}), (box(0, 0, 12, 30), roof), (box(0, 15, 12, 40), roof))
    assert len(solids) == 2
    assert len(doubled(triangles(build(solids)))) == 0
