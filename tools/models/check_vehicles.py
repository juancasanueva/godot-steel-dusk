#!/usr/bin/env python3
"""Checks every exported vehicle against the game's asset contract.

Plain standard library only. Usage: python3 tools/models/check_vehicles.py [ids...]
Exit code 0 when every file passes, 1 otherwise.
"""
import json
import math
import struct
import sys
from pathlib import Path

ASSETS = Path(__file__).resolve().parents[2] / "assets"

# id: (hull length, overall width, overall height) in metres. Hull and tracks give
# the length, so long barrels do not matter; the height includes the whip antenna.
GROUND = {
    "leopard2a7": (7.7, 3.75, 3.5),
    "m1a2": (7.9, 3.7, 3.3),
    "bradley": (6.8, 3.5, 3.6),
    "pzh2000": (7.9, 3.6, 4.1),
    "fennek": (5.8, 2.6, 2.6),
    "t90m": (7.1, 3.8, 3.1),
    "t14": (8.7, 3.9, 3.7),
    "bmp3": (7.1, 3.3, 3.1),
    "msta": (7.3, 3.6, 3.8),
    "brdm2": (5.8, 2.4, 2.75),
    "iris_t": (10.3, 2.6, 3.7),
    "pantsir": (10.4, 3.2, 4.5),
}
# Trucks of a convoy have wheels but no weapon.
TRUCKS = {
    "truck": (8.5, 2.86, 3.3),
}
AIR = {
    "f35": (15.7, 10.7, 4.0),
    "su34": (23.3, 14.7, 4.9),
    "drone": (3.0, 3.0, 1.1),
    "missile": (8.8, 2.3, 2.3),
}
# Sizes include the blades as parked, so the width is less than the rotor disc.
HELICOPTERS = {
    "ah64": (15.4, 10.6, 4.7),
    "ka52": (15.5, 12.6, 5.0),
}
# Defences without a weapon and fuel stores are one mesh, the others turn like a turret. The length leaves out the gun.
WALLS = {
    "sandbags": (1.9, 8.0, 1.05),
    "traps": (3.4, 8.7, 1.6),
    "fuel_store": (6.0, 6.6, 4.7),
}
EMPLACEMENTS = {
    "nest": (3.4, 4.0, 2.5),
    "at_gun": (4.3, 4.2, 2.3),
}
MAIN_ROTOR_RADIUS = 7.25
TOLERANCE = 0.1
SIZES = GROUND | TRUCKS | AIR | HELICOPTERS | WALLS | EMPLACEMENTS
WHEELED = {"fennek", "brdm2", "iris_t", "pantsir", "truck"}
TREE = {"Hull": None, "TrackL": None, "TrackR": None, "Turret": None,
        "Gun": "Turret", "Muzzle": "Gun", "Exhaust": None}
MESHES = {"Hull", "TrackL", "TrackR", "Turret", "Gun"}
WEAPON_TREE = {"Turret": None, "Gun": "Turret", "Muzzle": "Gun"}
WALL_TREE = {"Hull": None}
TRUCK_TREE = {"Hull": None, "TrackL": None, "TrackR": None}
EMPLACEMENT_TREE = {**WALL_TREE, **WEAPON_TREE}
AIR_TREE = {"Hull": None, "EngineL": None, "EngineR": None}
HELICOPTER_TREE = {**AIR_TREE, **WEAPON_TREE, "Rotor": None, "HardpointL": None, "HardpointR": None}
EXTRA_ROTOR = {"ah64": "RotorTail", "ka52": "RotorLower"}
COMPONENTS = {5120: "b", 5121: "B", 5122: "h", 5123: "H", 5125: "I", 5126: "f"}
WIDTHS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


class Glb:
    def __init__(self, path):
        data = path.read_bytes()
        magic, version, length = struct.unpack_from("<4sII", data)
        if magic != b"glTF" or version != 2 or length != len(data):
            raise ValueError("bad glb header")
        size, _ = struct.unpack_from("<I4s", data, 12)
        self.doc = json.loads(data[20:20 + size])
        self.bin = data[20 + size + 8:]
        self.nodes = self.doc["nodes"]

    def read(self, index):
        accessor = self.doc["accessors"][index]
        view = self.doc["bufferViews"][accessor["bufferView"]]
        code, width = COMPONENTS[accessor["componentType"]], WIDTHS[accessor["type"]]
        item = struct.Struct("<" + code * width)
        start = view.get("byteOffset", 0) + accessor.get("byteOffset", 0)
        stride = view.get("byteStride", item.size)
        rows = [item.unpack_from(self.bin, start + i * stride) for i in range(accessor["count"])]
        if accessor.get("normalized"):
            top = float(2 ** (8 * struct.calcsize(code)) - 1)
            rows = [tuple(v / top for v in row) for row in rows]
        return rows


