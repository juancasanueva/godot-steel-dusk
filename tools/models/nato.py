"""NATO ground vehicles: bluish olive green, desert tan for the Abrams."""
from kit import (DARK, GLASS, SOOT, STEEL, TEAM, antenna, barrel, grille, hatch, headlight, machine_gun,
                 muzzle_brake, paint, running_gear, smoke_launcher, taillight, tow_cable,
                 truck_chassis, tyre)

GREEN = paint("648C64")
PANEL = paint("47695A")
SHADE = paint("3C514B")
TAN = paint("DAC794")
SAND = paint("B49F6E")
CLAY = paint("7F735E")


def leopard2a7(v):
    hull = v.node("Hull")
    running_gear(v, 1.04, 1.68, [2.55, 1.72, 0.89, 0.06, -0.77, -1.6, -2.43], 0.37,
                 front=(3.3, 0.74, 0.29), rear=(-3.25, 0.74, 0.31), colour=PANEL)
    hull.slab([(3.45, 0.72), (2.95, 0.46), (-3.35, 0.46), (-3.72, 0.8), (-3.72, 1.3), (3.5, 1.3)], -1.05, 1.05, SHADE)
    hull.slab([(3.86, 1.12), (3.82, 1.26), (1.95, 1.64), (-1.7, 1.68), (-1.85, 1.8), (-3.74, 1.8), (-3.82, 1.18)],
              -1.68, 1.68, GREEN, 0.06)
    # Heavy front skirt blocks, then thin panels.
    for y in (2.62, 1.3):
        hull.convex([(x, y + dy, z) for dy in (-0.62, 0.62) for x, z in
                     ((1.66, 0.62), (1.66, 1.52), (1.9, 0.7), (1.93, 1.36), (1.8, 1.52))], PANEL, 0.05, mirror=True)
    for i in range(4):
        hull.box((1.74, 0.1 - i * 1.0, 1.03), (0.12, 0.95, 0.86), GREEN if i % 2 else PANEL, 0.035, mirror=True)
    hull.box((1.81, -1.4, 1.2), (0.03, 1.7, 0.24), TEAM, 0.0, mirror=True)
    # Deck: driver hatch, engine grilles and round fan covers.
    hatch(hull, 0.72, 2.15, 1.6, 0.34, PANEL)
    grille(hull, (0, -2.1, 1.8), (2.5, 0.42, 0.06), 3, PANEL)
    for x in (-0.78, 0.78):
        hull.cyl((x, -3.02, 1.78), (x, -3.02, 1.87), 0.52, SHADE, seg=16)
        hull.cyl((x, -3.02, 1.85), (x, -3.02, 1.9), 0.3, SOOT, seg=12)
    hull.box((1.42, -2.7, 1.86), (0.42, 1.7, 0.16), PANEL, 0.04, mirror=True)
    tow_cable(hull, [(-0.75, 3.2, 1.44), (-1.15, 2.7, 1.54), (-1.3, 1.9, 1.7), (-1.3, 0.9, 1.7)])
    hull.box((1.42, 1.35, 1.7), (0.4, 0.9, 0.16), PANEL, 0.04, mirror=True)
    for x in (-0.95, 0.95):
        grille(hull, (x, -3.8, 1.42), (0.9, 0.1, 0.5), 1, SHADE)
    headlight(hull, 1.32, 3.66, 1.42, SHADE)
    taillight(hull, 1.5, -3.84, 1.5)
    hull.box((1.42, 3.62, 1.02), (0.5, 0.4, 0.2), SHADE, 0.05, mirror=True)

    turret = v.node("Turret", (0, 0.1, 1.72))
    turret.cyl((0, 0.1, 1.62), (0, 0.1, 1.9), 1.22, DARK, seg=20)
    body = [(-1.38, 1.0), (-0.5, 1.45), (0.5, 1.45), (1.38, 1.0), (1.38, -1.75), (1.22, -2.75), (-1.22, -2.75), (-1.38, -1.75)]
    turret.plan(body, 1.86, 2.58, GREEN, 0.06, top=[(x * 0.93, y * 0.97) for x, y in body])
    # Arrow-shaped wedge armour, the Leopard's face.
    turret.convex([(0.46, 2.72, 2.16), (1.58, 1.28, 2.18), (1.62, 0.78, 2.18), (0.46, 1.45, 2.6), (1.36, 0.72, 2.6),
                   (0.46, 1.6, 1.84), (1.42, 0.8, 1.84), (0.46, 0.9, 2.2)], GREEN, 0.05, mirror=True)
    # Side modules and bustle boxes.
    turret.convex([(x, y, z) for y in (0.66, -1.0) for x, z in ((1.3, 1.9), (1.56, 1.94), (1.58, 2.3), (1.34, 2.56))],
                  PANEL, 0.04, mirror=True)
    turret.box((1.42, -1.95, 2.2), (0.3, 1.3, 0.5), PANEL, 0.05, mirror=True)
    turret.box((0, -2.88, 2.24), (2.3, 0.36, 0.5), SHADE, 0.05)
    smoke_launcher(turret, 1.56, -1.3, 2.36, SHADE, count=4, yaw=75)
    # Gunner sight, panoramic sight, hatches, weapon station.
    turret.box((0.78, 0.78, 2.66), (0.5, 0.62, 0.26), PANEL, 0.05)
    turret.box((0.78, 1.1, 2.67), (0.36, 0.05, 0.16), GLASS, 0.01)
    turret.cyl((0.28, -0.42, 2.55), (0.28, -0.42, 2.78), 0.2, SHADE, seg=10)
    turret.box((0.28, -0.42, 2.92), (0.32, 0.34, 0.3), GREEN, 0.06)
    turret.box((0.28, -0.24, 2.93), (0.2, 0.04, 0.18), GLASS, 0.01)
    hatch(turret, 0.8, -0.3, 2.58, 0.36, PANEL)
    hatch(turret, -0.7, -0.35, 2.58, 0.38, PANEL)
    machine_gun(turret, -0.62, 0.42, 2.56, PANEL, length=0.8)
    turret.box((0, -1.72, 2.6), (1.7, 0.95, 0.05), TEAM, 0.02)
    antenna(turret, 1.0, -2.5, 2.56)
    antenna(turret, -1.0, -2.5, 2.56, pennant=False)

    tip = (0, 6.95, 2.16)
    gun = v.node("Gun", (0, 1.25, 2.16), "Turret")
    gun.convex([(x, y, z) for x in (-0.42, 0.42) for y, z in ((1.2, 1.88), (1.2, 2.5), (1.75, 2.48), (2.3, 2.3), (2.3, 2.0), (1.7, 1.86))],
               PANEL, 0.05)
    barrel(gun, tip, [(2.2, 0.2), (2.7, 0.19), (2.72, 0.155), (4.05, 0.15), (4.13, 0.215), (4.85, 0.215), (4.93, 0.145), (6.72, 0.13), (6.74, 0.16)], GREEN)
    v.empty("Muzzle", tip, "Gun")
    v.empty("Exhaust", (0, -3.9, 1.45))


