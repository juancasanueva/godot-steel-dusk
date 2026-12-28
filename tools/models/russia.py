"""Russian ground vehicles: dark warm khaki with brown-grey second tone."""
from kit import (DARK, GLASS, SOOT, STEEL, TEAM, antenna, armour_row, barrel, grille, hatch, headlight,
                 machine_gun, muzzle_brake, paint, running_gear, slats, smoke_launcher, taillight, truck_chassis, tyre)

KHAKI = paint("66703A")
OLIVE = paint("535C33")
BROWN = paint("625444")
SHADE = paint("3A392E")


def fuel_drums(hull, y, z, r=0.27, half=1.25):
    """Two transverse drums on brackets across the stern."""
    for side in (-1, 1):
        x0, x1 = sorted((side * 0.06, side * half))
        hull.cyl((x0, y, z), (x1, y, z), r, OLIVE, seg=12, bevel=0.05)
        for t in (0.28, 0.72):
            x = x0 + (x1 - x0) * t
            hull.cyl((x - 0.035, y, z), (x + 0.035, y, z), r + 0.025, BROWN, seg=12, bevel=0.0)


def t90m(v):
    hull = v.node("Hull")
    running_gear(v, 1.04, 1.62, [2.12, 1.24, 0.36, -0.52, -1.4, -2.28], 0.39,
                 front=(2.92, 0.76, 0.27), rear=(-3.02, 0.76, 0.3), colour=OLIVE)
    hull.slab([(3.1, 0.75), (2.6, 0.45), (-3.1, 0.45), (-3.35, 0.75), (-3.35, 1.2), (3.1, 1.2)], -1.04, 1.04, SHADE)
    # Low hull with a pointed nose and a long sloped glacis.
    hull.slab([(3.44, 1.02), (3.4, 1.1), (1.75, 1.48), (-3.3, 1.5), (-3.42, 1.05)], -1.64, 1.64, KHAKI, 0.06)
    for x in (0.4, 1.12):
        for y, z in ((2.72, 1.31), (2.08, 1.45)):
            hull.box((x, y, z), (0.66, 0.56, 0.12), (BROWN, OLIVE)[x > 1], 0.04, rot=(-13, 0, 0), mirror=True)
    # Reactive armour skirts, slat screen at the engine.
    for i in range(4):
        hull.convex([(x, 2.62 - i * 1.0 + dy, z) for dy in (-0.47, 0.47) for x, z in
                     ((1.6, 0.6), (1.76, 0.62), (1.86, 0.95), (1.76, 1.4), (1.6, 1.44))], (KHAKI, BROWN)[i % 2], 0.045, mirror=True)
    hull.box((1.66, -2.35, 1.12), (0.08, 1.75, 0.62), OLIVE, 0.03, mirror=True)
    slats(hull, 1.84, -1.45, -3.3, 0.62, 1.42, STEEL)
    hull.box((1.44, -0.9, 1.56), (0.36, 3.6, 0.14), OLIVE, 0.04, mirror=True)
    hull.box((1.44, 1.75, 1.54), (0.36, 1.3, 0.12), BROWN, 0.04, mirror=True)
    hatch(hull, 0, 2.02, 1.44, 0.32, OLIVE)
    grille(hull, (0, -2.95, 1.52), (2.1, 0.55, 0.06), 4, OLIVE)
    grille(hull, (0, -2.15, 1.52), (1.7, 0.4, 0.06), 3, OLIVE)
    fuel_drums(hull, -3.62, 1.42)
    hull.cyl((-1.1, -3.5, 0.86), (1.1, -3.5, 0.86), 0.13, BROWN, seg=8)
    headlight(hull, 1.2, 3.12, 1.3, SHADE)
    taillight(hull, 1.5, -3.44, 1.36)

    y0 = 0.15
    turret = v.node("Turret", (0, y0, 1.48))
    turret.cyl((0, y0, 1.42), (0, y0, 1.62), 1.16, DARK, seg=18)
    # Low, rounded cast-like core.
    turret.lathe((0, y0, 1.58), (0, 0, 1), [(0, 1.18), (0.2, 1.3), (0.46, 1.18), (0.62, 0.86), (0.66, 0.0001)],
                 [OLIVE, OLIVE, KHAKI, KHAKI], seg=18, caps=(True, False))
    # Relikt blocks: a swept arrow front, then square bricks round the sides.
    armour_row(turret, (0.5, y0 + 1.5), (1.42, y0 + 0.52), 3, 1.62, 2.14, 0.42, (KHAKI, BROWN, KHAKI), lean=0.12)
    armour_row(turret, (0.42, y0 + 1.02), (1.12, y0 + 0.36), 2, 2.08, 2.3, 0.2, (BROWN, OLIVE), tip=0.3, lean=0.05)
    armour_row(turret, (1.38, y0 + 0.42), (1.36, y0 - 0.94), 3, 1.66, 2.14, 0.24, (BROWN, KHAKI, BROWN), lean=0.1)
    # Separate bustle with its own cage.
    turret.convex([(x, y, z) for x in (-1.02, 1.02) for y, z in ((y0 - 0.9, 1.66), (y0 - 0.9, 2.18), (y0 - 2.1, 2.16), (y0 - 2.18, 1.7))], OLIVE, 0.06)
    for z in (1.74, 1.88, 2.02, 2.16):
        turret.box((0, y0 - 2.4, z), (2.5, 0.06, 0.055), STEEL, 0.0)
        turret.box((1.24, y0 - 1.7, z), (0.06, 1.4, 0.055), STEEL, 0.0, mirror=True)
    for x in (1.24, 0.42):
        turret.box((x, y0 - 2.36, 1.95), (0.07, 0.07, 0.55), STEEL, 0.0, mirror=True)
    turret.box((0, y0 - 1.52, 2.19), (1.55, 0.8, 0.06), TEAM, 0.02)
    # Sights, hatches, Kord station.
    turret.box((0.6, y0 + 0.62, 2.3), (0.42, 0.5, 0.3), BROWN, 0.05)
    turret.box((0.6, y0 + 0.88, 2.32), (0.28, 0.05, 0.17), GLASS, 0.01)
    hatch(turret, 0.52, y0 - 0.35, 2.2, 0.36, BROWN)
    hatch(turret, -0.55, y0 - 0.3, 2.2, 0.36, BROWN, optics=2)
    turret.cyl((0.05, y0 - 0.62, 2.18), (0.05, y0 - 0.62, 2.42), 0.17, SHADE, seg=10)
    turret.box((0.05, y0 - 0.62, 2.53), (0.32, 0.32, 0.26), OLIVE, 0.06)
    turret.box((0.05, y0 - 0.45, 2.54), (0.2, 0.04, 0.15), GLASS, 0.01)
    machine_gun(turret, 0.52, y0 + 0.08, 2.24, OLIVE, length=0.9)
    smoke_launcher(turret, 1.3, y0 - 1.02, 2.2, SHADE, count=3, yaw=60)
    antenna(turret, -0.9, y0 - 1.95, 2.12)

    tip = (0, 6.1, 1.9)
    gun = v.node("Gun", (0, 1.05, 1.9), "Turret")
    gun.convex([(x, y, z) for x in (-0.36, 0.36) for y, z in ((1.0, 1.64), (1.0, 2.2), (1.55, 2.12), (1.95, 2.0), (1.95, 1.78), (1.6, 1.64))], BROWN, 0.05)
    barrel(gun, tip, [(1.9, 0.185), (2.3, 0.18), (2.32, 0.145), (3.75, 0.14), (3.83, 0.21), (4.5, 0.21), (4.58, 0.135), (5.9, 0.125), (5.92, 0.15)], KHAKI)
    v.empty("Muzzle", tip, "Gun")
    v.empty("Exhaust", (-1.7, -2.4, 1.35))


