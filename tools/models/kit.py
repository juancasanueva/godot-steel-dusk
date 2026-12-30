"""Geometry kit: parametric toy-style parts collected into the nodes of a vehicle.

Every part is given in vehicle space (metres, +X right, +Y forward, +Z up).
Parts become triangles with ready corner normals, so later steps (hidden face
removal, ambient occlusion, export) never need Blender modifiers.
"""
import math
from typing import NamedTuple

import bmesh
from mathutils import Euler, Matrix, Vector

SMOOTH_LIMIT = math.cos(math.radians(62))
NO_UV = (-1.0, -1.0)


def srgb(code):
    """Linear RGB from an sRGB hex string."""
    channels = [int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in channels)


class Paint(NamedTuple):
    """Linear albedo, the material mask (1 paint, 0.5 team, 0 lamp) and the bevel highlight."""
    rgb: tuple
    mask: float = 1.0
    edge: float = 1.3

    def lit(self):
        return self._replace(rgb=tuple(min(1.0, c * self.edge) for c in self.rgb))


def paint(code, mask=1.0, edge=1.3):
    return Paint(srgb(code), mask, edge)


TEAM = paint("F6F4F0", 0.5, 1.0)
HEADLIGHT = paint("FFE2B0", 0.0, 1.0)
TAILLIGHT = paint("FF2A18", 0.0, 1.0)
AFTERBURNER = paint("FF9A4A", 0.0, 1.0)
DARK = paint("3A3742", edge=1.5)
STEEL = paint("5B5966", edge=1.4)
GLASS = paint("27405E", edge=1.8)
SOOT = paint("29262F", edge=1.3)
RUBBER = paint("37343F", edge=1.35)
PAD = paint("5D5966", edge=1.0)
LINK = paint("2A2730", edge=1.0)


class Triangle:
    """Three vertex indices plus per-corner normals, UVs and belt travel directions."""
    __slots__ = ("v", "n", "uv", "travel", "paint", "refine")

    def __init__(self, v, n, uv, travel, colour, refine=True):
        self.v, self.n, self.uv, self.travel, self.paint, self.refine = v, n, uv, travel, colour, refine