def check(vehicle_id):
    problems = []

    def expect(ok, message):
        if not ok:
            problems.append(message)

    path = ASSETS / "vehicles" / f"{vehicle_id}.glb"
    if not path.exists():
        return ["file is missing"], 0
    glb = Glb(path)
    doc, nodes = glb.doc, glb.nodes
    truck = vehicle_id in TRUCKS
    ground, helicopter = vehicle_id in GROUND or truck, vehicle_id in HELICOPTERS

    # Hierarchy.
    parent = {c: i for i, n in enumerate(nodes) for c in n.get("children", [])}
    roots = doc["scenes"][0]["nodes"]
    expect(len(roots) == 1 and nodes[roots[0]]["name"] == vehicle_id, "root must be the vehicle id")
    names = {n["name"]: i for i, n in enumerate(nodes)}
    expect(len(names) == len(nodes), "duplicate node names")
    defence = vehicle_id in WALLS or vehicle_id in EMPLACEMENTS
    tree = (TRUCK_TREE if truck else TREE if ground else {**HELICOPTER_TREE, EXTRA_ROTOR[vehicle_id]: None} if helicopter else WALL_TREE if vehicle_id in WALLS
            else EMPLACEMENT_TREE if defence else AIR_TREE)
    expect(set(names) == set(tree) | {vehicle_id}, f"unexpected node set {sorted(names)}")
    if problems:
        return problems, 0
    for name, wanted in tree.items():
        actual = nodes[parent[names[name]]]["name"]
        expect(actual == (wanted or vehicle_id), f"{name} is under {actual}")
    for node in nodes:
        rotation, scale = node.get("rotation", [0, 0, 0, 1]), node.get("scale", [1, 1, 1])
        expect("matrix" not in node, f"{node['name']} uses a matrix")
        expect(math.dist(rotation, [0, 0, 0, 1]) < 1e-5, f"{node['name']} is rotated")
        expect(math.dist(scale, [1, 1, 1]) < 1e-5, f"{node['name']} is scaled")
    meshes = MESHES & set(tree) if ground else {n for n in tree if n in ("Hull", "Turret", "Gun") or n.startswith("Rotor")}
    for name, index in names.items():
        expect(("mesh" in nodes[index]) == (name in meshes), f"{name} mesh presence is wrong")

    # Nothing but geometry.
    for key in ("textures", "images", "animations", "cameras", "samplers", "skins"):
        expect(not doc.get(key), f"file contains {key}")
    expect("KHR_lights_punctual" not in doc.get("extensionsUsed", []), "file contains lights")
    if problems:
        return problems, 0

    def world(index):
        x = y = z = 0.0
        while index is not None:
            tx, ty, tz = nodes[index].get("translation", (0, 0, 0))
            x, y, z, index = x + tx, y + ty, z + tz, parent.get(index)
        return x, y, z

    triangles, alphas, points = 0, [], {}
    for name in sorted(meshes):
        primitives = doc["meshes"][nodes[names[name]]["mesh"]]["primitives"]
        expect(len(primitives) == 1, f"{name} has {len(primitives)} primitives")
        primitive = primitives[0]
        attributes = primitive["attributes"]
        missing = {"POSITION", "NORMAL", "TEXCOORD_0", "COLOR_0"} - set(attributes)
        expect(not missing, f"{name} lacks {missing}")
        if missing:
            continue
        expect("material" in primitive, f"{name} has no material")
        expect(doc["accessors"][attributes["COLOR_0"]]["type"] == "VEC4", f"{name} COLOR_0 is not VEC4")
        expect("COLOR_1" not in attributes, f"{name} has a second colour set")
        triangles += doc["accessors"][primitive["indices"]]["count"] // 3
        colors = glb.read(attributes["COLOR_0"])
        alphas += [c[3] for c in colors]
        expect(all(0 <= v <= 1.0001 for c in colors for v in c), f"{name} colours leave 0..1")
        expect(all(min(abs(c[3] - a) for a in (0, 0.5, 1)) < 0.01 for c in colors), f"{name} alpha is not a mask value")
        expect(all(abs(math.hypot(*n) - 1) < 0.01 for n in glb.read(attributes["NORMAL"])), f"{name} normals are not unit")
        ox, oy, oz = world(names[name])
        points[name] = [(x + ox, y + oy, z + oz) for x, y, z in glb.read(attributes["POSITION"])]

        uvs = glb.read(attributes["TEXCOORD_0"])
        belt = [uv for uv in uvs if uv[0] > -0.5]
        expect(all(math.dist(uv, (-1, -1)) < 1e-3 for uv in uvs if uv[0] <= -0.5), f"{name} non-belt UV is not (-1,-1)")
        if name.startswith("Track") and vehicle_id not in WHEELED:
            expect(bool(belt), f"{name} has no belt UVs")
            length = max((uv[1] for uv in belt), default=0) - min((uv[1] for uv in belt), default=0)
            expect(8 < length < 22, f"{name} belt is {length:.1f} m long")
            expect(all(-1e-3 <= uv[0] <= 1.001 for uv in belt), f"{name} belt UV.u leaves 0..1")
            expect("TEXCOORD_1" in attributes, f"{name} lacks belt travel directions in TEXCOORD_1")
            if "TEXCOORD_1" in attributes:
                travel = glb.read(attributes["TEXCOORD_1"])
                pitches = [math.hypot(*t) for t, uv in zip(travel, uvs) if uv[0] > -0.5]
                pitch = pitches[0]
                expect(0.2 < pitch < 0.5 and max(pitches) - min(pitches) < 1e-3, f"{name} belt pitch varies")
                expect(abs(length / pitch - round(length / pitch)) < 0.01, f"{name} belt is not a whole number of pads")
                expect(all(math.hypot(*t) < 1e-3 for t, uv in zip(travel, uvs) if uv[0] <= -0.5), f"{name} moves non-belt faces")
                resting = [t for t, p in zip(travel, points[name]) if p[1] < 0.001 and math.hypot(*t) > 0.1]
                expect(bool(resting) and all(t[0] < 0 for t in resting), f"{name} pads on the ground must travel backwards")
        else:
            expect(not belt, f"{name} has belt UVs")
    if problems:
        return problems, triangles

    # Masks, budget, size and direction.
    expect(any(abs(a - 0.5) < 0.05 for a in alphas), "no team-colour vertex")
    if ground:
        expect(any(a < 0.05 for a in alphas), "no emissive lamp vertex")
        expect(4000 <= triangles <= 9000, f"{triangles} triangles, wanted 4000..9000")
    else:
        expect(0 < triangles <= 5000, f"{triangles} triangles, wanted at most 5000")

    def span(axis, *names_):
        values = [p[axis] for n in names_ for p in points[n]]
        return min(values), max(values)

    length, width, height = SIZES[vehicle_id]
    body = [n for n in points if n not in ("Turret", "Gun")]
    x, y, z = span(0, *points), span(1, *points), span(2, *body)
    for label, wanted, (low, high) in (("length", length, z), ("width", width, x), ("height", height, y)):
        expect(abs((high - low) / wanted - 1) < TOLERANCE, f"{label} {high - low:.2f} m, wanted about {wanted}")
    if "Muzzle" in tree:
        muzzle, trunnion = world(names["Muzzle"]), world(names["Gun"])
        expect(muzzle[2] < -1.0, f"muzzle z is {muzzle[2]:.2f}, forward must be -Z")
        expect(abs(muzzle[1] - trunnion[1]) < 0.2 and abs(muzzle[0] - trunnion[0]) < 0.4, "gun is not level and forward")
        expect(abs(span(2, "Gun")[0] - muzzle[2]) < 0.05, "muzzle is not at the barrel tip")
    if ground or defence:
        expect(abs(y[0]) < 0.03, f"lowest point is {y[0]:.3f}, wanted the ground")
    if ground:
        expect(abs(z[0] + z[1]) < 0.5, "hull is not centred on the origin")
        left, right = span(0, "TrackL"), span(0, "TrackR")
        expect(left[1] < 0 < right[0], "TrackL must be at -X and TrackR at +X")
    elif not defence:
        expect(world(names["EngineL"])[0] <= world(names["EngineR"])[0], "engines are swapped")
    for name in (n for n in points if n.startswith("Rotor")):
        # A rotor must be balanced round its own origin and thin along its spin axis.
        hub, axis = world(names[name]), 0 if name == "RotorTail" else 1
        reach = [max(math.dist([p[a] for a in range(3) if a != axis], [hub[a] for a in range(3) if a != axis]) for p in points[name] if keep(p, hub))
                 for keep in (lambda p, h: p[2] > h[2], lambda p, h: p[2] <= h[2])]
        expect(abs(reach[0] - reach[1]) < 0.15 * max(reach), f"{name} is not centred on its hub")
        if name != "RotorTail":
            expect(abs(max(reach) - MAIN_ROTOR_RADIUS) < 0.2, f"{name} radius is {max(reach):.2f} m")
        expect(span(axis, name)[1] - span(axis, name)[0] < 0.7, f"{name} is not flat round its spin axis")
    return problems, triangles


def inspect(vehicle_id):
    """A file that cannot be read is a failed vehicle, not the end of the run."""
    try:
        return check(vehicle_id)
    except (ValueError, LookupError, TypeError, ArithmeticError, OSError, struct.error) as problem:
        return [f"file cannot be read: {type(problem).__name__}: {problem}"], 0


def main():
    ids = sys.argv[1:] or list(SIZES)
    failed = 0
    for vehicle_id in ids:
        problems, triangles = inspect(vehicle_id)
        failed += bool(problems)
        print(f"{'FAIL' if problems else 'ok  '} {vehicle_id:<11} {triangles:>5} tris", *problems, sep="\n     - " if problems else " ")
    print(f"{len(ids) - failed}/{len(ids)} vehicles pass")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