def m1a2(v):
    hull = v.node("Hull")
    running_gear(v, 1.02, 1.66, [2.5, 1.68, 0.86, 0.04, -0.78, -1.6, -2.42], 0.36,
                 front=(3.38, 0.78, 0.3), rear=(-3.3, 0.76, 0.32), colour=SAND)
    hull.slab([(3.5, 0.78), (2.9, 0.46), (-3.35, 0.46), (-3.75, 0.8), (-3.75, 1.3), (3.6, 1.3)], -1.03, 1.03, CLAY)
    hull.slab([(3.96, 1.1), (3.9, 1.22), (1.75, 1.5), (1.5, 1.52), (-1.55, 1.55), (-1.75, 1.74), (-3.8, 1.74), (-3.94, 1.55), (-3.8, 1.15)],
              -1.66, 1.66, TAN, 0.06)
    # Flat, even side skirts.
    for i in range(7):
        hull.box((1.75, 3.05 - i * 0.98, 1.0), (0.15, 0.94, 0.84), (TAN, SAND)[i % 2], 0.035, mirror=True)
    hull.box((1.835, 0.12, 1.14), (0.03, 1.7, 0.24), TEAM, 0.0, mirror=True)
    hull.box((1.42, 3.5, 1.2), (0.5, 0.62, 0.1), SAND, 0.03, rot=(-8, 0, 0), mirror=True)
    hatch(hull, 0, 2.55, 1.43, 0.36, SAND)
    grille(hull, (0, -2.35, 1.74), (2.9, 0.6, 0.06), 4, SAND)
    hull.box((0.72, -3.15, 1.78), (1.2, 0.72, 0.1), SAND, 0.03, mirror=True)
    grille(hull, (0, -3.9, 1.35), (2.7, 0.1, 0.5), 1, CLAY)
    for i in range(6):
        hull.box((-1.15 + i * 0.46, -3.96, 1.35), (0.1, 0.05, 0.44), CLAY, 0.01)
    tow_cable(hull, [(1.35, -1.5, 1.6), (1.35, -0.2, 1.58), (1.35, 1.2, 1.56)], CLAY)
    headlight(hull, 1.02, 3.5, 1.42, SAND)
    taillight(hull, 1.5, -3.95, 1.5)

    turret = v.node("Turret", (0, 0.35, 1.55))
    turret.cyl((0, 0.35, 1.48), (0, 0.35, 1.72), 1.25, DARK, seg=20)
    # Broad flat cheeks: the plan is an anvil, the roof falls gently to the front.
    outline = [(-0.52, 2.15), (0.52, 2.15), (1.72, 1.25), (1.78, -0.95), (1.5, -2.25), (-1.5, -2.25), (-1.78, -0.95), (-1.72, 1.25)]
    roof = [(-0.42, 1.55), (0.42, 1.55), (1.32, 0.95), (1.38, -0.95), (1.3, -2.2), (-1.3, -2.2), (-1.38, -0.95), (-1.32, 0.95)]
    turret.plan(outline, 1.66, lambda x, y: 2.36 - max(0, y + 0.3) * 0.05, TAN, 0.07, top=roof)
    turret.convex([(0.56, 2.0, 1.76), (1.66, 1.2, 1.76), (0.5, 1.68, 2.2), (1.42, 1.02, 2.2), (0.56, 1.8, 1.76), (1.6, 1.0, 1.76),
                   (0.5, 1.5, 2.2), (1.38, 0.9, 2.2)], SAND, 0.03, mirror=True)
    turret.convex([(x, y, z) for y in (0.75, -0.85) for x, z in ((1.6, 1.78), (1.84, 1.82), (1.62, 2.2), (1.4, 2.26))], SAND, 0.04, mirror=True)
    smoke_launcher(turret, 1.62, -1.2, 2.14, CLAY, count=4, yaw=60)
    # Bustle rack: open frame with stowage.
    turret.box((0, -2.62, 1.84), (2.7, 0.75, 0.08), CLAY, 0.02)
    for z in (2.02, 2.24):
        turret.box((0, -3.0, z), (2.8, 0.07, 0.07), SAND, 0.015)
        turret.box((1.38, -2.62, z), (0.07, 0.8, 0.07), SAND, 0.015, mirror=True)
    for x in (-1.38, -0.46, 0.46, 1.38):
        turret.box((x, -3.0, 2.05), (0.07, 0.07, 0.46), SAND, 0.015)
    turret.box((-0.75, -2.6, 2.06), (0.95, 0.55, 0.4), SAND, 0.08)
    turret.box((0.35, -2.6, 2.02), (0.85, 0.5, 0.32), CLAY, 0.08)
    # Gunner sight doghouse, CITV drum, hatches, CROWS and loader's gun.
    turret.box((0.72, 0.62, 2.42), (0.56, 0.66, 0.26), SAND, 0.05)
    turret.box((0.72, 0.96, 2.43), (0.4, 0.05, 0.15), GLASS, 0.01)
    turret.cyl((-0.72, 0.62, 2.28), (-0.72, 0.62, 2.62), 0.2, SAND, seg=10)
    turret.box((-0.72, 0.78, 2.52), (0.2, 0.08, 0.14), GLASS, 0.01)
    hatch(turret, 0.62, -0.42, 2.38, 0.4, SAND, optics=3)
    hatch(turret, -0.66, -0.35, 2.38, 0.38, SAND, optics=1)
    machine_gun(turret, 0.62, 0.1, 2.4, SAND, length=0.95)
    turret.box((-0.66, 0.16, 2.6), (0.12, 0.5, 0.14), DARK, 0.03)
    turret.cyl((-0.66, 0.4, 2.62), (-0.66, 1.0, 2.62), 0.035, STEEL, seg=6, bevel=0.01)
    turret.box((0, -1.5, 2.39), (1.7, 0.95, 0.05), TEAM, 0.02)
    antenna(turret, 1.15, -2.05, 2.34)
    antenna(turret, -1.15, -2.05, 2.34, pennant=False)

    tip = (0, 5.85, 1.98)
    gun = v.node("Gun", (0, 1.4, 1.98), "Turret")
    gun.convex([(x, y, z) for x in (-0.46, 0.46) for y, z in ((1.4, 1.72), (1.4, 2.26), (2.15, 2.2), (2.42, 2.06), (2.42, 1.86), (2.2, 1.72))], SAND, 0.05)
    barrel(gun, tip, [(2.35, 0.21), (2.75, 0.2), (2.77, 0.16), (3.5, 0.155), (3.58, 0.225), (4.25, 0.225), (4.33, 0.15), (5.62, 0.135), (5.64, 0.165)], TAN)
    v.empty("Muzzle", tip, "Gun")
    v.empty("Exhaust", (0, -4.0, 1.35))