class Node:
    """One mesh of the vehicle: a vertex pool and triangles in vehicle space."""

    def __init__(self, name, origin=(0, 0, 0), parent=None):
        self.name, self.origin, self.parent = name, Vector(origin), parent
        self.verts, self.tris = [], []

    # --- intake -----------------------------------------------------------
    def add(self, bm, colour, bevelled=(), mirror=False, flip=False, refine=True):
        """Take a bmesh. `colour` is a Paint or a function of the face returning one."""
        bm.normal_update()
        bevelled = set(bevelled)
        bm.verts.index_update()
        bm.faces.index_update()
        normals = {}
        for vert in bm.verts:
            faces = [(f.normal.copy(), max(f.calc_area(), 1e-6)) for f in vert.link_faces]
            for face in vert.link_faces:
                total = Vector()
                for normal, area in faces:
                    if normal.dot(face.normal) > SMOOTH_LIMIT:
                        total += normal * area
                normals[vert.index, face] = total.normalized() if total.length > 0 else face.normal.copy()
        paints = {}
        for face in bm.faces:
            chosen = colour(face) if callable(colour) else colour
            paints[face] = chosen.lit() if face in bevelled else chosen
        sides = [-1] if flip else ([1, -1] if mirror else [1])
        for side in sides:
            base = len(self.verts)
            self.verts += [Vector((v.co.x * side, v.co.y, v.co.z)) for v in bm.verts]
            for loops in bm.calc_loop_triangles():
                loops = loops if side > 0 else loops[::-1]
                corner = [normals[loop.vert.index, loop.face] for loop in loops]
                self.tris.append(Triangle(
                    [base + loop.vert.index for loop in loops],
                    [Vector((n.x * side, n.y, n.z)) for n in corner],
                    [NO_UV] * 3, [(0.0, 0.0)] * 3, paints[loops[0].face], refine))
        bm.free()

    def _finish(self, bm, colour, bevel, rot, pivot, mirror, flip=False, sharp=20):
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        fresh = []
        if bevel > 0:
            limit = math.radians(sharp)
            edges = [e for e in bm.edges if e.is_manifold and e.calc_face_angle(0) > limit]
            made = bmesh.ops.bevel(bm, geom=edges, offset=bevel, offset_type="OFFSET", segments=1,
                                   profile=0.5, affect="EDGES", clamp_overlap=True)
            fresh = made["faces"]
            bmesh.ops.dissolve_degenerate(bm, dist=1e-5, edges=bm.edges)
            fresh = [f for f in fresh if f.is_valid]
        if rot:
            turn = Euler([math.radians(a) for a in rot]).to_matrix().to_4x4()
            pivot = Vector(pivot)
            bmesh.ops.transform(bm, matrix=Matrix.Translation(pivot) @ turn @ Matrix.Translation(-pivot), verts=bm.verts)
        self.add(bm, colour, fresh, mirror, flip)

    # --- solids -----------------------------------------------------------
    def convex(self, points, colour, bevel=0.05, mirror=False, rot=None, pivot=(0, 0, 0)):
        """Bevelled convex hull of a point cloud: the tool for faceted armour."""
        bm = bmesh.new()
        for p in points:
            bm.verts.new(p)
        made = bmesh.ops.convex_hull(bm, input=bm.verts)
        loose = {g for g in made["geom_interior"] + made["geom_unused"] if isinstance(g, bmesh.types.BMVert)}
        bmesh.ops.delete(bm, geom=list(loose), context="VERTS")
        bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(1.5), verts=bm.verts, edges=bm.edges)
        self._finish(bm, colour, bevel, rot, pivot, mirror)

    def box(self, centre, size, colour, bevel=0.04, top=(1, 1), shift=(0, 0), rot=None, mirror=False):
        """Box whose top face may be scaled (`top`) and moved (`shift`)."""
        cx, cy, cz = centre
        hx, hy, hz = (s / 2 for s in size)
        points = [(cx + sx * hx, cy + sy * hy, cz - hz) for sx in (-1, 1) for sy in (-1, 1)]
        points += [(cx + sx * hx * top[0] + shift[0], cy + sy * hy * top[1] + shift[1], cz + hz)
                   for sx in (-1, 1) for sy in (-1, 1)]
        self.convex(points, colour, min(bevel, 0.32 * min(size)), mirror, rot, centre)

    def loft(self, rings, colour, bevel=0.0, mirror=False, caps=(True, True), sharp=20, rot=None, pivot=(0, 0, 0)):
        """Skin through closed rings with equal point counts."""
        bm = bmesh.new()
        loops = [[bm.verts.new(p) for p in ring] for ring in rings]
        count = len(rings[0])
        for a, b in zip(loops, loops[1:]):
            for i in range(count):
                j = (i + 1) % count
                bm.faces.new((a[i], a[j], b[j], b[i]))
        if caps[0]:
            bm.faces.new(loops[0][::-1])
        if caps[1]:
            bm.faces.new(loops[-1])
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        self._finish(bm, colour, bevel, rot, pivot, mirror, sharp=sharp)

    def slab(self, profile, x0, x1, colour, bevel=0.05, mirror=False, inset=None):
        """Side profile [(y, z)] extruded from x0 to x1; `inset` optionally replaces the x1 profile."""
        self.loft([[(x0, y, z) for y, z in profile], [(x1, y, z) for y, z in inset or profile]], colour, bevel, mirror)

    def plan(self, outline, z0, z1, colour, bevel=0.05, top=None, mirror=False):
        """Plan outline [(x, y)] raised from z0 to z1. `top` replaces the upper outline;
        z1 may be a function of (x, y) for sloping roofs."""
        height = z1 if callable(z1) else lambda x, y: z1
        self.loft([[(x, y, z0) for x, y in outline], [(x, y, height(x, y)) for x, y in top or outline]],
                  colour, bevel, mirror)

    def lathe(self, origin, axis, profile, colour, seg=12, mirror=False, flip=False, phase=0.5, caps=(True, True),
              cap=None):
        """Revolve [(t, r)] around `axis`. `colour` is a Paint or a list with one per band;
        `cap` paints the end discs."""
        origin, axis = Vector(origin), Vector(axis).normalized()
        side = axis.cross(Vector((0, 0, 1)) if abs(axis.z) < 0.9 else Vector((0, 1, 0))).normalized()
        up = side.cross(axis)
        bm = bmesh.new()
        rings = []
        for t, r in profile:
            centre = origin + axis * t
            if r < 1e-6:
                rings.append([bm.verts.new(centre)])
            else:
                rings.append([bm.verts.new(centre + (side * math.cos(a) + up * math.sin(a)) * r)
                              for a in (math.tau * (i + phase) / seg for i in range(seg))])
        bands = {}
        for index, (a, b) in enumerate(zip(rings, rings[1:])):
            for i in range(seg):
                j = (i + 1) % seg
                corners = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]
                face = bm.faces.new(list(dict.fromkeys(corners)))
                bands[face] = index
        if caps[0] and len(rings[0]) > 1:
            bands[bm.faces.new(rings[0][::-1])] = -1
        if caps[1] and len(rings[-1]) > 1:
            bands[bm.faces.new(rings[-1])] = -1
        # Winding is consistent by construction; only the overall direction may be inverted.
        outward = 0.0
        for face in bm.faces:
            face.normal_update()
            arm = face.calc_center_median() - origin
            outward += (arm - axis * arm.dot(axis)).dot(face.normal) * face.calc_area()
        if outward < 0:
            bmesh.ops.reverse_faces(bm, faces=bm.faces)
        paints = [colour] * (len(profile) - 1) if isinstance(colour, Paint) else colour
        paints = [*paints, cap or paints[-1]]
        self.add(bm, lambda face: paints[bands[face]], mirror=mirror, flip=flip)

    def cyl(self, p0, p1, r0, colour, r1=None, seg=12, bevel=0.03, mirror=False, caps=(True, True)):
        """Cylinder or cone from p0 to p1 with chamfered, highlighted rims."""
        r1 = r0 if r1 is None else r1
        length = (Vector(p1) - Vector(p0)).length
        b = min(bevel, r0 * 0.4, max(r1, 0.01) * 0.4, length * 0.4)
        profile, bands = [(0, r0)], []
        if caps[0]:
            profile, bands = [(0, r0 - b), (b, r0)], [colour.lit()]
        profile.append((length - b if caps[1] else length, r1))
        bands.append(colour)
        if caps[1]:
            profile.append((length, r1 - b))
            bands.append(colour.lit())
        self.lathe(p0, Vector(p1) - Vector(p0), profile, bands, seg, mirror, caps=caps, cap=colour)


