"""Which mapped things may lend their name to a label or a control point."""

import numpy as np

from mapgen import places
from mapgen.raster import Raster


def test_memorials_never_become_places():
    """Memorial stones carry the names of victims, sometimes on top of another tag."""
    for tags in ({"historic": "memorial", "memorial": "stolperstein"}, {"historic": "memorial"},
                 {"memorial": "plaque", "tourism": "attraction"}, {"historic": "monument", "memorial": "war_memorial"},
                 {"tourism": "museum", "name": "Erinnerungsort Torgau"}, {"tourism": "museum", "name": "Gedenkstätte"}):
        assert places._category(tags) is None


def test_landmarks_still_do():
    assert places._category({"historic": "castle"})[0] == "culture"
    assert places._category({"amenity": "place_of_worship"})[0] == "worship"
    assert places._category({"place": "square"})[0] == "civic"


def test_bases_keep_away_from_the_edge_of_the_map():
    raster = Raster(100, 100)
    cost = np.zeros((100, 100), np.uint8)
    cost[:, :30] = 10  # Open ground only along the western edge.
    x, _ = places.Room(raster, cost).near(-95, 0, 60, 20)
    assert -82 < x < -60


def test_bases_are_equally_far_from_the_capture_points():
    """All points lie in the north, and a wall leaves only one way through in the south-east."""
    raster = Raster(768, 256)
    cost = np.full((256, 256), 8, np.uint8)
    cost[:200, 150:156] = 0
    goals = [{"x": x, "y": 300} for x in (-300, -150, 0, 100, 350)]
    room = places.Room(raster, cost)
    west, east = places.bases(room, goals)
    assert west[0] < -600 and east[0] > 600
    times = places.travel(raster, cost, [west, east])
    row, col = raster.pixel(goals[2]["x"], goals[2]["y"])[::-1]
    there, here = times[:, int(row), int(col)]
    middle = places.travel(raster, cost, [room.near(-673, 0, 90, 30), room.near(673, 0, 90, 30)])[:, int(row), int(col)]
    assert abs(there - here) < abs(middle[0] - middle[1])


def test_travel_time_follows_the_ground():
    raster = Raster(100, 50)
    cost = np.full((50, 50), 8, np.uint8)
    cost[:25] = 16
    times = places.travel(raster, cost, [(-90, 50), (-90, -50)])
    slow, fast = times[0, 12, 47], times[1, 37, 47]
    assert fast < slow <= 2 * fast + 1
