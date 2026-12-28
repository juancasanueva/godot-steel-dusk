"""Attack helicopters: origin at the centre of mass, rotors as separate spinning nodes.

`Rotor` and `RotorLower` spin round local up, `RotorTail` round local X. The chin
or side cannon uses the same Turret > Gun > Muzzle chain as the ground vehicles.
"""
import math

from air import STARBOARD, two_tone
from kit import (AFTERBURNER, DARK, GLASS, RUBBER, SOOT, STEEL, TAILLIGHT, TEAM, HEADLIGHT, barrel, bomb, fin, paint, section)

DRAB = paint("55735A")
DRAB_PANEL = paint("3F5B4E")
DRAB_BELLY = paint("6C8A70")
HOKUM = paint("59623C")
HOKUM_PANEL = paint("5C5043")
HOKUM_BELLY = paint("8E9A8C")
CANOPY = paint("2F4F74", edge=1.8)


def rotor(node, hub, radius, chord, blades, phase=0.0, axis="z", droop=0.12, sweep=0.18):
    """Hub plus broad blades; a team-colour band near the tips draws a ring when spinning."""
    x, y, z = hub

    def at(along, across, drop):
        c, s = math.cos(angle), math.sin(angle)
        u, w = along * c - across * s, along * s + across * c
        return (x + u, y + w, z - drop) if axis == "z" else (x - drop, y + u, z + w)

    for i in range(blades):
        angle = math.radians(phase) + math.tau * i / blades
        root, knee = radius * 0.1, radius * 0.94
        fin(node, (at(root, chord * 0.32, 0), at(root, -chord * 0.5, 0)), (at(knee, chord * 0.32, droop), at(knee, -chord * 0.5, droop)),
            chord * 0.2, [(0.8, DARK), (0.93, TEAM), (1.0, DARK)], mirror=False)
        fin(node, (at(knee, chord * 0.32, droop), at(knee, -chord * 0.5, droop)),
            (at(radius, chord * 0.32 - sweep, droop), at(radius, -chord * 0.5 - sweep * 0.6, droop)), chord * 0.08, [(1.0, STEEL)], mirror=False)
        tip = [at(a, b, 0) for a, b in ((0, -chord * 0.22), (0, chord * 0.22), (radius * 0.13, chord * 0.2), (radius * 0.13, -chord * 0.2))]
        lift = chord * 0.16
        node.convex([(p[0], p[1], p[2] + d) if axis == "z" else (p[0] + d, p[1], p[2]) for p in tip for d in (-lift, lift)], STEEL, 0.03)
    top = chord * 0.45
    ends = ((x, y, z - top), (x, y, z + top)) if axis == "z" else ((x - top, y, z), (x + top, y, z))
    node.cyl(*ends, chord * 0.5, DARK, seg=10, bevel=0.05)


def exhaust(node, x, y, z, r):
    """Short pipe out of the nacelle's dark rear face with a small glowing throat."""
    node.lathe((x, y, z), (0, -1, 0), [(0, r), (0.16, r), (0.16, r * 0.72), (0.06, r * 0.68)], [STEEL, STEEL.lit(), SOOT],
               seg=10, mirror=True, cap=AFTERBURNER)


def rocket_pod(node, x, y, z, length, r, colour):
    """Drum with a ring of dark tubes in the face."""
    node.lathe((x, y - length / 2, z), (0, 1, 0), [(0, r * 0.55), (length * 0.18, r), (length - 0.06, r), (length, r - 0.06)],
               [colour, colour, colour.lit()], seg=10, mirror=True, cap=STEEL)
    for i in range(5):
        a = math.tau * (i + 0.25) / 5
        node.lathe((x + math.cos(a) * r * 0.55, y + length / 2, z + math.sin(a) * r * 0.55), (0, 1, 0), [(0, r * 0.2), (0.02, r * 0.2)],
                   SOOT, seg=6, mirror=True, caps=(False, True))