def bradley(v):
    hull = v.node("Hull")
    running_gear(v, 1.02, 1.56, [2.0, 1.2, 0.4, -0.4, -1.2, -2.0], 0.35,
                 front=(2.72, 0.8, 0.3), rear=(-2.72, 0.76, 0.28), colour=PANEL, drive="front")
    hull.slab([(3.0, 0.85), (2.5, 0.45), (-2.95, 0.45), (-3.15, 0.8), (-3.15, 1.3), (3.05, 1.3)], -1.03, 1.03, SHADE)
    # Tall boxy body with a steep glacis.
    hull.slab([(3.28, 1.12), (3.24, 1.28), (1.95, 2.02), (-3.2, 2.1), (-3.28, 1.15)], -1.52, 1.52, GREEN, 0.07)
    for i in range(5):
        hull.box((1.6, 2.05 - i * 1.08, 1.0), (0.14, 1.03, 0.72), (PANEL, GREEN)[i % 2], 0.04, mirror=True)
    # Applique armour bricks on the upper side.
    for i in range(4):
        hull.box((1.58, 1.02 - i * 1.12, 1.68), (0.16, 1.04, 0.5), (GREEN, PANEL)[i % 2], 0.05, mirror=True)
    hull.box((1.675, -1.78, 1.7), (0.03, 0.8, 0.26), TEAM, 0.0, mirror=True)
    hull.box((0.45, 2.62, 1.72), (1.5, 0.95, 0.07), PANEL, 0.03, rot=(-29.5, 0, 0))
    hatch(hull, -0.85, 1.72, 2.06, 0.34, PANEL)
    grille(hull, (0.95, 1.62, 2.06), (0.85, 0.7, 0.06), 4, PANEL)
    # Rear roof cargo hatch and ramp.
    hull.box((0, -2.2, 2.13), (1.7, 1.2, 0.1), PANEL, 0.04)
    hull.box((0, -3.3, 1.45), (1.9, 0.12, 1.1), PANEL, 0.05)
    hull.box((1.25, -3.4, 1.5), (0.42, 0.32, 0.62), SHADE, 0.05, mirror=True)
    headlight(hull, 1.2, 3.0, 1.52, SHADE)
    taillight(hull, 1.25, -3.58, 1.62)

    x = 0.28
    turret = v.node("Turret", (x, -0.1, 2.08))
    turret.cyl((x, -0.1, 1.98), (x, -0.1, 2.2), 0.98, DARK, seg=18)
    outline = [(-0.45, 1.2), (0.45, 1.2), (1.05, 0.55), (1.05, -0.75), (0.7, -1.2), (-0.7, -1.2), (-1.05, -0.75), (-1.05, 0.55)]
    top = [(-0.38, 0.78), (0.38, 0.78), (0.78, 0.42), (0.82, -0.75), (0.6, -1.1), (-0.6, -1.1), (-0.82, -0.75), (-0.78, 0.42)]
    shifted = lambda points: [(px + x, py - 0.1) for px, py in points]
    turret.plan(shifted(outline), 2.16, 2.76, GREEN, 0.06, top=shifted(top))
    turret.box((x, -1.42, 2.44), (1.5, 0.36, 0.46), PANEL, 0.06)
    # TOW launcher on the left.
    turret.box((x - 1.06, 0.0, 2.5), (0.24, 0.5, 0.3), SHADE, 0.04)
    turret.box((x - 1.34, 0.05, 2.62), (0.46, 1.5, 0.6), PANEL, 0.07)
    for z in (2.48, 2.76):
        turret.cyl((x - 1.34, 0.78, z), (x - 1.34, 0.85, z), 0.12, SOOT, seg=10, bevel=0.02)
    # Gunner sight and commander's independent viewer.
    turret.box((x + 0.5, 0.18, 2.88), (0.44, 0.56, 0.34), PANEL, 0.05)
    turret.box((x + 0.5, 0.47, 2.9), (0.3, 0.05, 0.2), GLASS, 0.01)
    turret.cyl((x + 0.12, -0.72, 2.74), (x + 0.12, -0.72, 2.92), 0.17, SHADE, seg=10)
    turret.box((x + 0.12, -0.72, 3.04), (0.34, 0.34, 0.28), GREEN, 0.06)
    turret.box((x + 0.12, -0.54, 3.05), (0.2, 0.04, 0.16), GLASS, 0.01)
    hatch(turret, x - 0.42, -0.42, 2.76, 0.32, PANEL, optics=2)
    hatch(turret, x + 0.52, -0.42, 2.76, 0.3, PANEL, optics=1)
    turret.box((x, -1.42, 2.69), (1.36, 0.3, 0.05), TEAM, 0.02)
    turret.box((x, 0.32, 2.78), (0.42, 0.7, 0.05), TEAM, 0.02)
    smoke_launcher(turret, x + 0.62, 1.0, 2.36, SHADE, count=3, yaw=20, mirror=False)
    smoke_launcher(turret, x - 0.62, 1.0, 2.36, SHADE, count=3, yaw=-20, mirror=False)
    antenna(turret, x + 0.6, -1.4, 2.66)

    tip = (x, 3.35, 2.46)
    gun = v.node("Gun", (x, 0.75, 2.46), "Turret")
    gun.box((x, 1.05, 2.46), (0.5, 0.62, 0.44), PANEL, 0.06, top=(0.8, 0.8))
    barrel(gun, tip, [(1.3, 0.13), (1.85, 0.12), (1.87, 0.075), (3.08, 0.065), (3.1, 0.1)], STEEL, seg=10)
    gun.cyl((x + 0.17, 1.3, 2.4), (x + 0.17, 1.75, 2.4), 0.05, DARK, seg=6, bevel=0.01)
    v.empty("Muzzle", tip, "Gun")
    v.empty("Exhaust", (1.55, 1.6, 1.95))


