"""Defences that a side sets up before a battle: the same for both, told apart by their painted parts."""
import math
import random

from mathutils import Matrix, Vector

from kit import DARK, SOOT, STEEL, TEAM, antenna, barrel, muzzle_brake, paint

BAGS = [paint(code, edge=1.18) for code in ("C9B083", "BBA075", "D3BD93", "AE9469")]
SACK = paint("8B7A56")
IRON = paint("6E5A55", edge=1.45)
RUST = paint("83594A", edge=1.4)
GREEN = paint("66795C")
SHADE = paint("48584C")
WOOD = paint("8A6A4B")
EARTH = paint("7A6250", edge=1.1)
BAG = (0.98, 0.56, 0.36)  # length, depth and height of one bag


def bag(node, centre, yaw, rng, colour=None):
    """One plump sandbag, lying across the direction `yaw` in degrees."""
    x, y, z = centre
    length, depth, height = BAG
    colour = colour or rng.choice(BAGS)
    tilt = 3 if z > 0 else 0
    node.box((x, y, z + height / 2), (length * rng.uniform(0.95, 1.05), depth, height * rng.uniform(0.96, 1.08)), colour, 0.11,
             top=(0.88, 0.78), rot=(rng.uniform(-tilt, tilt), rng.uniform(-tilt, tilt), yaw + rng.uniform(-4, 4)))


def wall(node, path, layers, rng, painted=()):
    """Rows of bags along `path`, a function from metres along the wall to (x, y, yaw), from -half to half of each layer.

    `layers` holds the half length of each row; `painted` lists (row, number) of bags in team colour."""
    for row, half in enumerate(layers):
        count = max(round(2 * half / BAG[0]), 1)
        for i in range(count):
            x, y, yaw = path((i + 0.5) * 2 * half / count - half)
            bag(node, (x, y, row * BAG[2] * 0.9), yaw, rng, TEAM if (row, i) in painted else None)


def beam(node, start, end, side, colour, width=0.25, web=0.07):
    """Steel girder with an I-shaped section."""
    start, end = Vector(start), Vector(end)
    along = (end - start).normalized()
    side = (Vector(side) - along * along.dot(Vector(side))).normalized()
    up = along.cross(side)
    w, t = width / 2, web / 2
    section = [(-w, -w), (w, -w), (w, -w + web), (t, -w + web), (t, w - web), (w, w - web), (w, w), (-w, w), (-w, w - web), (-t, w - web),
               (-t, -w + web), (-w, -w + web)]
    node.loft([[p + side * a + up * b for a, b in section] for p in (start, end)], colour)


def hedgehog(node, x, y, turn, rng, half=1.12):
    """Three crossed girders standing on three of their six ends."""
    frame = Matrix.Rotation(math.radians(turn), 3, "Z") @ Vector((0, 0, 1)).rotation_difference(Vector((1, 1, 1)).normalized()).to_matrix().inverted()
    axes = [frame @ Vector(a) for a in ((1, 0, 0), (0, 1, 0), (0, 0, 1))]
    middle = Vector((x, y, half * axes[0].z + 0.069))
    for i, axis in enumerate(axes):
        side = axes[(i + 1) % 3]
        offset = side * 0.13
        painted = axis * half * 0.62
        beam(node, middle + offset - axis * half, middle + offset + painted, side, rng.choice((IRON, RUST)))
        beam(node, middle + offset + painted, middle + offset + axis * half, side, TEAM)


def sandbags(v):
    hull = v.node("Hull")
    rng = random.Random(4)

    def path(s):
        return s, 0.42 - 0.055 * s * s, -math.degrees(math.atan(0.11 * s))

    def behind(s):
        return s, -0.12 - 0.055 * s * s, -math.degrees(math.atan(0.11 * s))

    wall(hull, path, [3.85, 3.5, 3.0], rng, painted={(2, 1), (2, 4)})
    wall(hull, behind, [3.6, 3.1], rng)
    hull.box((2.1, -0.72, 0.2), (0.8, 0.5, 0.4), GREEN, 0.04, rot=(0, 0, 12))
    hull.box((2.1, -0.72, 0.42), (0.86, 0.56, 0.06), SHADE, 0.02, rot=(0, 0, 12))


