import numpy as np
import pytest
from shapely.geometry import Polygon, box

from mapgen.landcover import Landcover
from mapgen.raster import Raster, light_map, nav_costs


def world(**kw):
    lc = Landcover()
    lc.water, lc.road, lc.walk, lc.green = Polygon(), Polygon(), Polygon(), Polygon()
    for key, value in kw.items():
        setattr(lc, key, value)
    return lc


def at(raster, grid, x, y):
    px, py = raster.pixel(x, y)
    return grid[int(py), int(px)]


def test_north_is_the_first_row():
    raster = Raster(48, 32)
    grid = raster.fill([box(-48, 30, 48, 48)])
    assert grid[0].all() and not grid[-1].any()


def test_buildings_block_and_carry_their_id():
    raster = Raster(48, 32)
    cost, ids = nav_costs(raster, world(), {7: box(-10, -10, 10, 10)})
    assert at(raster, cost, 0, 0) == 0 and at(raster, ids, 0, 0) == 7
    assert at(raster, cost, 30, 30) > 0 and at(raster, ids, 30, 30) == 0


def test_water_blocks_except_under_a_bridge():
    raster = Raster(48, 32)
    lc = world(water=box(-48, -12, 48, 12), road=box(-6, -48, 6, 48))
    cost, _ = nav_costs(raster, lc, {})
    assert at(raster, cost, 30, 0) == 0
    assert at(raster, cost, 0, 0) > 0
    assert at(raster, cost, 0, 0) <= at(raster, cost, 30, 40)


def test_unreachable_pockets_are_closed():
    raster = Raster(48, 32)
    ring = box(-20, -20, 20, 20).difference(box(-10, -10, 10, 10))
    cost, _ = nav_costs(raster, world(), {1: ring})
    assert at(raster, cost, 0, 0) == 0


def test_walls_stop_lamp_light():
    raster = Raster(64, 128)
    lamps = np.array([[0.0, 0.0]])
    light = light_map(raster, lamps, [box(4, -10, 6, 10)])
    assert at(raster, light, -9, 0)[0] > 4 * max(1, int(at(raster, light, 9, 0)[0]))


def test_lamps_at_the_rim_light_the_part_that_is_on_the_map():
    raster = Raster(64, 128)
    middle = light_map(raster, np.array([[0.0, 0.0]]), [])
    rim = light_map(raster, np.array([[63.0, 0.0], [-64.0, 64.0]]), [])
    assert at(raster, rim, 58, 0)[0] == pytest.approx(int(at(raster, middle, -5, 0)[0]), abs=3)
    assert at(raster, rim, -61, 61)[0] > 0
