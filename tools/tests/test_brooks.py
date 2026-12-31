"""Streams that OpenStreetMap knows as a line are drawn where a map asks for it. They are shallow: vehicles ford them."""

import numpy as np
from shapely.geometry import LineString, box

from mapgen import raster
from mapgen.landcover import build_landcover
from mapgen.osm import Feature, OsmData


def _land(brooks=None, **tags):
    lines = [Feature("w1", LineString([(-200, 0), (200, 0)]), {"waterway": "stream", "name": "Rodach", **tags}),
             Feature("w2", LineString([(-200, 60), (200, 60)]), {"waterway": "ditch"}),
             Feature("w3", LineString([(50, -200), (50, 200)]), {"highway": "secondary", "bridge": "yes"})]
    areas = [Feature("a1", box(-200, -10, -100, 10), {"natural": "water"})]
    data = OsmData(lines=lines, areas=areas)
    return build_landcover(data, 300, 200, "town", 1, *([] if brooks is None else [brooks]))


def _brook(lc):
    return next((layer for layer in lc.layers if layer.name == "brook"), None)


def test_maps_that_do_not_ask_for_brooks_have_none():
    assert _brook(_land()) is None


def test_a_brook_is_as_wide_as_the_map_says_and_goes_on_where_the_mapped_water_ends():
    lc = _land(5.0)
    shape = _brook(lc).shapes[0]
    assert abs(shape.intersection(box(0, -20, 1, 20)).area - 5.0) < 0.1
    assert not shape.intersects(box(-190, -20, -110, 20)), "the lake is drawn already"
    assert not shape.intersects(box(-200, 50, 200, 70)), "a ditch is no brook"
    assert not shape.intersects(lc.road.buffer(-0.1)), "the bridge is on top"


def test_streams_under_the_ground_stay_there():
    assert _brook(_land(5.0, tunnel="culvert")) is None


def test_vehicles_ford_a_brook():
    grid = raster.Raster(200, 200)
    with_brook, _ = raster.nav_costs(grid, _land(5.0), {})
    without, _ = raster.nav_costs(grid, _land(), {})
    assert np.array_equal(with_brook, without)


def test_the_small_map_shows_a_brook():
    grid = raster.Raster(200, 200)
    row, col = 100, 80  # On the brook, between the lake and the road.
    with_brook, without = (raster.minimap(grid, _land(b), [], None)[row, col].astype(int) for b in (5.0, 0.0))
    assert with_brook[2] > without[2] + 15