def traps(v):
    hull = v.node("Hull")
    rng = random.Random(7)
    for x, y, turn in ((-3.3, 0.62, 10), (-1.15, 0.8, 75), (1.15, 0.72, 35), (3.3, 0.66, 100), (-2.2, -0.85, 50), (0, -0.8, 5), (2.2, -0.88, 80)):
        hedgehog(hull, x, y, turn, rng)


def nest(v):
    hull = v.node("Hull")
    rng = random.Random(11)
    radius = 1.68

    def ring(s):
        a = s / radius
        return radius * math.sin(a), radius * math.cos(a), -math.degrees(a)

    wall(hull, ring, [4.35, 4.1, 3.4], rng, painted={(2, 2), (2, 4)})
    hull.lathe((0, 0, 0), (0, 0, 1), [(0, 1.5), (0.06, 1.45), (0.06, 0.0001)], [EARTH, EARTH], seg=16, caps=(False, False))
    for x, y, yaw in ((-0.85, -0.75, 20), (0.9, -0.7, -35)):
        hull.box((x, y, 0.2), (0.7, 0.42, 0.34), GREEN, 0.04, rot=(0, 0, yaw))
        hull.box((x, y, 0.38), (0.74, 0.46, 0.05), SHADE, 0.02, rot=(0, 0, yaw))
    hull.cyl((0, 0, 0.05), (0, 0, 0.95), 0.13, STEEL, seg=10)
    for a in (90, 210, 330):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        hull.cyl((x * 0.75, y * 0.75, 0.08), (0, 0, 0.7), 0.055, STEEL, seg=6)
    antenna(hull, 1.35, -0.9, 0.95, height=1.5)

    turret = v.node("Turret", (0, 0, 0.95))
    turret.cyl((0, 0, 0.9), (0, 0, 1.12), 0.24, DARK, seg=12)
    turret.box((0, 0, 1.2), (0.34, 0.5, 0.16), SHADE, 0.04)
    # A shield with a slit for the gun, bent back at both sides.
    turret.box((0.46, 0.52, 1.52), (0.6, 0.07, 0.86), GREEN, 0.02, top=(0.86, 1), mirror=True)
    turret.box((0.86, 0.36, 1.5), (0.42, 0.06, 0.74), SHADE, 0.02, top=(0.7, 1), rot=(0, 0, -48), mirror=True)
    turret.box((0, 0.5, 1.88), (0.5, 0.07, 0.16), GREEN, 0.02)
    turret.box((0.46, 0.565, 1.62), (0.34, 0.03, 0.2), TEAM, 0.0, mirror=True)
    turret.box((-0.42, -0.02, 1.44), (0.36, 0.5, 0.34), SHADE, 0.05)

    tip = (0, 2.3, 1.5)
    gun = v.node("Gun", (0, 0.1, 1.5), "Turret")
    gun.box((0, 0.02, 1.5), (0.24, 0.95, 0.26), DARK, 0.05)
    gun.box((0, -0.52, 1.46), (0.34, 0.1, 0.2), STEEL, 0.03)
    barrel(gun, tip, [(0.45, 0.1), (1.35, 0.1), (1.4, 0.062), (2.05, 0.055), (2.08, 0.09)], STEEL, seg=10)
    v.empty("Muzzle", tip, "Gun")