class Vehicle:
    """Named nodes, empties and icon metadata for one model."""

    def __init__(self, name, team, air=False, budget=8950):
        self.name, self.team, self.air, self.budget = name, team, air, budget
        self.nodes, self.empties = {}, {}

    def node(self, name, origin=(0, 0, 0), parent=None):
        self.nodes[name] = Node(name, origin, parent)
        return self.nodes[name]

    def empty(self, name, origin, parent=None):
        self.empties[name] = (Vector(origin), parent)

    def tracks(self):
        return self.node("TrackL"), self.node("TrackR")


# --- running gear -------------------------------------------------------------
BELT = 0.045       # belt thickness between wheel and pad base
PAD_HEIGHT = 0.065


def _belt_path(circles, pitches):
    """Closed (y, z) loop around the circles, resampled for whole pad pitches.

    Runs the way the belt travels when driving forward: rearwards along the ground."""
    cloud = [Vector((y + r * math.cos(a), z + r * math.sin(a))) for y, z, r in circles
             for a in (math.tau * i / 48 for i in range(48))]
    cloud.sort(key=lambda p: (round(p.x, 6), round(p.y, 6)))

    def half(points):
        out = []
        for p in points:
            while len(out) > 1 and (out[-1] - out[-2]).cross(p - out[-1]) <= 1e-9:
                out.pop()
            out.append(p)
        return out[:-1]

    loop = (half(cloud) + half(cloud[::-1]))[::-1]      # clockwise seen from +X
    start = max(range(len(loop)), key=lambda i: (loop[i].x if loop[i].y < min(p.y for p in loop) + 1e-3 else -99))
    loop = loop[start:] + loop[:start + 1]
    lengths = [0.0]
    for a, b in zip(loop, loop[1:]):
        lengths.append(lengths[-1] + (b - a).length)
    total = lengths[-1]

    def at(s):
        s %= total
        for i in range(len(loop) - 1):
            if s <= lengths[i + 1] + 1e-9:
                span = lengths[i + 1] - lengths[i]
                return loop[i].lerp(loop[i + 1], (s - lengths[i]) / span if span > 1e-9 else 0)
        return loop[-1].copy()

    def frame(s):
        tangent = (at(s + 0.05) - at(s - 0.05)).normalized()
        return at(s), tangent, Vector((-tangent.y, tangent.x))

    return total, frame, pitches