def pzh2000(v):
    hull = v.node("Hull")
    running_gear(v, 1.0, 1.6, [2.45, 1.63, 0.81, -0.01, -0.83, -1.65, -2.47], 0.35,
                 front=(3.25, 0.84, 0.31), rear=(-3.25, 0.76, 0.28), colour=PANEL, drive="front")
    hull.slab([(3.5, 0.85), (2.95, 0.45), (-3.55, 0.45), (-3.85, 0.8), (-3.85, 1.35), (3.55, 1.35)], -1.0, 1.0, SHADE)
    hull.slab([(3.92, 1.12), (3.88, 1.3), (1.55, 1.86), (-3.86, 1.86), (-3.92, 1.15)], -1.62, 1.62, GREEN, 0.07)
    for i in range(7):
        hull.box((1.69, 3.0 - i * 1.0, 1.02), (0.12, 0.96, 0.62), (GREEN, PANEL)[i % 2], 0.035, mirror=True)
    hull.box((1.64, 1.9, 1.52), (0.05, 1.3, 0.2), TEAM, 0.0, mirror=True)
    # Glacis: engine cover, driver, travel lock.
    grille(hull, (0.75, 2.45, 1.67), (1.15, 1.0, 0.08), 5, PANEL)
    hatch(hull, -0.95, 1.95, 1.8, 0.36, PANEL)
    hull.box((0.34, 3.35, 1.62), (0.12, 0.2, 0.62), SHADE, 0.03, mirror=True, top=(1, 0.7), shift=(-0.1, 0))
    hull.box((0, 3.36, 1.92), (0.62, 0.2, 0.14), SHADE, 0.03)
    headlight(hull, 1.32, 3.62, 1.46, SHADE)
    taillight(hull, 1.45, -3.95, 1.55)
    hull.box((0, -3.98, 1.3), (1.7, 0.14, 0.95), PANEL, 0.05)

    ring = -1.25
    turret = v.node("Turret", (0, ring, 1.88))
    turret.cyl((0, ring, 1.78), (0, ring, 1.98), 1.3, DARK, seg=20)
    # Huge slab-sided fighting compartment.
    turret.loft([[(-1.62 * k, y, z0), (1.62 * k, y, z0), (1.62 * k, y, 2.5), (1.3 * k, y, z1), (-1.3 * k, y, z1), (-1.62 * k, y, 2.5)]
                 for y, z0, z1, k in ((1.35, 1.98, 2.72, 0.86), (0.7, 1.95, 3.16, 1.0), (-3.35, 1.95, 3.2, 1.0), (-3.75, 2.05, 3.05, 0.94))],
                GREEN, 0.07)
    for y in (0.05, -1.15, -2.35):
        turret.convex([(x, y + dy, z) for dy in (-0.55, 0.55) for x, z in ((1.58, 2.05), (1.7, 2.08), (1.7, 2.46), (1.58, 2.5))],
                      PANEL, 0.04, mirror=True)
    turret.box((0, -3.86, 2.5), (1.7, 0.3, 0.75), PANEL, 0.06)
    turret.box((1.2, -3.8, 2.45), (0.4, 0.3, 0.8), SHADE, 0.05, mirror=True)
    hatch(turret, 0.78, -0.55, 3.18, 0.4, PANEL)
    hatch(turret, -0.78, -0.55, 3.18, 0.4, PANEL, optics=1)
    turret.box((0.78, 0.4, 3.24), (0.46, 0.56, 0.3), PANEL, 0.05)
    turret.box((0.78, 0.69, 3.25), (0.32, 0.05, 0.17), GLASS, 0.01)
    turret.box((-0.78, 0.35, 3.2), (0.5, 0.5, 0.2), PANEL, 0.05)
    turret.box((0, -2.1, 3.2), (1.9, 1.2, 0.06), TEAM, 0.02)
    turret.box((0, -3.08, 3.22), (1.6, 0.36, 0.1), SHADE, 0.03)
    smoke_launcher(turret, 1.25, 1.12, 2.62, SHADE, count=4, yaw=15)
    machine_gun(turret, -0.78, -0.3, 3.24, PANEL, length=0.7)
    antenna(turret, 1.15, -3.1, 3.18)

    tip = (0, 7.55, 2.42)
    gun = v.node("Gun", (0, 0.75, 2.42), "Turret")
    gun.convex([(x, y, z) for x in (-0.6, 0.6) for y, z in ((0.8, 2.04), (0.8, 2.9), (1.45, 2.78), (1.85, 2.6), (1.85, 2.2), (1.5, 2.04))], PANEL, 0.06)
    gun.cyl((0.3, 1.7, 2.68), (0.3, 2.5, 2.68), 0.1, SHADE, seg=8, mirror=True)
    barrel(gun, (0, 6.75, 2.42), [(1.7, 0.27), (2.75, 0.26), (2.8, 0.205), (4.1, 0.195), (4.18, 0.27), (4.95, 0.27), (5.03, 0.18), (6.7, 0.165)], GREEN)
    muzzle_brake(gun, tip, 0.95, 0.31, SHADE)
    v.empty("Muzzle", tip, "Gun")
    v.empty("Exhaust", (1.3, 2.9, 1.7))