def t14(v):
    hull = v.node("Hull")
    running_gear(v, 1.06, 1.68, [2.95, 2.05, 1.15, 0.25, -0.65, -1.55, -2.45], 0.39,
                 front=(3.78, 0.86, 0.29), rear=(-3.42, 0.8, 0.31), colour=OLIVE)
    hull.slab([(4.0, 0.85), (3.4, 0.47), (-3.6, 0.47), (-4.0, 0.85), (-4.0, 1.35), (4.0, 1.35)], -1.06, 1.06, SHADE)
    hull.slab([(4.36, 1.12), (4.32, 1.24), (2.35, 1.72), (-2.4, 1.76), (-2.6, 1.86), (-4.2, 1.84), (-4.32, 1.15)], -1.7, 1.7, KHAKI, 0.07)
    # Crew capsule in the bow with three hatches in front of the turret.
    hull.convex([(x, y, z) for x, y, z in ((-1.1, 3.4, 1.42), (1.1, 3.4, 1.42), (-1.25, 1.7, 1.7), (1.25, 1.7, 1.7),
                                           (-0.95, 3.0, 1.66), (0.95, 3.0, 1.66), (-1.05, 1.75, 1.88), (1.05, 1.75, 1.88))], OLIVE, 0.05)
    for x in (-0.62, 0.62):
        hatch(hull, x, 2.2, 1.82, 0.36, BROWN)
    # Tall armoured skirts for two thirds, slats at the back.
    for i in range(5):
        y = 3.5 - i * 1.16
        hull.convex([(x, y + dy, z) for dy in (-0.55, 0.55) for x, z in
                     ((1.66, 0.55), (1.86, 0.58), (1.96, 1.05), (1.86, 1.62), (1.66, 1.72))], (KHAKI, BROWN)[i % 2], 0.05, mirror=True)
    hull.box((1.7, -3.2, 1.14), (0.08, 1.9, 0.66), OLIVE, 0.03, mirror=True)
    slats(hull, 1.88, -2.35, -4.15, 0.74, 1.66, STEEL)
    hull.box((1.95, 0.02, 1.32), (0.05, 1.0, 0.24), TEAM, 0.0, mirror=True)
    grille(hull, (0.75, -3.3, 1.86), (1.0, 1.2, 0.06), 5, OLIVE)
    grille(hull, (-0.75, -3.3, 1.86), (1.0, 1.2, 0.06), 5, OLIVE)
    hull.box((0, -4.34, 1.5), (2.2, 0.16, 0.5), BROWN, 0.05)
    headlight(hull, 1.35, 3.95, 1.46, SHADE, r=0.11)
    taillight(hull, 1.5, -4.34, 1.6)

    y0 = -0.45
    turret = v.node("Turret", (0, y0, 1.78))
    turret.cyl((0, y0, 1.7), (0, y0, 1.92), 1.2, DARK, seg=18)
    # Tall faceted shell: a high box with chined shoulders behind a blunt arrow nose.
    sections = ((1.9, 0.44, 0.5, 0.36, 1.98, 2.2, 2.42), (0.95, 1.08, 1.34, 0.86, 1.92, 2.3, 2.92), (-1.15, 1.18, 1.46, 0.98, 1.92, 2.34, 2.98),
                (-1.3, 1.0, 1.2, 0.86, 1.94, 2.36, 2.84), (-2.55, 0.94, 1.1, 0.8, 2.0, 2.36, 2.76))
    turret.loft([[(-low, y0 + y, z0), (low, y0 + y, z0), (mid, y0 + y, z1), (top, y0 + y, z2), (-top, y0 + y, z2), (-mid, y0 + y, z1)]
                 for y, low, mid, top, z0, z1, z2 in sections], KHAKI, 0.06)
    # Stepped cheek plates.
    turret.convex([(x, y0 + y, z) for x, y, z in ((0.44, 2.12, 2.2), (1.4, 1.12, 2.24), (1.56, 0.05, 2.3), (0.4, 1.62, 2.62), (0.98, 0.95, 2.84),
                                                  (1.12, 0.05, 2.9), (0.46, 1.9, 1.94), (1.26, 1.0, 1.9), (1.36, 0.05, 1.9), (0.3, 0.3, 2.3))], OLIVE, 0.05, mirror=True)
    turret.box((0, y0 - 1.92, 2.83), (1.35, 0.95, 0.06), TEAM, 0.02, rot=(3.7, 0, 0))
    # Panoramic sight tower with the machine gun on top: the tallest point.
    turret.cyl((0.45, y0 - 0.45, 2.93), (0.45, y0 - 0.45, 3.15), 0.28, SHADE, seg=12)
    turret.box((0.45, y0 - 0.45, 3.27), (0.5, 0.56, 0.32), BROWN, 0.07)
    turret.box((0.45, y0 - 0.15, 3.28), (0.3, 0.05, 0.18), GLASS, 0.01)
    turret.box((0.78, y0 - 0.4, 3.31), (0.14, 0.62, 0.18), DARK, 0.03)
    turret.cyl((0.78, y0 - 0.12, 3.33), (0.78, y0 + 0.75, 3.33), 0.04, STEEL, seg=6, bevel=0.01)
    turret.box((-0.4, y0 + 0.42, 3.05), (0.46, 0.6, 0.3), BROWN, 0.05)
    turret.box((-0.4, y0 + 0.73, 3.07), (0.3, 0.05, 0.17), GLASS, 0.01)
    # Active protection: thick tubes low on the cheeks, sensor panels.
    for i in range(4):
        turret.cyl((1.14 + i * 0.09, y0 + 0.92 - i * 0.24, 1.98), (1.36 + i * 0.09, y0 + 1.22 - i * 0.24, 2.0), 0.09, SHADE, seg=8, bevel=0.02, mirror=True)
    turret.box((1.25, y0 - 0.6, 2.66), (0.08, 0.5, 0.26), GLASS, 0.03, rot=(0, -37, 0), mirror=True)
    antenna(turret, -0.55, y0 - 2.35, 2.74)
    antenna(turret, 0.55, y0 - 2.35, 2.74, pennant=False)

    tip = (0, 6.55, 2.26)
    gun = v.node("Gun", (0, 0.95, 2.26), "Turret")
    gun.convex([(x, y, z) for x in (-0.36, 0.36) for y, z in ((0.9, 1.98), (0.9, 2.56), (1.5, 2.48), (1.95, 2.36), (1.95, 2.12), (1.55, 1.98))], BROWN, 0.05)
    barrel(gun, tip, [(1.9, 0.2), (2.8, 0.19), (2.84, 0.16), (6.3, 0.13), (6.32, 0.16)], KHAKI)
    v.empty("Muzzle", tip, "Gun")
    v.empty("Exhaust", (1.8, -3.6, 1.3))


