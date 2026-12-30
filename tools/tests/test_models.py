"""Which vehicles and pictures the model script makes for which options. Blender itself is not needed here."""
import argparse
import importlib
import sys
from pathlib import Path
from types import SimpleNamespace

import pytest

ROSTER = {"nato": ["leopard2a7"], "russia": ["t90m"], "air": ["drone"], "helicopters": ["ah64"], "defences": ["nest"], "trucks": ["truck"], "depots": ["fuel_store"]}


@pytest.fixture
def script(monkeypatch):
    monkeypatch.syspath_prepend(str(Path(__file__).parents[1] / "models"))
    for name in ("bpy", "finish", "kit", "studio", *ROSTER):
        monkeypatch.setitem(sys.modules, name, SimpleNamespace(BUILDERS={v: None for v in ROSTER.get(name, [])}))
    monkeypatch.delitem(sys.modules, "build_vehicles", raising=False)
    module = importlib.import_module("build_vehicles")
    monkeypatch.delitem(sys.modules, "build_vehicles")
    return module


@pytest.fixture
def plan(script):
    return lambda **given: script.plan(argparse.Namespace(**{"ids": [], "icons": False, "art": False, "preview": None, **given}))


ALL = ["leopard2a7", "t90m", "drone", "ah64", "nest", "truck", "fuel_store"]


@pytest.mark.parametrize("given, expected", [
    ({}, (ALL, True, True)),
    ({"art": True}, ([], False, True)),
    ({"icons": True}, (ALL, True, False)),
    ({"icons": True, "art": True}, (ALL, True, True)),
    ({"preview": Path("x"), "art": True}, (ALL, False, True)),
    ({"ids": ["t90m"]}, (["t90m"], False, False)),
    ({"ids": ["t90m"], "art": True}, (["t90m"], False, True)),
])
def test_every_requested_render_is_made(plan, given, expected):
    assert plan(**given) == expected


@pytest.mark.parametrize("words, wrong", [(["t90"], "t90"), (["t90m", "--views", "front,bottom"], "bottom")])
def test_an_unknown_vehicle_or_view_stops_before_anything_is_built(script, capsys, words, wrong):
    with pytest.raises(SystemExit) as stop:
        script.read(words)
    assert stop.value.code == 2 and wrong in capsys.readouterr().err


def test_known_names_are_accepted(script):
    options = script.read(["t90m", "--preview", "out", "--views", "rear,top"])
    assert (options.ids, options.views) == (["t90m"], ["rear", "top"])
    assert script.read([]).ids == []


def test_a_damaged_vehicle_fails_and_the_others_are_still_checked(monkeypatch, tmp_path, capsys):
    monkeypatch.syspath_prepend(str(Path(__file__).parents[1] / "models"))
    check_vehicles = importlib.import_module("check_vehicles")
    (tmp_path / "vehicles").mkdir()
    (tmp_path / "vehicles" / "t90m.glb").write_bytes(b"glTF")
    (tmp_path / "vehicles" / "t14.glb").mkdir()  # Cannot be opened at all.
    good = check_vehicles.ASSETS / "vehicles" / "bmp3.glb"
    (tmp_path / "vehicles" / "bmp3.glb").write_bytes(good.read_bytes())
    monkeypatch.setattr(check_vehicles, "ASSETS", tmp_path)
    monkeypatch.setattr(sys, "argv", ["check", "t90m", "t14", "bmp3"])
    assert check_vehicles.main() == 1
    lines = capsys.readouterr().out.splitlines()
    assert [line.split()[:2] for line in lines if line[:4] in ("FAIL", "ok  ")] == [["FAIL", "t90m"], ["FAIL", "t14"], ["ok", "bmp3"]]
    assert lines[-1] == "1/3 vehicles pass"
