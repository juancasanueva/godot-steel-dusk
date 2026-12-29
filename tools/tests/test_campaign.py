"""Territories of the campaign map."""

import json

import numpy as np
import pytest
import shapely
from shapely.geometry import box

from mapgen import campaign


def grid(columns, rows, state=lambda c, r: "A"):
    return [(box(c * 10, r * 10, c * 10 + 10, r * 10 + 10), state(c, r)) for c in range(columns) for r in range(rows)]


def place(name, x, y):
    return {"id": name, "x": x, "y": y}


def test_districts_join_the_nearest_place():
    out = campaign.assign(grid(6, 1), [place("west", 5, 5), place("east", 55, 5)])
    assert shapely.union_all(out["west"]).bounds == (0, 0, 30, 10)
    assert shapely.union_all(out["east"]).bounds == (30, 0, 60, 10)


def test_a_place_keeps_its_own_district_and_prefers_its_own_state():
    districts = grid(6, 1, lambda c, r: "A" if c < 4 else "B")
    # The fourth district is slightly closer to "east", which lies in another state.
    out = campaign.assign(districts, [place("west", 14, 5), place("east", 55, 5)])
    assert shapely.union_all(out["west"]).bounds[2] == 40
    close = campaign.assign(districts, [place("west", 36, 5), place("east", 45, 5)])
    assert shapely.union_all(close["west"]).covers(shapely.Point(35, 5))
    assert shapely.union_all(close["east"]).covers(shapely.Point(45, 5))


def test_two_places_in_one_district_share_it():
    out = campaign.assign(grid(1, 1), [place("a", 2, 5), place("b", 8, 5)])
    a, b = shapely.union_all(out["a"]), shapely.union_all(out["b"])
    assert a.contains(shapely.Point(2, 5)) and b.contains(shapely.Point(8, 5))
    assert a.area + b.area == pytest.approx(100)
    assert a.intersection(b).area == pytest.approx(0)


def test_territories_stay_in_one_piece():
    # The far corner is closer to "b" but can only be reached through the land of "a".
    districts = [(box(0, 0, 30, 10), "A"), (box(0, 10, 10, 30), "A"), (box(10, 26, 24, 30), "A"), (box(24, 12, 40, 24), "A")]
    out = campaign.assign(districts, [place("a", 5, 5), place("b", 35, 18)])
    for parts in out.values():
        assert shapely.union_all(parts).geom_type == "Polygon"


def test_borders_have_the_first_territory_on_the_left():
    areas = {"a": box(0, 0, 10, 10), "b": box(10, 0, 20, 10)}
    (line,) = campaign.borders(areas)
    (x0, y0), *_, (x1, y1) = line["line"].coords
    assert x0 == pytest.approx(10, abs=0.05) and x1 == pytest.approx(10, abs=0.05)
    assert y1 > y0  # heading north, west is on the left


@pytest.fixture(scope="module")
def shipped():
    if not campaign.OUT.exists():
        pytest.skip("campaign map not built")
    raw = campaign.OUT.read_bytes()
    size = int.from_bytes(raw[4:8], "little")
    return json.loads(raw[8:8 + size])


def test_every_battlefield_is_on_the_campaign_map(shipped):
    maps = {entry["id"] for entry in json.loads(campaign.MAPS.read_text())}
    assert {p["id"] for p in shipped["places"]} == maps
    assert all(f"{name}/pos" in shipped["toc"] for name in maps)


def test_both_sides_can_reach_every_battlefield(shipped):
    beside = shipped["neighbours"]
    for start in campaign.SIDES:
        seen, queue = {start}, [start]
        while queue:
            for other in beside[queue.pop()]:
                if other not in seen and other not in campaign.SIDES and other != "neutral":
                    seen.add(other)
                    queue.append(other)
        assert {p["id"] for p in shipped["places"]} <= seen


def test_neighbours_know_each_other(shipped):
    for name, others in shipped["neighbours"].items():
        for other in others:
            assert name in shipped["neighbours"][other]


def test_every_border_piece_has_its_first_territory_on_the_left(shipped):
    """Wrong directions would put vehicles and colours on the wrong side of the front."""
    import io

    import zstandard
    from PIL import Image

    raw = campaign.OUT.read_bytes()
    base = 8 + int.from_bytes(raw[4:8], "little")

    def blob(name):
        at, size, _, packed = shipped["toc"][name]
        data = raw[base + at:base + at + size]
        return zstandard.ZstdDecompressor().decompress(data) if packed else data

    ids = np.asarray(Image.open(io.BytesIO(blob("ids"))))
    names = [""] + shipped["pieces"]
    wide, deep = shipped["skin"]
    wrong = []
    for border in shipped["borders"]:
        if "neutral" in (border["a"], border["b"]):
            continue  # The front never runs along the bystanders.
        line = np.frombuffer(blob(border["blob"]), "<f4").reshape(-1, 3)[:, [0, 2]]
        ahead = np.diff(line, axis=0)
        left = np.stack([ahead[:, 1], -ahead[:, 0]], -1) / np.linalg.norm(ahead, axis=1, keepdims=True)
        votes = 0
        for sign in (1, -1):
            spots = (line[:-1] + line[1:]) / 2 + left * sign * 1.2
            col = ((spots[:, 0] / wide + 1) / 2 * ids.shape[1]).astype(int)
            row = ((spots[:, 1] / deep + 1) / 2 * ids.shape[0]).astype(int)
            seen = (col >= 0) & (col < ids.shape[1]) & (row >= 0) & (row < ids.shape[0])
            for number in ids[row[seen], col[seen]]:
                votes += sign * ((names[number] == border["a"]) - (names[number] == border["b"]))
        if votes < 0:
            wrong.append((border["a"], border["b"], border["blob"]))
    assert not wrong