def belt(node, side, x0, x1, circles, pitch=0.34):
    """Chunky belt with modelled pads.

    UV holds (across 0..1, metres along the belt). The travel channel holds the
    (forward, up) direction the pads move when driving forward, times the pad
    pitch: a shader can slide every vertex by travel * (fract(distance / pitch) - 0.5)
    and the pads roll seamlessly, since each one lands on its neighbour."""
    circles = [(y, z, r + BELT) for y, z, r in circles]
    rough, _, _ = _belt_path(circles, 1)
    pitches = round(rough / pitch)
    total, frame, _ = _belt_path(circles, pitches)
    step = total / pitches
    stations = ((0.0, 0.0), (0.22, 0.0), (0.34, PAD_HEIGHT), (0.88, PAD_HEIGHT))
    inner_x, outer_x = sorted((x0, x1))

    def quad(points, uvs, travel, normal, colour):
        base = len(node.verts)
        node.verts += [Vector((x * side, y, z)) for x, y, z in points]
        normals = [Vector((n.x * side, n.y, n.z)) for n in normal]
        fan = [(0, i, i + 1) for i in range(1, len(points) - 1)]
        for a, b, c in fan:
            face = (node.verts[base + b] - node.verts[base + a]).cross(node.verts[base + c] - node.verts[base + a])
            order = (a, b, c) if face.dot(normals[a] + normals[b] + normals[c]) >= 0 else (a, c, b)
            node.tris.append(Triangle([base + k for k in order], [normals[k] for k in order], [uvs[k] for k in order],
                                      [travel[k] for k in order], colour, False))

    for index in range(pitches):
        line = []
        for part, height in (*stations, (1.0, 0.0)):
            s = (index + part) * step
            centre, tangent, out = frame(s)
            line.append((s, height, centre + out * height, tangent, out))
        travel = [tuple(t * step) for _, _, _, t, _ in line]
        colours = (LINK, RUBBER, PAD, RUBBER)
        inset = 0.03
        for k, ((s0, h0, p0, t0, o0), (s1, h1, p1, t1, o1), colour) in enumerate(zip(line, line[1:], colours)):
            i0, i1 = inset * (h0 > 0), inset * (h1 > 0)
            tilt = (t0 + t1).normalized() * ((h0 - h1) / (s1 - s0))
            n0, n1 = (o0 + tilt).normalized(), (o1 + tilt).normalized()
            quad([(inner_x + i0, *p0), (outer_x - i0, *p0), (outer_x - i1, *p1), (inner_x + i1, *p1)],
                 [(0, s0), (1, s0), (1, s1), (0, s1)], [travel[k], travel[k], travel[k + 1], travel[k + 1]],
                 [Vector((0, *n0)), Vector((0, *n0)), Vector((0, *n1)), Vector((0, *n1))], colour)
        # Edges of the pad (the inner one shows ahead of the hull) and the belt's inner face.
        rim = [(line[0][0], line[0][2] - line[0][4] * BELT, line[0][3], 0)]
        rim += [(s, p, t, inset * (h > 0)) for s, h, p, t, _ in line]
        rim += [(line[-1][0], line[-1][2] - line[-1][4] * BELT, line[-1][3], 0)]
        for x, u, facing in ((outer_x, 1, 1), (inner_x, 0, -1)):
            quad([(x - facing * i, *p) for _, p, _, i in rim], [(u, s) for s, *_ in rim],
                 [tuple(t * step) for _, _, t, _ in rim], [Vector((facing, 0, 0))] * len(rim), RUBBER)
        (s0, a, *_), (s1, b, *_) = rim[0], rim[-1]
        quad([(inner_x, *a), (outer_x, *a), (outer_x, *b), (inner_x, *b)], [(0, s0), (1, s0), (1, s1), (0, s1)],
             [travel[0], travel[0], travel[-1], travel[-1]],
             [Vector((0, *-line[0][4]))] * 2 + [Vector((0, *-line[-1][4]))] * 2, LINK)
    return step


