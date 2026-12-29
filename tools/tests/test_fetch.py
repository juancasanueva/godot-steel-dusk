"""Downloads are kept only when they are complete, and found again only for the same question."""
import json

import pytest

from mapgen import campaign, fetch
from mapgen.pack import write_whole

TOWN = {"type": "node", "id": 1, "lat": 50.0, "lon": 10.0, "tags": {"place": "town"}}
GOOD = json.dumps({"elements": [TOWN]}).encode()
CUT_SHORT = json.dumps({"elements": [TOWN], "remark": "runtime error: Query timed out"}).encode()
EMPTY = json.dumps({"elements": []}).encode()


@pytest.fixture
def server(monkeypatch, tmp_path):
    """Answers with the given replies in turn and keeps the addresses that were asked."""
    asked, replies = [], []

    def get(url, data=None, timeout=0):
        asked.append(url)
        reply = replies.pop(0)
        if isinstance(reply, Exception):
            raise reply
        return reply

    monkeypatch.setattr(fetch, "CACHE", tmp_path)
    monkeypatch.setattr(fetch, "_get", get)
    monkeypatch.setattr(fetch.time, "sleep", lambda seconds: None)
    get.asked, get.replies = asked, replies
    return get


@pytest.mark.parametrize("bad", [CUT_SHORT, EMPTY, b"<html>busy</html>", OSError("no route")])
def test_a_bad_answer_is_not_kept_and_the_next_server_is_asked(server, bad):
    server.replies += [bad, GOOD]
    assert fetch.overpass("leer", "query") == [TOWN]
    assert len(set(server.asked)) == 2
    assert fetch.overpass("leer", "query") == [TOWN]
    assert len(server.asked) == 2


def test_giving_up_names_the_map_and_keeps_nothing(server, tmp_path):
    server.replies += [CUT_SHORT] * 6
    with pytest.raises(RuntimeError, match="leer.*timed out"):
        fetch.overpass("leer", "query")
    assert not [p for p in tmp_path.rglob("*") if p.is_file()]


def test_another_area_is_downloaded_again(server):
    server.replies += [GOOD, GOOD]
    fetch.fetch_osm("leer", (1, 2, 3, 4))
    fetch.fetch_osm("leer", (1, 2, 3, 4))
    assert len(server.asked) == 1
    fetch.fetch_osm("leer", (1, 2, 3, 5))
    assert len(server.asked) == 2


def test_the_towns_of_the_campaign_map_get_the_same_care(server):
    server.replies += [CUT_SHORT, GOOD]
    assert campaign._towns() == [TOWN]
    assert len(server.asked) == 2


def test_an_interrupted_write_leaves_the_old_file_and_no_leftovers(tmp_path):
    path = tmp_path / "data" / "file"
    write_whole(path, [b"old"])

    def broken():
        yield b"new"
        raise KeyboardInterrupt

    with pytest.raises(KeyboardInterrupt):
        write_whole(path, broken())
    assert path.read_bytes() == b"old"
    assert list(path.parent.iterdir()) == [path]