def fennek(v):
    hull = v.node("Hull")
    v.tracks()
    for y in (1.62, -1.62):
        tyre(v, 1.26, y, 0.6, 0.42, PANEL)
    # Lofted wedge body with a sharp waistline.
    def ring(y, floor, waist, roof, wide, narrow, low):
        return [(-low, y, floor), (low, y, floor), (wide, y, waist), (narrow, y, roof), (-narrow, y, roof), (-wide, y, waist)]
    hull.loft([ring(2.84, 0.72, 0.9, 1.0, 0.92, 0.82, 0.8), ring(2.3, 0.5, 0.98, 1.22, 1.08, 0.94, 0.8), ring(1.15, 0.45, 1.05, 1.42, 1.2, 1.0, 0.8),
               ring(0.45, 0.45, 1.05, 1.92, 1.2, 0.84, 0.8), ring(-1.0, 0.45, 1.05, 1.95, 1.2, 0.84, 0.8),
               ring(-1.5, 0.45, 1.05, 1.62, 1.2, 0.95, 0.8), ring(-2.45, 0.52, 1.05, 1.5, 1.1, 0.92, 0.8), ring(-2.78, 0.75, 1.0, 1.4, 1.0, 0.88, 0.8)],
              GREEN, 0.05)
    # Mudguards over the big wheels.
    for y in (1.62, -1.62):
        hull.convex([(x, y + dy, z) for x in (0.8, 1.27) for dy, z in ((-0.82, 1.02), (-0.52, 1.32), (0.52, 1.32), (0.82, 1.02), (0.7, 1.0), (-0.7, 1.0))],
                    PANEL, 0.04, mirror=True)
    # Large panoramic windows.
    hull.convex([(x, y, z) for x, y, z in ((-0.82, 1.0, 1.55), (0.82, 1.0, 1.55), (0.74, 0.57, 1.86), (-0.74, 0.57, 1.86),
                                           (-0.8, 0.9, 1.5), (0.8, 0.9, 1.5), (0.72, 0.5, 1.8), (-0.72, 0.5, 1.8))], GLASS, 0.02)
    hull.box((0, 0.84, 1.71), (0.09, 0.6, 0.12), GREEN, 0.02, rot=(-35, 0, 0))
    hull.convex([(1.12, 0.35, 1.28), (1.12, -0.6, 1.28), (0.93, 0.3, 1.78), (0.93, -0.6, 1.78), (1.0, 0.35, 1.28), (1.0, -0.6, 1.28), (0.85, 0.3, 1.78), (0.85, -0.6, 1.78)],
                GLASS, 0.02, mirror=True)
    hull.box((1.2, -0.05, 0.84), (0.05, 1.3, 0.22), TEAM, 0.0, mirror=True)
    grille(hull, (0, -2.0, 1.56), (1.5, 0.8, 0.06), 5, PANEL)
    hull.box((0, 2.1, 1.3), (1.1, 0.7, 0.08), PANEL, 0.03, rot=(-10, 0, 0))
    hull.box((0, 2.86, 0.72), (1.5, 0.22, 0.2), SHADE, 0.05)
    hull.box((0, -2.8, 0.72), (1.5, 0.22, 0.2), SHADE, 0.05)
    headlight(hull, 0.7, 2.72, 1.12, SHADE, r=0.09)
    taillight(hull, 0.8, -2.8, 1.2)
    # Folding sensor mast behind the cabin.
    hull.cyl((-0.42, -0.72, 1.9), (-0.42, -0.72, 2.25), 0.1, SHADE, seg=8)
    hull.box((-0.42, -0.72, 2.4), (0.56, 0.42, 0.38), PANEL, 0.07)
    hull.box((-0.52, -0.49, 2.42), (0.24, 0.05, 0.22), GLASS, 0.02)
    hull.box((-0.28, -0.49, 2.42), (0.13, 0.05, 0.13), GLASS, 0.02)
    hull.box((0.35, -1.72, 1.65), (0.7, 0.3, 0.2), PANEL, 0.05)
    antenna(hull, 0.75, -1.4, 1.65)

    x = 0.36
    turret = v.node("Turret", (x, -0.1, 1.94))
    turret.cyl((x, -0.1, 1.88), (x, -0.1, 2.03), 0.36, PANEL, seg=14)
    turret.box((x, -0.38, 2.08), (0.6, 0.34, 0.1), TEAM, 0.02)
    turret.box((x, 0.0, 2.12), (0.3, 0.42, 0.22), SHADE, 0.05)
    turret.box((x + 0.24, 0.06, 2.2), (0.14, 0.4, 0.28), PANEL, 0.04, mirror=False)
    turret.box((x - 0.24, 0.1, 2.24), (0.16, 0.3, 0.3), PANEL, 0.04)
    turret.box((x - 0.24, 0.26, 2.27), (0.1, 0.04, 0.16), GLASS, 0.01)
    tip = (x, 1.5, 2.3)
    gun = v.node("Gun", (x, 0.05, 2.3), "Turret")
    gun.box((x, 0.1, 2.3), (0.2, 0.75, 0.2), DARK, 0.04)
    barrel(gun, tip, [(0.45, 0.07), (0.8, 0.065), (0.82, 0.045), (1.32, 0.04), (1.34, 0.065)], STEEL, seg=8)
    v.empty("Muzzle", tip, "Gun")
    v.empty("Exhaust", (-1.0, -2.4, 1.2))