def road_wheel(node, side, x, y, z, r, width, colour, seg=12, sprocket=False):
    """Dished toy wheel; the outer face looks away from the hull."""
    back = x - width
    hub = [(0, r), (width - 0.05, r), (width, r - 0.05), (width, r * 0.76), (width - 0.08, r * 0.66),
           (width - 0.05, r * 0.36), (width + 0.02, r * 0.26)]
    bands = [RUBBER, RUBBER.lit(), RUBBER, colour.lit(), colour, colour.lit(), colour]
    if sprocket:
        bands = [STEEL, STEEL.lit(), STEEL, DARK, colour, colour.lit(), colour]
    node.lathe((back, y, z), (1, 0, 0), hub, bands, seg, flip=side < 0, caps=(True, True))


def running_gear(vehicle, x0, x1, wheels, r, front, rear, colour, drive="rear", pitch=0.34):
    """Both tracks: belt between x0 and x1, road wheels, sprocket and idler as (y, z, r)."""
    ground = r + BELT + PAD_HEIGHT
    circles = [(y, ground, r) for y in wheels] + [front, rear]
    for side, node in zip((-1, 1), vehicle.tracks()):
        belt(node, side, x0, x1, circles, pitch)
        for y in wheels:
            road_wheel(node, side, x1 - 0.02, y, ground, r, 0.24, colour)
        for name, (y, z, radius) in (("front", front), ("rear", rear)):
            road_wheel(node, side, x1 - 0.02, y, z, radius, 0.24, colour, 12, sprocket=name == drive)


def tyre(vehicle, x, y, r, width, colour, seg=20):
    """Pair of fat all-terrain tyres with alternating tread lugs; x is the outer face."""
    lugs = round(seg * 0.75)
    for side, node in zip((-1, 1), (vehicle.nodes["TrackL"], vehicle.nodes["TrackR"])):
        b = 0.09
        profile = [(0, r * 0.62), (0, r - b), (b, r), (width - b, r), (width, r - b), (width, r * 0.64),
                   (width - 0.09, r * 0.56), (width - 0.05, r * 0.28), (width + 0.03, r * 0.2)]
        bands = [RUBBER, RUBBER.lit(), RUBBER, RUBBER.lit(), RUBBER, colour.lit(), colour, colour.lit(), colour]
        node.lathe((x - width, y, r), (1, 0, 0), profile, bands, seg, flip=side < 0)
        for i in range(lugs):
            a = math.tau * (i + 0.5) / (lugs)
            c = Vector((x - width / 2, y + (r - 0.015) * math.cos(a), r + (r - 0.015) * math.sin(a)))
            if c.z < 0.08:
                continue
            lug = Node("lug")
            lug.box(c, (width * 0.86, 0.11, 0.08), PAD, 0.0, rot=(math.degrees(a) - 90, 0, 0))
            base = len(node.verts)
            node.verts += [Vector((v.x * side, v.y, v.z)) for v in lug.verts]
            for tri in lug.tris:
                order = (0, 1, 2) if side > 0 else (2, 1, 0)
                node.tris.append(Triangle([base + tri.v[k] for k in order],
                                          [Vector((tri.n[k].x * side, tri.n[k].y, tri.n[k].z)) for k in order],
                                          [NO_UV] * 3, [(0.0, 0.0)] * 3, tri.paint, False))