def bmp3(v):
    hull = v.node("Hull")
    running_gear(v, 1.04, 1.54, [2.15, 1.32, 0.49, -0.34, -1.17, -2.0], 0.34,
                 front=(2.9, 0.78, 0.26), rear=(-2.8, 0.74, 0.28), colour=OLIVE)
    hull.slab([(3.2, 0.9), (2.4, 0.45), (-3.1, 0.45), (-3.4, 0.8), (-3.4, 1.2), (3.2, 1.2)], -1.02, 1.02, SHADE)
    # Boat bow: the hull narrows to a point in plan and in profile.
    def ring(y, wide, low, mid, high, roof):
        return [(-wide, y, low), (wide, y, low), (wide, y, mid), (roof, y, high), (-roof, y, high), (-wide, y, mid)]
    hull.loft([ring(3.56, 1.0, 1.14, 1.22, 1.3, 0.92), ring(3.1, 1.36, 1.06, 1.26, 1.42, 1.24), ring(1.5, 1.6, 1.04, 1.42, 1.66, 1.38),
               ring(-1.6, 1.6, 1.04, 1.42, 1.68, 1.38), ring(-1.8, 1.6, 1.04, 1.48, 1.82, 1.38), ring(-3.45, 1.58, 1.04, 1.48, 1.8, 1.34),
               ring(-3.58, 1.5, 1.14, 1.44, 1.7, 1.28)], KHAKI, 0.055)
    for i in range(6):
        hull.box((1.61, 2.35 - i * 1.02, 1.0), (0.09, 0.98, 0.5), (KHAKI, BROWN)[i % 2], 0.03, mirror=True)
    # Folded trim vane on the bow and three front hatches.
    hull.box((0, 2.86, 1.5), (2.0, 0.85, 0.07), BROWN, 0.03, rot=(-8.5, 0, 0))
    for x in (-0.92, 0, 0.92):
        hatch(hull, x, 1.86, 1.62, 0.3, OLIVE, optics=1 if x else 3)
    hull.box((0, -2.75, 1.86), (1.5, 1.2, 0.09), OLIVE, 0.03)
    grille(hull, (1.08, -2.6, 1.83), (0.5, 1.2, 0.07), 5, BROWN)
    grille(hull, (-1.08, -2.6, 1.83), (0.5, 1.2, 0.07), 5, BROWN)
    hull.box((1.61, -0.6, 1.3), (0.03, 1.4, 0.2), TEAM, 0.0, mirror=True)
    hull.box((0.8, -3.62, 1.32), (0.9, 0.14, 0.5), OLIVE, 0.05, mirror=True)
    headlight(hull, 1.12, 3.2, 1.5, SHADE)
    taillight(hull, 1.4, -3.6, 1.6)

    y0 = 0.0
    turret = v.node("Turret", (0, y0, 1.68))
    turret.cyl((0, y0, 1.6), (0, y0, 1.74), 1.18, DARK, seg=20)
    turret.lathe((0, y0, 1.72), (0, 0, 1), [(0, 1.2), (0.08, 1.24), (0.42, 1.0), (0.54, 0.82), (0.56, 0.0001)],
                 [BROWN, KHAKI, KHAKI.lit(), KHAKI], seg=20, caps=(True, False))
    # Arched spaced armour across the front.
    armour_row(turret, (0.62, y0 + 1.1), (1.24, y0 + 0.3), 2, 1.76, 2.08, 0.16, (OLIVE, BROWN), tip=0.3, lean=0.22)
    hatch(turret, 0.44, y0 - 0.2, 2.27, 0.33, BROWN)
    hatch(turret, -0.44, y0 - 0.2, 2.27, 0.33, BROWN, optics=2)
    turret.box((0.5, y0 + 0.44, 2.36), (0.36, 0.42, 0.26), BROWN, 0.05)
    turret.box((0.5, y0 + 0.66, 2.38), (0.24, 0.05, 0.15), GLASS, 0.01)
    turret.box((-0.5, y0 + 0.42, 2.33), (0.3, 0.34, 0.2), OLIVE, 0.04)
    turret.cyl((-0.5, y0 + 0.58, 2.35), (-0.5, y0 + 0.64, 2.35), 0.09, GLASS, seg=8, bevel=0.01)
    turret.box((0, y0 - 0.76, 2.29), (1.0, 0.46, 0.05), TEAM, 0.02)
    turret.box((0, y0 - 1.16, 2.0), (1.1, 0.4, 0.34), OLIVE, 0.06)
    smoke_launcher(turret, 1.14, y0 - 0.35, 2.02, SHADE, count=3, yaw=60)
    antenna(turret, 0.62, y0 - 1.05, 2.12)

    tip = (0, 3.75, 2.0)
    gun = v.node("Gun", (0, 0.85, 2.0), "Turret")
    gun.convex([(x, y, z) for x in (-0.4, 0.4) for y, z in ((0.8, 1.8), (0.8, 2.26), (1.3, 2.18), (1.5, 2.08), (1.5, 1.88), (1.35, 1.8))], OLIVE, 0.05)
    barrel(gun, tip, [(1.45, 0.16), (1.95, 0.155), (1.97, 0.115), (3.55, 0.105), (3.57, 0.135)], KHAKI, seg=10)
    barrel(gun, (0.27, 3.45, 2.02), [(1.45, 0.085), (1.8, 0.08), (1.82, 0.055), (3.2, 0.05), (3.22, 0.08)], STEEL, seg=8)
    v.empty("Muzzle", tip, "Gun")
    v.empty("Exhaust", (1.6, -2.4, 1.6))