def missile_rack(node, x, y, z, columns, rows, length, r, colour, tip):
    """Block of stubby guided missiles under a pylon."""
    pitch = r * 2.3
    node.box((x, y - 0.1, z + rows * pitch / 2 + 0.03), (0.16, length * 0.7, 0.14), DARK, 0.03, mirror=True)
    for i in range(columns):
        for j in range(rows):
            cx, cz = x + (i - (columns - 1) / 2) * pitch, z + (j - (rows - 1) / 2) * pitch
            node.lathe((cx, y - length / 2, cz), (0, 1, 0), [(0, r), (length * 0.84, r), (length * 0.97, r * 0.55), (length, 0)],
                       [colour, tip, tip], seg=6, mirror=True, caps=(True, False))


def ah64(v):
    """AH-64E Apache: narrow stepped tandem cockpit, nose sensors, mast radar, tail rotor."""
    hull = v.node("Hull")
    skin = two_tone(DRAB, DRAB_BELLY)
    hull.loft([section(4.75, 0.3, -0.1, -0.7, -0.4, 0.6), section(4.2, 0.52, 0.14, -0.92, -0.4, 0.6), section(2.8, 0.64, 0.4, -1.08, -0.4, 0.6),
               section(0.9, 0.72, 0.96, -1.1, -0.2, 0.6), section(-1.6, 0.68, 0.96, -0.98, -0.1, 0.6), section(-3.4, 0.46, 0.72, -0.5, 0.1, 0.7),
               section(-8.7, 0.24, 0.52, 0.0, 0.25, 0.8), section(-9.1, 0.12, 0.42, 0.1, 0.25, 0.8)], skin)
    # Stepped canopies: flat panes, gunner low in front, pilot raised behind.
    hull.convex([(x, y, z) for x, y, z in ((-0.4, 4.0, 0.12), (0.4, 4.0, 0.12), (-0.3, 3.3, 0.9), (0.3, 3.3, 0.9), (-0.34, 2.45, 0.98), (0.34, 2.45, 0.98),
                                           (-0.56, 2.45, 0.2), (0.56, 2.45, 0.2))], CANOPY, 0.03)
    hull.convex([(x, y, z) for x, y, z in ((-0.44, 2.55, 0.8), (0.44, 2.55, 0.8), (-0.34, 2.0, 1.5), (0.34, 2.0, 1.5), (-0.38, 1.0, 1.54), (0.38, 1.0, 1.54),
                                           (-0.62, 2.4, 0.3), (0.62, 2.4, 0.3), (-0.62, 0.9, 0.5), (0.62, 0.9, 0.5))], CANOPY, 0.03)
    for y, z, w in ((2.5, 0.95, 0.84), (0.98, 1.5, 0.92)):
        hull.box((0, y, z), (w, 0.12, 0.16), DRAB, 0.03)
    for y0, z0, y1, z1, w in ((3.95, 0.2, 3.3, 0.93, 0.32), (2.5, 0.95, 2.0, 1.53, 0.35)):
        hull.cyl((w, y0, z0), (w * 0.92, y1, z1), 0.045, DRAB, seg=5, bevel=0.0, mirror=True, caps=(False, False))
    # Nose sensors: targeting drum with twin windows, night eye on top.
    hull.cyl((-0.42, 4.95, -0.42), (0.42, 4.95, -0.42), 0.34, DRAB_PANEL, seg=12, bevel=0.06)
    hull.box((0.2, 5.24, -0.38), (0.26, 0.12, 0.3), GLASS, 0.03, mirror=True)
    hull.cyl((0, 4.72, -0.12), (0, 4.72, 0.16), 0.2, DRAB_PANEL, seg=10, bevel=0.05)
    hull.box((0, 4.9, 0.05), (0.2, 0.08, 0.14), GLASS, 0.02)
    # Cheek fairings, transmission hump, engines with dark mouths and hot exhausts.
    hull.box((0.76, 1.9, -0.55), (0.36, 3.5, 0.62), DRAB_PANEL, 0.12, top=(0.7, 0.92), mirror=True)
    hull.box((0, -0.35, 1.12), (0.86, 2.6, 0.5), DRAB, 0.12, top=(0.7, 0.75))
    hull.loft([section(y, w, 0.68 + h, 0.68 - h, 0.68, 0.7, x=1.08) for y, w, h in ((0.75, 0.38, 0.4), (0.5, 0.44, 0.46), (-1.5, 0.44, 0.46), (-2.4, 0.34, 0.34))],
              lambda f: SOOT if abs(f.normal.y) > 0.9 else skin(f), mirror=True)
    exhaust(hull, 1.08, -2.4, 0.68, 0.24)
    hull.box((1.12, -1.2, 1.16), (0.4, 1.3, 0.08), DRAB_PANEL, 0.03, mirror=True)
    # Stub wings with Hellfires inside and rocket pods outside.
    fin(hull, ((0.6, 0.55, -0.12), (0.6, -0.85, -0.12)), ((2.75, 0.3, -0.2), (2.75, -0.75, -0.2)), 0.26, [(0.35, DRAB), (0.75, TEAM), (1.0, DRAB)])
    missile_rack(hull, 1.55, -0.05, -0.72, 2, 2, 1.75, 0.13, DRAB_PANEL, STEEL)
    hull.box((2.35, -0.2, -0.36), (0.12, 0.8, 0.26), DARK, 0.02, mirror=True)
    rocket_pod(hull, 2.35, -0.1, -0.74, 1.8, 0.3, DRAB_PANEL)
    # Tail: swept fin, low stabilator, spine panel.
    fin(hull, ((0, -7.6, 0.3), (0, -9.2, 0.3)), ((0, -9.0, 2.55), (0, -9.75, 2.55)), 0.3, [(0.78, DRAB), (1.0, TEAM)], mirror=False)
    fin(hull, ((0.1, -8.35, 0.12), (0.1, -9.25, 0.12)), ((1.75, -8.55, 0.12), (1.75, -9.25, 0.12)), 0.14, [(0.75, DRAB_PANEL), (1.0, DRAB)])
    hull.box((0, -4.4, 0.7), (0.5, 1.5, 0.07), TEAM, 0.02, rot=(1.9, 0, 0))
    # Fixed gear with fat tyres.
    for x0, y0, z0, x1, y1, z1 in ((0.6, 2.3, -0.8, 1.02, 1.35, -1.55), (0.6, 1.0, -0.8, 1.02, 1.35, -1.55)):
        hull.cyl((x0, y0, z0), (x1, y1, z1), 0.09, DRAB_PANEL, seg=6, mirror=True, bevel=0.0)
    hull.cyl((0.96, 1.35, -1.6), (1.26, 1.35, -1.6), 0.38, RUBBER, seg=12, bevel=0.08, mirror=True)
    hull.cyl((0, -8.3, 0.1), (0, -8.75, -0.45), 0.07, DRAB_PANEL, seg=6, bevel=0.0)
    hull.cyl((-0.08, -8.78, -0.5), (0.08, -8.78, -0.5), 0.2, RUBBER, seg=10, bevel=0.05)
    # Mast with the Longbow radar dome that stays still above the rotor.
    hull.cyl((0, 0, 1.2), (0, 0, 2.5), 0.15, STEEL, seg=8, bevel=0.0)
    hull.lathe((0, 0, 2.36), (0, 0, 1), [(0, 0.45), (0.12, 0.68), (0.36, 0.68), (0.52, 0.42), (0.55, 0.0001)],
               [DRAB_PANEL, DRAB, DRAB.lit(), DRAB], seg=14, caps=(True, False))
    hull.box((0.24, 4.62, -0.74), (0.18, 0.2, 0.12), HEADLIGHT, 0.0, mirror=True)
    hull.box((2.78, -0.2, -0.2), (0.07, 0.4, 0.1), STARBOARD, 0.0)
    hull.box((-2.78, -0.2, -0.2), (0.07, 0.4, 0.1), TAILLIGHT, 0.0)

    main = v.node("Rotor", (0, 0, 1.98))
    rotor(main, (0, 0, 1.98), 7.3, 0.62, 4, phase=45)
    tail = v.node("RotorTail", (-0.4, -9.05, 1.75))
    rotor(tail, (-0.4, -9.05, 1.75), 1.4, 0.26, 4, phase=30, axis="x", droop=0.0, sweep=0.0)

    turret = v.node("Turret", (0, 2.45, -1.05))
    turret.cyl((0, 2.45, -1.32), (0, 2.45, -1.0), 0.3, DARK, seg=12)
    tip = (0, 4.0, -1.42)
    gun = v.node("Gun", (0, 2.45, -1.42), "Turret")
    gun.box((0, 2.35, -1.42), (0.28, 0.95, 0.26), DRAB_PANEL, 0.06)
    barrel(gun, tip, [(2.8, 0.09), (3.1, 0.085), (3.12, 0.06), (3.8, 0.055), (3.82, 0.09)], STEEL, seg=8)
    v.empty("Muzzle", tip, "Gun")
    v.empty("EngineL", (-1.08, -2.5, 0.68))
    v.empty("EngineR", (1.08, -2.5, 0.68))
    v.empty("HardpointL", (-1.55, 0.9, -0.72))
    v.empty("HardpointR", (1.55, 0.9, -0.72))