def tow_cable(node, points, colour=STEEL, r=0.035):
    """Thick steel cable following the points, with a shackle at both ends."""
    for a, b in zip(points, points[1:]):
        node.cyl(a, b, r, colour, seg=5, bevel=0.0, caps=(False, False))
    for p in (points[0], points[-1]):
        node.box(p, (0.16, 0.16, 0.09), DARK, 0.03)


# --- aircraft surfaces ----------------------------------------------------------
def fin(node, root, tip, thickness, spans, mirror=True):
    """Wing or tail between two (leading edge, trailing edge) chords.

    `spans` is [(fraction where the strip ends, Paint)] from root to tip; the
    leading edge gets the highlight tone. The thickness tapers to the tip."""
    (le0, te0), (le1, te1) = [[Vector(p) for p in chord] for chord in (root, tip)]
    up = (te0 - le0).cross(le1 - le0).normalized()
    rings = []
    for t in [0.0] + [end for end, _ in spans]:
        le, te = le0.lerp(le1, t), te0.lerp(te1, t)
        h = up * thickness * (1 - 0.6 * t) / 2
        rings.append([le, le.lerp(te, 0.1) + h * 0.75, le.lerp(te, 0.45) + h, te, le.lerp(te, 0.45) - h, le.lerp(te, 0.1) - h * 0.75])

    def colour(face):
        band, k = divmod(face.index, 6)
        chosen = spans[min(band, len(spans) - 1)][1]
        return chosen.lit() if k in (0, 5) else chosen

    node.loft(rings, colour, mirror=mirror)


def section(y, wide, top, low, chine, crisp=0.85, x=0.0, count=6):
    """Fuselage ring: two half superellipses that meet in a chine at height `chine`."""
    ring = []
    for i in range(count * 2):
        a = math.pi * i / count
        c, s = math.cos(a), math.sin(a)
        height = (top - chine) if s >= 0 else (chine - low)
        ring.append((x + math.copysign(abs(c) ** crisp, c) * wide, y, chine + math.copysign(abs(s) ** crisp, s) * height))
    return ring


def bomb(node, x, y, z, length, r, colour, tip, mirror=True):
    """Store under a wing: body, coloured nose and cross fins."""
    node.lathe((x, y - length / 2, z), (0, 1, 0), [(0, r * 0.6), (length * 0.12, r), (length * 0.76, r), (length * 0.9, r * 0.7), (length, 0)],
               [DARK, colour, tip, tip], seg=8, mirror=mirror, caps=(True, False))
    for size in ((r * 4.4, length * 0.16, 0.03), (0.03, length * 0.16, r * 4.4)):
        node.box((x, y - length * 0.4, z), size, DARK, 0.0, mirror=mirror)


def jet_nozzle(node, x, y, z, r, length, mirror=True):
    """Petalled exhaust with a glowing throat, pointing backwards from y."""
    node.lathe((x, y, z), (0, -1, 0), [(0, r), (length * 0.4, r * 1.02), (length, r * 0.78), (length, r * 0.66), (length * 0.5, r * 0.6)],
               [STEEL, DARK, STEEL.lit(), SOOT], seg=16, mirror=mirror, cap=AFTERBURNER)