def iris_t(v):
    """IRIS-T SLM launcher: 8x8 truck whose eight-canister pack rises on the Gun node.

    The real launcher only erects; the turntable is a liberty so the turret can track."""
    hull = v.node("Hull")
    v.tracks()
    truck_chassis(v, (3.75, 2.2, -2.2, -3.75), 1.27, 0.6, PANEL, SHADE)
    # Flat-fronted armoured cab with a big raked windscreen.
    hull.slab([(5.12, 0.85), (5.16, 1.7), (4.86, 2.72), (4.6, 2.84), (3.1, 2.84), (3.0, 2.7), (3.0, 1.28), (4.4, 1.28), (4.5, 0.85)], -1.24, 1.24, GREEN, 0.07)
    hull.convex([(x, y, z) for x in (-1.06, 1.06) for y, z in ((5.17, 1.82), (4.95, 2.56), (5.05, 1.8), (4.85, 2.54))], GLASS, 0.02)
    hull.box((0, 5.08, 2.2), (0.1, 0.1, 0.76), GREEN, 0.02, rot=(16, 0, 0))
    hull.box((1.24, 3.95, 2.18), (0.05, 0.95, 0.6), GLASS, 0.02, mirror=True)
    hull.box((0, 5.18, 1.28), (1.5, 0.08, 0.34), SHADE, 0.03)
    hull.box((0, 5.18, 0.78), (2.4, 0.26, 0.3), PANEL, 0.06)
    hull.box((1.29, 4.84, 2.25), (0.14, 0.12, 0.42), SHADE, 0.03, mirror=True)
    hull.box((0, 3.75, 2.87), (1.6, 0.9, 0.06), TEAM, 0.02)
    headlight(hull, 0.95, 5.14, 1.26, SHADE, r=0.11)
    # Power unit behind the cab, flat bed, jacks and lockers.
    hull.box((0, 2.3, 2.0), (2.3, 1.05, 1.2), PANEL, 0.08)
    grille(hull, (0, 2.3, 2.62), (1.7, 0.7, 0.06), 4, SHADE)
    hull.box((0, -1.6, 1.4), (2.46, 6.5, 0.26), GREEN, 0.05)
    hull.box((1.06, 0.0, 0.96), (0.42, 1.9, 0.6), PANEL, 0.06, mirror=True)
    hull.box((1.245, -1.4, 1.4), (0.03, 2.4, 0.18), TEAM, 0.0, mirror=True)
    for y in (1.2, -4.75):
        hull.box((1.12, y, 1.1), (0.26, 0.26, 0.9), SHADE, 0.05, mirror=True)
        hull.cyl((1.12, y, 0.5), (1.12, y, 0.6), 0.22, DARK, seg=8, mirror=True)
    hull.box((0, -4.95, 0.95), (2.3, 0.2, 0.3), SHADE, 0.05)
    taillight(hull, 0.9, -5.07, 0.97)
    antenna(hull, -1.0, 2.6, 2.58)

    turret = v.node("Turret", (0, -1.9, 1.52))
    turret.cyl((0, -1.9, 1.48), (0, -1.9, 1.7), 0.95, DARK, seg=18)
    turret.box((0, -2.85, 1.78), (1.5, 3.0, 0.22), SHADE, 0.05)
    turret.convex([(x, y, z) for x in (0.62, 0.8) for y, z in ((-4.5, 1.7), (-4.45, 2.35), (-4.1, 2.35), (-3.0, 1.7))], PANEL, 0.03, mirror=True)

    tip = (0, 1.3, 2.32)
    gun = v.node("Gun", (0, -4.3, 2.2), "Turret")
    # Two rows of four launch canisters held by three frames.
    for row, z in enumerate((2.07, 2.57)):
        for x in (-0.78, -0.26, 0.26, 0.78):
            gun.box((x, -1.7, z), (0.47, 5.9, 0.45), GREEN if row else PANEL, 0.06)
            gun.box((x, 1.25, z), (0.36, 0.1, 0.34), SAND, 0.02)
            gun.box((x, -4.66, z), (0.34, 0.12, 0.32), DARK, 0.02)
    for y in (0.7, -1.7, -4.1):
        gun.box((0, y, 2.32), (2.2, 0.2, 1.06), SHADE, 0.04)
    gun.box((0, -0.5, 2.815), (1.7, 0.9, 0.05), TEAM, 0.02)
    v.empty("Muzzle", tip, "Gun")
    v.empty("Exhaust", (1.1, 2.3, 2.6))


BUILDERS = {f.__name__: f for f in (leopard2a7, m1a2, bradley, pzh2000, fennek, iris_t)}
