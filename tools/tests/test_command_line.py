"""What the build commands do with the names they are given."""
import json

import pytest

from mapgen import build


@pytest.fixture
def built(monkeypatch, tmp_path):
    config = tmp_path / "maps.json"
    config.write_text(json.dumps([{"id": "berlin"}, {"id": "cologne"}]))
    done = []
    monkeypatch.setattr(build, "CONFIG", config)
    monkeypatch.setattr(build, "build", lambda c: done.append(c["id"]) or c["id"])

    def run(*names):
        monkeypatch.setattr("sys.argv", ["build", *names])
        build.main()
        return done

    run.done = done
    return run


@pytest.mark.parametrize("names", [("colonge",), ("berlin", "colonge")])
def test_an_unknown_map_stops_the_build_before_it_starts(built, names):
    with pytest.raises(SystemExit) as stop:
        built(*names)
    assert "colonge" in str(stop.value.code) and "cologne" in str(stop.value.code)
    assert built.done == []


def test_named_maps_are_built_and_all_of_them_without_a_name(built):
    assert built("cologne") == ["cologne"]
    assert built() == ["cologne", "berlin", "cologne"]