# --- shared details -------------------------------------------------------------
def headlight(node, x, y, z, colour, r=0.1, mirror=True):
    z -= 0.03
    node.box((x, y - 0.06, z), (r * 2.8, 0.22, r * 2.3), colour, 0.05, mirror=mirror)
    node.cyl((x, y + 0.02, z), (x, y + 0.08, z), r, HEADLIGHT, seg=8, bevel=0.02, mirror=mirror)


def taillight(node, x, y, z, mirror=True, size=(0.24, 0.07, 0.11)):
    node.box((x, y, z), size, TAILLIGHT, 0.02, mirror=mirror)


def truck_chassis(vehicle, axles, x, r, colour, dark, seg=14):
    """Heavy 8x8 running gear: ladder frame, eight tyres, mudguards, tanks and jacks."""
    hull = vehicle.nodes["Hull"]
    rear, front = min(axles), max(axles)
    hull.box((0, (front + rear) / 2, r + 0.32), (1.1, front - rear + 2.2, 0.42), dark, 0.05)
    for y in axles:
        tyre(vehicle, x, y, r, 0.46, colour, seg)
        hull.box((0, y, r), (1.7, 0.24, 0.24), dark, 0.04)
        hull.convex([(side, y + dy, z) for side in (x - 0.5, x + 0.02) for dy, z in
                     ((-0.74, r + 0.4), (-0.46, r + 0.68), (0.46, r + 0.68), (0.74, r + 0.4), (0.62, r + 0.38), (-0.62, r + 0.38))],
                    dark, 0.03, mirror=True)


def hatch(node, x, y, z, r, colour, optics=3, face=0):
    """Round hatch with a ring of dark vision blocks."""
    node.cyl((x, y, z - 0.03), (x, y, z + 0.09), r, colour, seg=12, bevel=0.03)
    for i in range(optics):
        a = math.radians(90 + face + (i - (optics - 1) / 2) * 50)
        node.box((x + math.cos(a) * r * 1.05, y + math.sin(a) * r * 1.05, z + 0.05), (0.2, 0.12, 0.15), GLASS, 0.02,
                 rot=(0, 0, math.degrees(a) - 90))


def smoke_launcher(node, x, y, z, colour, count=4, yaw=35, spacing=0.17, mirror=True):
    """Row of stubby grenade tubes pointing outward."""
    a = math.radians(90 - yaw)
    aim = Vector((math.cos(a) * 0.9, math.sin(a) * 0.9, 0.42)).normalized()
    along = Vector((-math.sin(a), math.cos(a), 0))
    for i in range(count):
        p = Vector((x, y, z)) + along * (i - (count - 1) / 2) * spacing
        node.cyl(p, p + aim * 0.3, 0.075, colour, seg=6, bevel=0.02, mirror=mirror)


def machine_gun(node, x, y, z, colour, length=1.0, shield=True):
    """Remote weapon station: pedestal, receiver, barrel, ammo box and sight."""
    node.cyl((x, y, z), (x, y, z + 0.16), 0.2, DARK, seg=8)
    node.box((x, y + 0.02, z + 0.3), (0.2, 0.62, 0.22), DARK, 0.04)
    node.box((x + 0.22, y, z + 0.3), (0.2, 0.34, 0.3), colour, 0.04)
    node.box((x - 0.2, y + 0.05, z + 0.33), (0.18, 0.3, 0.26), colour, 0.04)
    node.box((x - 0.2, y + 0.2, z + 0.34), (0.12, 0.04, 0.14), GLASS, 0.01)
    node.cyl((x, y + 0.3, z + 0.32), (x, y + 0.3 + length, z + 0.32), 0.04, STEEL, seg=6, bevel=0.01)


def slats(node, x, y0, y1, z0, z1, colour, bars=5, posts=3):
    """Standoff bar screen in the YZ plane, on both sides."""
    for i in range(bars):
        z = z0 + (z1 - z0) * (i + 0.5) / bars
        node.box((x, (y0 + y1) / 2, z), (0.07, abs(y1 - y0), 0.055), colour, 0.0, mirror=True)
    for i in range(posts):
        y = y0 + (y1 - y0) * (i + 0.06) / (posts - 0.88)
        node.box((x - 0.05, y, (z0 + z1) / 2), (0.06, 0.07, z1 - z0), colour, 0.0, mirror=True)