def msta(v):
    hull = v.node("Hull")
    running_gear(v, 1.04, 1.62, [2.3, 1.42, 0.54, -0.34, -1.22, -2.1], 0.37,
                 front=(3.05, 0.8, 0.27), rear=(-2.92, 0.76, 0.29), colour=OLIVE)
    hull.slab([(3.3, 0.85), (2.7, 0.46), (-3.2, 0.46), (-3.5, 0.8), (-3.5, 1.25), (3.3, 1.25)], -1.04, 1.04, SHADE)
    hull.slab([(3.62, 1.06), (3.58, 1.16), (1.9, 1.54), (-3.4, 1.58), (-3.58, 1.1)], -1.64, 1.64, KHAKI, 0.06)
    for i in range(6):
        hull.box((1.7, 2.7 - i * 1.08, 1.0), (0.1, 1.04, 0.66), (KHAKI, BROWN)[i % 2], 0.035, mirror=True)
    # Bulldozer blade folded under the nose, driver in the centre.
    hull.box((0, 3.52, 0.86), (2.5, 0.16, 0.42), BROWN, 0.05, rot=(18, 0, 0))
    hatch(hull, 0, 2.35, 1.46, 0.34, OLIVE)
    hull.box((0, 3.0, 1.42), (2.3, 0.1, 0.2), OLIVE, 0.03, rot=(20, 0, 0))
    grille(hull, (0, -3.2, 1.6), (2.0, 0.36, 0.06), 3, OLIVE)
    hull.box((1.4, 2.0, 1.58), (0.42, 1.1, 0.14), OLIVE, 0.04, mirror=True)
    hull.cyl((-1.1, -3.72, 1.0), (1.1, -3.72, 1.0), 0.15, BROWN, seg=8)
    headlight(hull, 1.15, 3.24, 1.36, SHADE)
    taillight(hull, 1.45, -3.6, 1.42)

    y0 = -0.45
    turret = v.node("Turret", (0, y0, 1.58))
    turret.cyl((0, y0, 1.5), (0, y0, 1.7), 1.3, DARK, seg=20)
    # Barn of a turret: vertical slab sides, sloping only at the brow.
    turret.loft([[(-w, y, z0), (w, y, z0), (w, y, z1), (r, y, z2), (-r, y, z2), (-w, y, z1)] for y, w, r, z0, z1, z2 in
                 ((1.75, 1.3, 1.18, 1.72, 2.16, 2.3), (1.1, 1.62, 1.44, 1.68, 2.62, 2.84), (0.7, 1.66, 1.46, 1.66, 2.7, 2.94),
                  (-2.75, 1.66, 1.46, 1.66, 2.7, 2.92), (-3.0, 1.55, 1.38, 1.76, 2.6, 2.8))], KHAKI, 0.065)
    for y, w in ((0.35, 0.95), (-1.9, 1.4)):
        turret.box((1.69, y, 2.12), (0.12, w, 0.62), OLIVE, 0.04, mirror=True)
    turret.box((1.7, -0.72, 2.14), (0.12, 0.8, 0.85), BROWN, 0.04, mirror=True)
    # Loading conveyor hump at the rear, machine gun cupola on the right.
    turret.box((0, -3.12, 2.3), (1.3, 0.42, 0.95), BROWN, 0.07, top=(0.9, 0.7))
    turret.box((1.1, -3.05, 2.2), (0.55, 0.3, 0.6), OLIVE, 0.05, mirror=True)
    turret.cyl((0.85, -0.1, 2.88), (0.85, -0.1, 3.08), 0.46, BROWN, seg=14, bevel=0.06)
    machine_gun(turret, 0.85, 0.05, 3.06, OLIVE, length=0.8)
    hatch(turret, -0.8, -0.2, 2.94, 0.38, BROWN)
    turret.box((-0.95, 0.7, 3.0), (0.46, 0.5, 0.3), BROWN, 0.05)
    turret.box((-0.95, 0.96, 3.02), (0.32, 0.05, 0.17), GLASS, 0.01)
    turret.box((0, -1.6, 2.95), (1.85, 1.15, 0.06), TEAM, 0.02)
    turret.cyl((0, -2.5, 2.9), (0, -2.5, 3.04), 0.26, SHADE, seg=10)
    smoke_launcher(turret, 1.35, 1.42, 2.44, SHADE, count=3, yaw=15)
    antenna(turret, -1.2, -2.7, 2.88)

    tip = (0, 7.6, 2.24)
    gun = v.node("Gun", (0, 1.15, 2.24), "Turret")
    gun.convex([(x, y, z) for x in (-0.46, 0.46) for y, z in ((1.1, 1.86), (1.1, 2.66), (1.9, 2.54), (2.35, 2.42), (2.35, 2.06), (1.95, 1.88))], BROWN, 0.06)
    gun.cyl((0, 2.2, 2.52), (0, 3.2, 2.52), 0.1, SHADE, seg=8)
    barrel(gun, (0, 6.9, 2.24), [(2.25, 0.25), (3.2, 0.24), (3.25, 0.185), (4.5, 0.175), (4.58, 0.26), (5.35, 0.26), (5.43, 0.165), (6.85, 0.15)], KHAKI)
    muzzle_brake(gun, tip, 0.85, 0.28, SHADE)
    v.empty("Muzzle", tip, "Gun")
    v.empty("Exhaust", (0, -3.7, 1.4))


