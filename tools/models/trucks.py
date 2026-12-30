"""The supply truck of a convoy: the same for both sides, told apart by its painted parts."""
from kit import DARK, GLASS, STEEL, TEAM, grille, headlight, paint, taillight, truck_chassis

GREEN = paint("6C7F5C")
PANEL = paint("55684E")
SHADE = paint("3F4C43")
CANVAS = paint("A99C70", edge=1.15)
HOOP = paint("978A60", edge=1.2)
WOOD = paint("8A6A4B")
SACK = paint("C2AD80")

FLOOR, SIDE, TOP = 1.5, 2.16, 3.2  # heights of the bed, its side boards and the cover
BACK, FRONT = -4.1, 1.95


def arch(y, grow=0.0):
    """Section of the canvas cover at one place along the bed."""
    half = [(1.2 + grow, SIDE - 0.1), (1.2 + grow, 2.62), (1.02 + grow, 2.98 + grow), (0.6, TOP - 0.05 + grow), (0.0, TOP + grow)]
    return [(x, y, z) for x, z in half] + [(-x, y, z) for x, z in reversed(half[:-1])]


def truck(v):
    """6x6 cargo truck with a canvas cover over hoops and a square cab."""
    hull = v.node("Hull")
    v.tracks()
    truck_chassis(v, (3.0, -1.55, -3.0), 1.3, 0.58, PANEL, SHADE)
    # Cab: sloping nose, big windscreen, doors with mirrors and steps.
    hull.slab([(4.2, 0.82), (4.24, 1.55), (4.05, 1.72), (3.72, 2.62), (3.45, 2.74), (2.3, 2.74), (2.2, 2.6), (2.2, 1.24), (3.62, 1.24), (3.7, 0.82)], -1.2, 1.2, GREEN, 0.07)
    hull.convex([(x, y, z) for x in (-1.04, 1.04) for y, z in ((4.06, 1.82), (3.81, 2.5), (3.94, 1.8), (3.7, 2.48))], GLASS, 0.02)
    hull.box((0, 3.97, 2.15), (0.09, 0.1, 0.74), GREEN, 0.02, rot=(20, 0, 0))
    hull.box((1.2, 3.0, 2.16), (0.05, 0.94, 0.56), GLASS, 0.02, mirror=True)
    hull.box((1.21, 3.0, 1.55), (0.04, 0.9, 0.44), TEAM, 0.02, mirror=True)
    hull.box((1.21, 2.62, 1.86), (0.06, 0.2, 0.06), STEEL, 0.01, mirror=True)
    hull.box((1.36, 3.78, 2.2), (0.14, 0.1, 0.4), SHADE, 0.03, mirror=True)
    hull.box((0, 4.26, 1.3), (1.3, 0.08, 0.36), SHADE, 0.03)
    for i in range(5):
        hull.box((-0.48 + i * 0.24, 4.31, 1.3), (0.08, 0.04, 0.3), PANEL, 0.01)
    hull.box((0, 4.2, 0.78), (2.4, 0.3, 0.3), PANEL, 0.06)
    hull.box((0, 3.0, 2.77), (1.5, 0.8, 0.06), TEAM, 0.02)
    headlight(hull, 0.9, 4.22, 1.14, SHADE, r=0.11)
    # Spare wheel, exhaust and fuel tank between cab and bed.
    hull.cyl((-0.62, 2.12, 1.86), (-0.62, 2.0, 1.86), 0.5, DARK, seg=14)
    hull.cyl((-0.62, 2.16, 1.86), (-0.62, 2.12, 1.86), 0.22, PANEL, seg=8)
    hull.cyl((0.95, 2.08, 1.2), (0.95, 2.08, 2.9), 0.09, STEEL, seg=8)
    hull.cyl((0.98, 0.0, 0.92), (0.98, 1.4, 0.92), 0.3, PANEL, seg=12, mirror=True)
    for y in (0.3, 1.1):
        hull.cyl((0.98, y - 0.05, 0.92), (0.98, y + 0.05, 0.92), 0.32, SHADE, seg=12, mirror=True)
    # Bed with side boards, stakes and a tailgate.
    length, middle = FRONT - BACK, (FRONT + BACK) / 2
    hull.box((0, middle, FLOOR - 0.1), (2.5, length, 0.2), SHADE, 0.04)
    for z in (FLOOR + 0.14, FLOOR + 0.4):
        hull.box((1.24, middle, z), (0.07, length, 0.22), GREEN if z > FLOOR + 0.2 else PANEL, 0.02, mirror=True)
    for i in range(6):
        hull.box((1.29, BACK + 0.12 + i * (length - 0.24) / 5, FLOOR + 0.24), (0.07, 0.12, 0.62), SHADE, 0.02, mirror=True)
    hull.box((0, BACK, FLOOR + 0.27), (2.46, 0.08, 0.5), GREEN, 0.03)
    hull.box((0, BACK - 0.05, FLOOR + 0.27), (1.1, 0.03, 0.28), TEAM, 0.0)
    hull.box((0, BACK + 0.02, 0.98), (2.3, 0.16, 0.24), SHADE, 0.04)
    taillight(hull, 0.92, BACK - 0.08, 0.99)
    # Canvas that sags between its hoops, open at the back with the load in sight.
    rings = []
    hoops = 6
    for i in range(hoops):
        y = FRONT - 0.03 + (BACK + 0.36 - FRONT) * i / (hoops - 1)
        rings.append(arch(y, 0.025))
        if i < hoops - 1:
            rings.append(arch(y + (BACK + 0.36 - FRONT) / (hoops - 1) / 2, -0.035))
    hull.loft(rings, CANVAS, caps=(True, True))
    for i in range(hoops):
        y = FRONT - 0.03 + (BACK + 0.36 - FRONT) * i / (hoops - 1)
        hull.loft([arch(y - 0.05, 0.05), arch(y + 0.05, 0.05)], HOOP, 0.02)
    hull.box((0, middle + 0.2, TOP + 0.03), (1.0, 2.0, 0.06), TEAM, 0.02)
    hull.box((0, BACK + 0.3, 2.36), (1.9, 0.08, 1.0), DARK, 0.02)
    for x, z, size in ((-0.55, 1.86, 0.66), (0.2, 1.84, 0.62), (0.75, 1.76, 0.46), (-0.2, 2.42, 0.52)):
        hull.box((x, BACK + 0.2, z), (size, 0.3, size * 0.86), WOOD if x < 0.5 else SACK, 0.03)
    grille(hull, (0, 2.4, 2.75), (1.4, 0.24, 0.05), 3, SHADE)


BUILDERS = {"truck": truck}