def armour_row(node, start, end, count, low, high, depth, colours, tip=0.45, bevel=0.035, gap=0.04, lean=0.0):
    """Row of wedge-nosed reactive armour blocks between two plan points, on both sides.

    The blocks face right of the direction start -> end. `tip` is the height of
    the nose between low and high, `lean` pulls the upper edge inwards."""
    a, b = Vector((*start, 0)), Vector((*end, 0))
    along = (b - a) / count
    out = Vector((along.y, -along.x, 0)).normalized() * -1
    trim = along.normalized() * gap / 2
    nose = low + (high - low) * tip
    for i in range(count):
        p, q = a + along * i + trim, a + along * (i + 1) - trim
        points = []
        for base in (p, q):
            points += [base + out * d + Vector((0, 0, z)) for d, z in
                       ((-0.12, low), (depth * 0.55, low), (depth, nose), (depth * 0.45 - lean, high), (-0.12 - lean, high))]
        node.convex(points, colours[i % len(colours)], bevel, mirror=True)


def antenna(node, x, y, z, height=0.95, pennant=True):
    node.cyl((x, y, z), (x, y, z + 0.14), 0.06, DARK, seg=6, bevel=0.02)
    node.cyl((x, y, z + 0.12), (x, y, z + height), 0.022, DARK, r1=0.014, seg=4, bevel=0.0, caps=(False, True))
    if pennant:
        node.convex([(x + dx, y + dy, z + height - 0.02 + dz) for dx in (-0.015, 0.015)
                     for dy, dz in ((0, 0), (0, -0.3), (-0.5, -0.15))], TEAM, 0.0)


def grille(node, centre, size, bars, colour, along="y"):
    """Engine deck vent: dark well with raised slats."""
    cx, cy, cz = centre
    sx, sy, sz = size
    node.box(centre, size, SOOT, 0.02)
    for i in range(bars):
        t = (i + 0.5) / bars - 0.5
        if along == "y":
            node.box((cx, cy + t * sy, cz + sz / 2), (sx * 0.94, sy / bars * 0.5, 0.05), colour, 0.015)
        else:
            node.box((cx + t * sx, cy, cz + sz / 2), (sx / bars * 0.5, sy * 0.94, 0.05), colour, 0.015)


def barrel(node, muzzle, sections, colour, seg=12):
    """Gun tube along +Y from [(y, r)] sections, ending in a dark bore at the muzzle."""
    x, tip, z = muzzle
    start = sections[0][0]
    profile = [(y - start, r) for y, r in sections]
    r = sections[-1][1]
    profile += [(tip - start - 0.02, r), (tip - start, r * 0.85), (tip - start, r * 0.55), (tip - start - 0.14, r * 0.5)]
    bands = []
    for (t0, r0), (t1, r1) in zip(profile, profile[1:]):
        bands.append(colour.lit() if abs(r1 - r0) > 0.004 and abs(t1 - t0) < 0.12 else colour)
    bands[-1], bands[-2] = SOOT, colour.lit()
    node.lathe((x, start, z), (0, 1, 0), profile, bands, seg, caps=(False, True), cap=SOOT)


def muzzle_brake(node, muzzle, length, r, colour):
    """Chunky two-baffle howitzer brake ending at the muzzle, with a dark core."""
    x, tip, z = muzzle
    node.cyl((x, tip - length, z), (x, tip - 0.04, z), r * 0.62, SOOT, seg=10, bevel=0.0, caps=(False, False))
    for i in range(3):
        y0 = tip - length + i * length * 0.36
        node.cyl((x, y0, z), (x, y0 + length * 0.28, z), r * (1.0 - 0.06 * i), colour, seg=12, bevel=0.04)
    node.cyl((x, tip - 0.05, z), (x, tip - 0.0, z), r * 0.5, SOOT, seg=10, bevel=0.0)