def brdm2(v):
    hull = v.node("Hull")
    v.tracks()
    for y in (1.52, -1.52):
        tyre(v, 1.2, y, 0.6, 0.42, OLIVE)
    # Boat hull: raked bow, wide belly, stepped rear engine deck.
    def ring(y, low, wide, roof, z0, z1, z2):
        return [(-low, y, z0), (low, y, z0), (wide, y, z1), (roof, y, z2), (-roof, y, z2), (-wide, y, z1)]
    hull.loft([ring(2.88, 0.6, 0.8, 0.74, 1.0, 1.12, 1.24), ring(2.3, 0.78, 1.02, 0.92, 0.66, 1.1, 1.4), ring(1.45, 0.8, 1.14, 0.92, 0.46, 1.1, 1.56),
               ring(0.95, 0.8, 1.16, 0.82, 0.45, 1.1, 1.9), ring(-0.75, 0.8, 1.16, 0.82, 0.45, 1.1, 1.92), ring(-1.0, 0.8, 1.16, 0.88, 0.45, 1.1, 1.66),
               ring(-2.6, 0.78, 1.1, 0.88, 0.55, 1.1, 1.58), ring(-2.86, 0.7, 0.98, 0.8, 0.85, 1.08, 1.4)], KHAKI, 0.05)
    for y in (1.52, -1.52):
        hull.convex([(x, y + dy, z) for x in (0.78, 1.21) for dy, z in ((-0.82, 1.04), (-0.48, 1.32), (0.48, 1.32), (0.82, 1.04), (0.7, 1.0), (-0.7, 1.0))],
                    BROWN, 0.04, mirror=True)
    # Twin windscreens under raised shutters, folded trim vane.
    for x in (-0.4, 0.4):
        hull.box((x, 1.24, 1.755), (0.56, 0.06, 0.34), GLASS, 0.02, rot=(56, 0, 0))
        hull.box((x, 1.12, 1.98), (0.6, 0.42, 0.06), OLIVE, 0.02, rot=(8, 0, 0))
    hull.box((0, 2.42, 1.42), (1.3, 0.75, 0.07), BROWN, 0.03, rot=(-14, 0, 0))
    hull.box((1.03, 0.1, 1.5), (0.06, 0.5, 0.2), GLASS, 0.02, rot=(0, -23, 0), mirror=True)
    hull.box((1.0, -0.55, 0.86), (0.36, 0.5, 0.3), BROWN, 0.05, mirror=True)
    hull.box((1.17, 0.18, 1.12), (0.05, 0.9, 0.2), TEAM, 0.0, mirror=True)
    grille(hull, (0, -1.8, 1.65), (1.35, 1.05, 0.07), 5, OLIVE)
    hull.box((0, 2.86, 0.94), (1.3, 0.2, 0.16), SHADE, 0.04)
    headlight(hull, 0.68, 2.62, 1.44, SHADE, r=0.1)
    taillight(hull, 0.72, -2.86, 1.24)
    antenna(hull, -0.75, -0.95, 1.8)

    y0 = 0.0
    turret = v.node("Turret", (0, y0, 1.92))
    turret.cyl((0, y0, 1.86), (0, y0, 1.98), 0.66, DARK, seg=16)
    turret.lathe((0, y0, 1.96), (0, 0, 1), [(0, 0.68), (0.06, 0.7), (0.4, 0.42), (0.45, 0.36), (0.45, 0.0001)],
                 [BROWN, KHAKI, KHAKI.lit(), OLIVE], seg=16, caps=(True, False))
    turret.lathe((0, y0, 2.4), (0, 0, 1), [(0, 0.32), (0.05, 0.3), (0.05, 0.0001)], [TEAM, TEAM], seg=16, caps=(False, False))
    turret.box((-0.36, y0 + 0.28, 2.3), (0.2, 0.3, 0.2), BROWN, 0.04)
    turret.box((-0.36, y0 + 0.44, 2.31), (0.13, 0.04, 0.12), GLASS, 0.01)
    tip = (0, 2.05, 2.2)
    gun = v.node("Gun", (0, 0.35, 2.2), "Turret")
    gun.box((0, 0.5, 2.2), (0.36, 0.42, 0.26), BROWN, 0.05)
    barrel(gun, tip, [(0.65, 0.09), (1.15, 0.085), (1.17, 0.055), (1.86, 0.05), (1.88, 0.085)], STEEL, seg=8)
    gun.cyl((0.17, 0.6, 2.2), (0.17, 1.15, 2.2), 0.04, DARK, seg=6, bevel=0.01)
    v.empty("Muzzle", tip, "Gun")
    v.empty("Exhaust", (0.9, -2.5, 1.5))


