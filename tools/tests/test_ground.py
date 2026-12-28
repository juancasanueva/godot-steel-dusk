import numpy as np
import pytest
from shapely.geometry import Point, box

from mapgen.mesh import MeshBuilder
from mapgen.terrain import Terrain, quadtree
from mapgen.ground import drape


def flat(h=5.0):
    return Terrain(np.full((41, 41), h), step=8.0, half=160.0)


def bumpy():
    xs = np.linspace(-160, 160, 41)
    x, y = np.meshgrid(xs, xs)
    return Terrain(6 * np.sin(x / 40) * np.cos(y / 50), step=8.0, half=160.0)


def test_terrain_interpolates_between_samples():
    grid = np.zeros((41, 41))
    grid[20, 21] = 8.0
    terrain = Terrain(grid, step=8.0, half=160.0)
    assert terrain.height([4.0], [0.0])[0] == pytest.approx(4.0)


def test_flat_ground_needs_one_leaf_and_hills_need_many():
    assert len(quadtree(flat(), (0, 0, 128, 128))) == 1
    assert len(quadtree(bumpy(), (0, 0, 128, 128))) > 16


def test_draped_polygon_keeps_its_area_and_sits_on_the_terrain():
    terrain = bumpy()
    mesh = MeshBuilder()
    shape = Point(60, 60).buffer(40)
    leaves = quadtree(terrain, (0, 0, 128, 128))
    drape(mesh, [shape], leaves, terrain, 0.1, (10, 20, 30, 0))
    pos, idx = mesh.positions(), mesh.indices()
    tri = pos[idx.reshape(-1, 3)]
    a, b = tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0]
    area = np.abs(a[:, 0] * b[:, 2] - a[:, 2] * b[:, 0]).sum() / 2
    assert area == pytest.approx(shape.area, rel=0.01)
    expected = terrain.height(pos[:, 0], -pos[:, 2]) + 0.1
    assert np.allclose(pos[:, 1], expected, atol=0.02)


def test_drape_faces_up_with_godot_clockwise_winding():
    mesh = MeshBuilder()
    drape(mesh, [box(10, 10, 20, 20)], [(0, 0, 128, 128)], flat(), 0.0, (0, 0, 0, 0))
    a, b, c = mesh.positions()[mesh.indices()[:3]]
    assert np.cross(b - a, c - a)[1] < 0