def ka52(v):
    """Ka-52 Alligator (Hokum-B): broad side-by-side cockpit, tall coaxial mast, no tail rotor."""
    hull = v.node("Hull")
    skin = two_tone(HOKUM, HOKUM_BELLY)
    hull.loft([section(5.62, 0.26, -0.22, -0.68, -0.44, 0.85), section(5.42, 0.48, -0.08, -0.84, -0.44, 0.8), section(4.9, 0.72, 0.06, -0.94, -0.42, 0.75), section(4.3, 0.87, 0.18, -1.0, -0.4, 0.75),
               section(2.9, 1.0, 0.36, -1.08, -0.35, 0.7), section(0.8, 1.02, 0.95, -1.08, -0.2, 0.7), section(-1.6, 0.88, 1.0, -0.92, -0.1, 0.7),
               section(-3.4, 0.56, 0.74, -0.5, 0.1, 0.75), section(-7.4, 0.3, 0.56, 0.0, 0.25, 0.85), section(-8.1, 0.12, 0.42, 0.14, 0.27, 0.9)], skin)
    # Wide faceted canopy with a centre post.
    hull.convex([(x, y, z) for x, y, z in ((-0.62, 4.15, 0.14), (0.62, 4.15, 0.14), (-0.56, 3.05, 1.2), (0.56, 3.05, 1.2), (-0.6, 1.7, 1.34), (0.6, 1.7, 1.34),
                                           (-0.94, 3.2, 0.2), (0.94, 3.2, 0.2), (-0.94, 1.5, 0.5), (0.94, 1.5, 0.5), (-0.5, 1.2, 1.1), (0.5, 1.2, 1.1))], CANOPY, 0.04)
    hull.cyl((0, 4.12, 0.2), (0, 3.02, 1.24), 0.06, HOKUM, seg=5, bevel=0.0, caps=(False, False))
    hull.box((0, 2.35, 1.31), (0.14, 1.5, 0.1), HOKUM, 0.03, rot=(-5, 0, 0))
    hull.cyl((0.6, 4.05, 0.22), (0.57, 3.03, 1.23), 0.05, HOKUM, seg=5, bevel=0.0, mirror=True, caps=(False, False))
    hull.convex([(x, y, z) for x in (-0.74, 0.74) for y, z in ((3.12, 1.1), (2.96, 1.1), (3.1, 1.27), (2.94, 1.28))], HOKUM, 0.03)
    # Sensor ball under the chin and a big nose radome seam.
    hull.lathe((0, 4.35, -0.92), (0, 0, -1), [(0, 0.24), (0.12, 0.34), (0.36, 0.34), (0.5, 0.2), (0.54, 0.0001)], [DARK, HOKUM_PANEL, HOKUM_PANEL, HOKUM_PANEL],
               seg=12, caps=(False, False))
    hull.box((0, 4.67, -1.16), (0.3, 0.08, 0.22), GLASS, 0.03)
    # Shoulder engines with round dust filters and outward exhausts.
    hull.loft([section(y, w, 0.82 + h, 0.82 - h, 0.82, 0.85, x=1.12) for y, w, h in ((1.35, 0.3, 0.3), (1.05, 0.44, 0.44), (-1.2, 0.46, 0.44), (-2.1, 0.36, 0.34))],
              lambda f: SOOT if abs(f.normal.y) > 0.9 else skin(f), mirror=True)
    hull.lathe((1.12, 1.3, 0.82), (0, 1, 0), [(0, 0.2), (0.16, 0.2), (0.24, 0.1)], [HOKUM_PANEL, HOKUM_PANEL.lit()], seg=10, mirror=True, cap=HOKUM_PANEL)
    exhaust(hull, 1.12, -2.1, 0.82, 0.24)
    hull.box((0, -0.3, 1.18), (1.1, 2.9, 0.5), HOKUM_PANEL, 0.12, top=(0.66, 0.72))
    # Long wings: missile packs, rocket pods, tip pods.
    fin(hull, ((0.8, 0.45, 0.05), (0.8, -1.05, 0.05)), ((3.6, 0.05, -0.05), (3.6, -0.95, -0.05)), 0.28, [(0.3, HOKUM), (0.62, TEAM), (1.0, HOKUM)])
    missile_rack(hull, 1.85, -0.2, -0.6, 3, 2, 1.9, 0.13, HOKUM_PANEL, STEEL)
    hull.box((2.85, -0.4, -0.2), (0.12, 0.8, 0.3), DARK, 0.02, mirror=True)
    rocket_pod(hull, 2.85, -0.3, -0.6, 1.8, 0.32, HOKUM_PANEL)
    bomb(hull, 3.66, -0.4, -0.05, 1.5, 0.15, HOKUM_PANEL, DARK)
    # Tail: tall centre fin plus end plates on the stabiliser.
    fin(hull, ((0, -5.9, 0.4), (0, -8.2, 0.3)), ((0, -7.6, 2.3), (0, -8.7, 2.3)), 0.28, [(0.62, HOKUM), (0.86, TEAM), (1.0, HOKUM_PANEL)], mirror=False)
    fin(hull, ((0.1, -6.5, 0.3), (0.1, -7.5, 0.3)), ((1.75, -6.7, 0.3), (1.75, -7.5, 0.3)), 0.16, [(1.0, HOKUM_PANEL)])
    fin(hull, ((1.75, -6.4, -0.35), (1.75, -7.5, -0.35)), ((1.75, -7.0, 1.25), (1.75, -7.8, 1.25)), 0.14, [(0.75, HOKUM), (1.0, TEAM)])
    hull.box((0, -3.9, 0.74), (0.62, 1.5, 0.07), TEAM, 0.02, rot=(2.5, 0, 0))
    # Tall coaxial mast.
    hull.cyl((0, 0, 1.2), (0, 0, 3.3), 0.2, STEEL, seg=10, bevel=0.0)
    hull.cyl((0, 0, 1.35), (0, 0, 1.6), 0.42, DARK, seg=12)
    hull.box((0.3, 5.36, -0.66), (0.18, 0.16, 0.12), HEADLIGHT, 0.0, mirror=True)
    hull.box((3.6, 0.1, -0.02), (0.1, 0.14, 0.1), STARBOARD, 0.0)
    hull.box((-3.6, 0.1, -0.02), (0.1, 0.14, 0.1), TAILLIGHT, 0.0)

    upper = v.node("Rotor", (0, 0, 3.2))
    rotor(upper, (0, 0, 3.2), 7.2, 0.62, 3, phase=30)
    lower = v.node("RotorLower", (0, 0, 2.0))
    rotor(lower, (0, 0, 2.0), 7.2, 0.62, 3, phase=90)

    # 30 mm cannon on the starboard cheek.
    turret = v.node("Turret", (1.12, 0.9, -0.72))
    turret.box((1.12, 0.9, -0.72), (0.3, 1.0, 0.5), HOKUM_PANEL, 0.07)
    tip = (1.24, 4.0, -0.78)
    gun = v.node("Gun", (1.24, 1.1, -0.78), "Turret")
    gun.box((1.24, 1.15, -0.78), (0.26, 1.2, 0.28), DARK, 0.05)
    barrel(gun, tip, [(1.7, 0.1), (2.2, 0.095), (2.22, 0.065), (3.72, 0.06), (3.74, 0.1)], STEEL, seg=8)
    v.empty("Muzzle", tip, "Gun")
    v.empty("EngineL", (-1.12, -2.2, 0.82))
    v.empty("EngineR", (1.12, -2.2, 0.82))
    v.empty("HardpointL", (-1.85, 0.8, -0.6))
    v.empty("HardpointR", (1.85, 0.8, -0.6))


BUILDERS = {f.__name__: f for f in (ah64, ka52)}