def at_gun(v):
    """Turns all the way round on a three-legged mount, so it can follow what drives past it."""
    hull = v.node("Hull")
    rng = random.Random(23)
    hull.cyl((0, 0, 0.12), (0, 0, 0.62), 0.5, SHADE, seg=16)
    hull.cyl((0, 0, 0.0), (0, 0, 0.14), 0.72, DARK, seg=16)
    for a in (90, 215, 325):
        x, y = math.cos(math.radians(a)), math.sin(math.radians(a))
        reach = 1.35 if a == 90 else 2.15
        hull.convex([(x * d + side * -y * w, y * d + side * x * w, z) for side in (-1, 1)
                     for d, w, z in ((0.3, 0.2, 0.52), (0.3, 0.2, 0.2), (reach, 0.11, 0.2), (reach, 0.11, 0.06))], GREEN, 0.04)
        hull.box((x * reach, y * reach, 0.1), (0.62, 0.42, 0.2), DARK, 0.04, rot=(0, 0, a + 90))
    # A low parapet in front, shells and a crate at the back.
    def parapet(s):
        a = s / 2.35
        return 2.05 * math.sin(a), 0.42 + 1.95 * math.cos(a), -math.degrees(a)

    wall(hull, parapet, [2.95, 2.3], rng, painted={(1, 0), (1, 4)})
    hull.box((-1.25, -0.75, 0.22), (0.62, 1.15, 0.4), WOOD, 0.04, rot=(0, 0, 14))
    for i in range(3):
        x = 1.05 + i * 0.24
        hull.cyl((x, -1.05, 0.13), (x, -0.4, 0.13), 0.1, SACK, seg=8)
        hull.cyl((x, -0.4, 0.13), (x, -0.08, 0.13), 0.085, STEEL, r1=0.02, seg=8)

    turret = v.node("Turret", (0, 0, 0.62))
    turret.cyl((0, 0, 0.56), (0, 0, 0.78), 0.62, DARK, seg=18)
    turret.convex([(x, y, z) for x in (0.3, 0.46) for y, z in ((-0.42, 0.74), (0.36, 0.74), (0.3, 1.42), (-0.16, 1.42))], GREEN, 0.04, mirror=True)
    # The shield leans back; its wings are bent.
    lean = 0.24
    turret.convex([(x, y - (z - 0.7) * lean, z) for y in (0.62, 0.69) for x, z in ((0.24, 0.72), (1.12, 0.72), (1.12, 1.62), (0.86, 1.86), (0.24, 1.86))],
                  GREEN, 0.02, mirror=True)
    turret.convex([(x, y - (z - 0.7) * lean, z) for dy in (0, 0.07) for x, y, z in ((1.1, 0.62 + dy, 0.76), (1.1, 0.62 + dy, 1.6), (1.62, 0.2 + dy, 0.86), (1.62, 0.2 + dy, 1.42))],
                  SHADE, 0.02, mirror=True)
    turret.box((0, 0.5, 1.8), (0.52, 0.07, 0.2), GREEN, 0.02, rot=(13, 0, 0))
    turret.box((0.7, 0.51, 1.3), (0.5, 0.03, 0.26), TEAM, 0.0, rot=(13.5, 0, 0), mirror=True)
    turret.box((-0.62, 0.0, 1.5), (0.18, 0.4, 0.26), DARK, 0.04)
    turret.box((-0.62, -0.42, 0.98), (0.4, 0.34, 0.1), WOOD, 0.03)
    antenna(turret, 1.3, 0.05, 1.0, height=1.3, pennant=False)

    tip = (0, 4.15, 1.28)
    gun = v.node("Gun", (0, 0.1, 1.28), "Turret")
    gun.box((0, -0.45, 1.28), (0.5, 0.95, 0.46), SHADE, 0.06)
    gun.box((0, -0.98, 1.28), (0.36, 0.16, 0.34), DARK, 0.04)
    gun.cyl((0, 0.0, 1.56), (0, 1.15, 1.54), 0.1, STEEL, seg=10)
    barrel(gun, (0, 3.6, 1.28), [(-0.05, 0.25), (0.9, 0.23), (0.93, 0.16), (2.3, 0.135), (3.5, 0.115), (3.52, 0.12)], GREEN)
    muzzle_brake(gun, tip, 0.62, 0.23, SHADE)
    v.empty("Muzzle", tip, "Gun")


BUILDERS = {"sandbags": sandbags, "traps": traps, "nest": nest, "at_gun": at_gun}