def pantsir(v):
    """Pantsir-S1: 8x8 truck, twelve tubes and twin 30 mm guns around a two-radar turret."""
    hull = v.node("Hull")
    v.tracks()
    truck_chassis(v, (3.75, 2.2, -2.3, -3.85), 1.27, 0.6, OLIVE, SHADE)
    # Cab-over nose with a split upright windscreen.
    hull.slab([(5.1, 0.9), (5.14, 1.62), (4.98, 2.42), (4.8, 2.54), (3.4, 2.54), (3.3, 2.4), (3.3, 1.28), (4.4, 1.28), (4.5, 0.9)], -1.24, 1.24, KHAKI, 0.07)
    hull.box((0.56, 5.07, 2.02), (0.98, 0.08, 0.58), GLASS, 0.02, rot=(11, 0, 0), mirror=True)
    hull.box((1.24, 4.15, 2.02), (0.05, 0.9, 0.5), GLASS, 0.02, mirror=True)
    hull.box((0, 5.15, 1.3), (1.4, 0.08, 0.4), SHADE, 0.03)
    hull.box((0, 5.14, 0.84), (2.46, 0.28, 0.34), BROWN, 0.06)
    headlight(hull, 0.95, 5.14, 1.3, SHADE, r=0.11)
    hull.box((0, 4.1, 2.57), (1.5, 0.8, 0.06), TEAM, 0.02)
    # Equipment container that carries the turret, stepped down behind it.
    hull.slab([(3.05, 1.3), (3.05, 2.2), (0.7, 2.2), (0.45, 1.95), (-4.4, 1.95), (-5.0, 1.75), (-5.0, 1.3)], -1.24, 1.24, KHAKI, 0.07)
    for y, colour in ((2.1, BROWN), (0.95, OLIVE), (-0.3, BROWN), (-1.55, OLIVE), (-2.8, BROWN), (-4.05, OLIVE)):
        hull.box((1.25, y, 1.6), (0.07, 1.1, 0.42), colour, 0.03, mirror=True)
    hull.box((1.29, -0.9, 1.62), (0.03, 1.5, 0.2), TEAM, 0.0, mirror=True)
    grille(hull, (0, 1.95, 2.2), (1.7, 1.2, 0.07), 5, OLIVE)
    hull.cyl((1.06, -0.75, 0.95), (1.06, 0.95, 0.95), 0.3, BROWN, seg=10, bevel=0.05, mirror=True)
    for y in (1.2, -4.85):
        hull.box((1.12, y, 1.05), (0.24, 0.24, 0.8), SHADE, 0.05, mirror=True)
        hull.cyl((1.12, y, 0.52), (1.12, y, 0.62), 0.22, DARK, seg=8, mirror=True)
    taillight(hull, 0.95, -5.04, 1.45)
    antenna(hull, -1.0, 2.9, 2.18)

    y0 = -1.7
    turret = v.node("Turret", (0, y0, 2.0))
    turret.cyl((0, y0, 1.9), (0, y0, 2.18), 1.0, DARK, seg=18)
    turret.convex([(x, y0 + y, z) for x, y, z in ((-0.62, 1.1, 2.12), (0.62, 1.1, 2.12), (-0.72, -1.3, 2.12), (0.72, -1.3, 2.12), (-0.5, 0.85, 3.3), (0.5, 0.85, 3.3),
                                                  (-0.6, -1.1, 3.36), (0.6, -1.1, 3.36))], KHAKI, 0.07)
    # Tracking radar: a big faceted disc on the face; optics beside it.
    turret.cyl((0, y0 + 0.9, 2.86), (0, y0 + 1.32, 2.9), 0.46, BROWN, seg=12, bevel=0.08)
    turret.cyl((0, y0 + 1.3, 2.9), (0, y0 + 1.37, 2.905), 0.34, STEEL, seg=12, bevel=0.03)
    turret.box((0, y0 + 1.22, 2.3), (0.44, 0.34, 0.3), OLIVE, 0.05)
    turret.box((0, y0 + 1.4, 2.31), (0.3, 0.05, 0.17), GLASS, 0.01)
    # Search radar: tall slab leaning back on a pedestal.
    turret.cyl((0, y0 - 0.62, 3.3), (0, y0 - 0.62, 3.6), 0.22, SHADE, seg=10)
    turret.box((0, y0 - 0.66, 3.98), (1.5, 0.24, 0.8), BROWN, 0.06, rot=(-12, 0, 0))
    turret.box((0, y0 - 0.53, 4.01), (1.3, 0.06, 0.62), STEEL, 0.02, rot=(-12, 0, 0))
    turret.box((0, y0 + 0.25, 3.35), (0.85, 0.75, 0.05), TEAM, 0.02)
    turret.box((0.82, y0 - 0.55, 2.5), (0.26, 0.9, 0.5), OLIVE, 0.05, mirror=True)

    tip = (0, 1.25, 2.76)
    gun = v.node("Gun", (0, y0, 2.76), "Turret")
    gun.cyl((0.56, y0, 2.76), (1.0, y0, 2.76), 0.24, SHADE, seg=10, mirror=True)
    # Six ribbed tubes per side in two columns, strapped into a cradle.
    for i in range(2):
        for j in range(3):
            x, z = 1.14 + i * 0.32, 2.5 + j * 0.32
            gun.lathe((x, y0 - 1.05, z), (0, 1, 0), [(0, 0.11), (0.05, 0.14), (3.85, 0.14), (3.96, 0.15), (4.0, 0.11)],
                      [BROWN, OLIVE if (i + j) % 2 else KHAKI, BROWN, BROWN.lit()], seg=8, mirror=True, cap=SOOT)
    for y in (y0 - 0.6, y0 + 0.5, y0 + 1.6):
        gun.box((1.3, y, 2.82), (0.72, 0.16, 1.04), SHADE, 0.03, mirror=True)
    # Twin cannon below the tubes.
    gun.box((1.24, y0 + 0.25, 2.2), (0.42, 1.4, 0.3), DARK, 0.05, mirror=True)
    for x in (1.15, 1.33):
        gun.cyl((x, y0 + 0.9, 2.2), (x, y0 + 2.75, 2.2), 0.05, STEEL, seg=6, bevel=0.0, mirror=True)
        gun.cyl((x, y0 + 2.6, 2.2), (x, y0 + 2.85, 2.2), 0.075, DARK, seg=6, bevel=0.02, mirror=True)
    v.empty("Muzzle", tip, "Gun")
    v.empty("Exhaust", (-1.1, 2.4, 2.25))


BUILDERS = {f.__name__: f for f in (t90m, t14, bmp3, msta, brdm2, pantsir)}
