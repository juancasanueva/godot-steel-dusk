import pytest
from shapely.geometry import Polygon

from mapgen import osm


@pytest.mark.parametrize("raw,expected", [
    ("12", 12.0), ("12.5 m", 12.5), ("12,5", 12.5), ("40 ft", 12.192), ("abc", None), (None, None), ("7;9", 7.0),
])
def test_parse_metres(raw, expected):
    result = osm.parse_metres(raw)
    assert result == (pytest.approx(expected) if expected is not None else None)


@pytest.mark.parametrize("raw,expected", [
    ("#ff8000", (255, 128, 0)), ("#f80", (255, 136, 0)), ("red", (255, 0, 0)), ("nonsense", None), (None, None),
])
def test_parse_colour(raw, expected):
    assert osm.parse_colour(raw) == expected


def test_relation_members_are_assembled_into_a_polygon_with_a_hole():
    def way(role, pts):
        return {"type": "way", "role": role, "geometry": [{"lon": x, "lat": y} for x, y in pts]}

    element = {"type": "relation", "id": 1, "tags": {"type": "multipolygon", "natural": "water"}, "members": [
        way("outer", [(0, 0), (10, 0), (10, 10)]),
        way("outer", [(10, 10), (0, 10), (0, 0)]),
        way("inner", [(4, 4), (6, 4), (6, 6), (4, 6), (4, 4)]),
    ]}
    data = osm.parse([element], lambda x, y: (x, y))
    assert len(data.areas) == 1
    assert data.areas[0].geom.area == pytest.approx(96)


def test_closed_road_is_a_line_but_closed_building_is_an_area():
    ring = [{"lon": x, "lat": y} for x, y in [(0, 0), (10, 0), (10, 10), (0, 0)]]
    data = osm.parse([
        {"type": "way", "id": 1, "tags": {"highway": "residential"}, "geometry": ring},
        {"type": "way", "id": 2, "tags": {"building": "yes"}, "geometry": ring},
    ], lambda x, y: (x, y))
    assert [f.id for f in data.lines] == ["way/1"]
    assert [f.id for f in data.areas] == ["way/2"]
    assert isinstance(data.areas[0].geom, Polygon)
