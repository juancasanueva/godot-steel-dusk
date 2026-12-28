import random

import pytest
from shapely.geometry import LineString, box

from mapgen import landcover as lc


def test_road_width_prefers_tagged_width_then_lanes_then_class():
    assert lc.road_width({"highway": "residential", "width": "9"}) == 9
    assert lc.road_width({"highway": "primary", "lanes": "3"}) == pytest.approx(3 * 3.25 + 0.9)
    assert lc.road_width({"highway": "service"}) == lc.ROAD_WIDTH["service"]
    assert lc.road_width({"highway": "primary", "lanes": "20"}) == 26


def test_dashes_never_leave_the_line():
    line = LineString([(0, 0), (30, 0)])
    marks = lc.dashes(line, 3, 4, 0.2)
    assert len(marks) == 4
    assert all(m.bounds[0] >= 0 and m.bounds[2] <= 30 for m in marks)


def test_parking_cars_stay_inside_and_apart():
    lot = box(0, 0, 60, 34)
    lines, cars = lc.parking_lot(lot, random.Random(1), lambda c: False)
    assert lines and cars
    assert all(0 < x < 60 and 0 < y < 34 for x, y, _ in cars)
    gaps = [abs(a[0] - b[0]) + abs(a[1] - b[1]) for i, a in enumerate(cars) for b in cars[i + 1:]]
    assert min(gaps) > 2.4


def test_soccer_lines_fit_the_pitch():
    pitch = box(-52, -34, 52, 34)
    assert all(pitch.contains(s) for s in lc.soccer_lines(104, 68) if not s.is_empty)
