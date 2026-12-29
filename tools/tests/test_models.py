"""Which vehicles and pictures the model script makes for which options. Blender itself is not needed here."""
import argparse
import importlib
import sys
from pathlib import Path
from types import SimpleNamespace

import pytest

ROSTER = {"nato": ["leopard2a7"], "russia": ["t90m"], "air": ["drone"], "helicopters": ["ah64"]}


@pytest.fixture
def plan(monkeypatch):
    monkeypatch.syspath_prepend(str(Path(__file__).parents[1] / "models"))
    for name in ("bpy", "finish", "kit", "studio", *ROSTER):
        monkeypatch.setitem(sys.modules, name, SimpleNamespace(BUILDERS={v: None for v in ROSTER.get(name, [])}))
    monkeypatch.delitem(sys.modules, "build_vehicles", raising=False)
    script = importlib.import_module("build_vehicles")
    monkeypatch.delitem(sys.modules, "build_vehicles")
    return lambda **given: script.plan(argparse.Namespace(**{"ids": [], "icons": False, "art": False, "preview": None, **given}))


ALL = ["leopard2a7", "t90m", "drone", "ah64"]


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
