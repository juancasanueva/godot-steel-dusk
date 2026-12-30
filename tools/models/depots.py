"""The fuel store that a raid is after: the same for both sides, told apart by its painted parts."""
import math

from kit import DARK, STEEL, TEAM, paint

CONCRETE = paint("8C8690", edge=1.15)
KERB = paint("77717D", edge=1.2)
SHELL = paint("CFC8BC", edge=1.12)
ROOF = paint("B9B1A6", edge=1.15)
SEAM = paint("A39B93", edge=1.15)
PIPE = paint("C8893A", edge=1.25)
VALVE = paint("B4402F", edge=1.3)
GREEN = paint("66795C")
SHADE = paint("48584C")
WARNING = paint("E0A92E", edge=1.15)


def ring(node, centre, radius, z, height, colour, seg):
    """A band that lies a little proud of a tank."""
    x, y = centre
    node.lathe((x, y, z), (0, 0, 1), [(0, radius), (0, radius + 0.05), (height, radius + 0.05), (height, radius)], colour, seg, caps=(False, False))


def barrel_drum(node, x, y, colour):
    node.cyl((x, y, 0.2), (x, y, 1.02), 0.29, colour, seg=10)
    for z in (0.46, 0.76):
        node.cyl((x, y, z - 0.03), (x, y, z + 0.03), 0.315, SHADE, seg=10, bevel=0.01)


def fuel_store(v):
    """A tall tank with a ladder and a lying one beside it, joined by pipes, on a slab with a kerb."""
    hull = v.node("Hull")
    hull.box((0, 0, 0.1), (6.6, 6.0, 0.2), CONCRETE, 0.04)
    for x in (-3.2, 3.2):
        hull.box((x, 0, 0.25), (0.2, 6.0, 0.3), KERB, 0.03)
    for y in (-2.9, 2.9):
        hull.box((0, y, 0.25), (6.2, 0.2, 0.3), KERB, 0.03)

    # The tall tank: plates in rows, a painted band and a cone for a roof.
    tall, radius, seg = (-0.95, -0.55), 1.95, 28
    x, y = tall
    hull.cyl((x, y, 0.2), (x, y, 0.42), radius + 0.14, KERB, seg=seg)
    hull.cyl((x, y, 0.4), (x, y, 4.0), radius, SHELL, seg=seg, bevel=0.05)
    for z in (1.18, 1.98):
        ring(hull, tall, radius, z, 0.07, SEAM, seg)
    ring(hull, tall, radius, 2.6, 0.75, TEAM, seg)
    hull.lathe((x, y, 3.98), (0, 0, 1), [(0, radius + 0.08), (0.1, radius + 0.08), (0.52, 0.45), (0.56, 0.0001)], [SEAM, ROOF, ROOF], seg, caps=(True, False))
    hull.cyl((x, y, 4.46), (x, y, 4.72), 0.32, STEEL, seg=12)
    hull.cyl((x + 0.9, y + 0.5, 4.2), (x + 0.9, y + 0.5, 4.6), 0.12, VALVE, seg=8)
    # Railing round the roof.
    posts = 14
    for i in range(posts):
        a = math.tau * i / posts
        px, py = x + math.cos(a) * radius, y + math.sin(a) * radius
        hull.box((px, py, 4.3), (0.07, 0.07, 0.5), STEEL, 0.0, rot=(0, 0, math.degrees(a)))
        b = a + math.tau / posts / 2
        hull.box((x + math.cos(b) * radius * 0.975, y + math.sin(b) * radius * 0.975, 4.54), (0.06, 2 * radius * math.sin(math.pi / posts), 0.06), STEEL, 0.0, rot=(0, 0, math.degrees(b)))
    # Ladder with a cage at the front.
    for side in (-1, 1):
        hull.box((x + side * 0.24, y + radius + 0.16, 2.35), (0.07, 0.07, 4.2), WARNING, 0.0)
    for i in range(11):
        hull.box((x, y + radius + 0.16, 0.6 + i * 0.36), (0.44, 0.05, 0.06), WARNING, 0.0)

    # The lying tank on its saddles.
    lx, lz, small = 2.25, 1.32, 0.78
    hull.lathe((lx, -2.35, lz), (0, 1, 0), [(0, 0.0001), (0.05, 0.5), (0.22, small), (3.18, small), (3.35, 0.5), (3.4, 0.0001)], SHELL, 18, caps=(False, False))
    for start in (-1.72, 0.3):
        hull.lathe((lx, start, lz), (0, 1, 0), [(0, small), (0, small + 0.04), (0.34, small + 0.04), (0.34, small)], TEAM, 18, caps=(False, False))
        hull.convex([(lx + sx * w, start + 0.17 + sy * 0.16, z) for sx in (-1, 1) for sy in (-1, 1) for w, z in ((0.72, 0.2), (0.5, 1.0))], SHADE, 0.03)
    hull.cyl((lx, -0.6, lz + small - 0.05), (lx, -0.6, lz + small + 0.2), 0.24, STEEL, seg=10)

    # Pipes from tank to tank and out to the pump.
    hull.cyl((x + radius - 0.1, 0.35, 0.72), (lx, 0.35, 0.72), 0.12, PIPE, seg=8)
    hull.cyl((0.95 + 0.38, 0.35, 0.72), (0.95 + 0.38, 2.2, 0.72), 0.12, PIPE, seg=8)
    hull.cyl((0.95 + 0.38, 0.35, 0.55), (0.95 + 0.38, 0.35, 1.08), 0.1, DARK, seg=8)
    hull.cyl((0.95 + 0.38, 0.35, 1.06), (0.95 + 0.38, 0.35, 1.13), 0.26, VALVE, seg=12)
    # Pump house with a hose reel.
    hull.box((1.9, 2.2, 0.78), (1.5, 0.95, 1.16), GREEN, 0.06)
    hull.box((1.9, 2.2, 1.4), (1.62, 1.07, 0.1), SHADE, 0.03)
    hull.box((1.9, 2.69, 0.86), (1.1, 0.04, 0.5), WARNING, 0.0)
    for i in range(3):
        hull.box((1.52 + i * 0.38, 2.715, 0.86), (0.15, 0.04, 0.5), DARK, 0.0)
    # Drums at the other corner.
    for dx, dy, colour in ((-2.6, 2.3, VALVE), (-1.95, 2.4, GREEN), (-2.75, 1.68, GREEN)):
        barrel_drum(hull, dx, dy, colour)


BUILDERS = {"fuel_store": fuel_store}
