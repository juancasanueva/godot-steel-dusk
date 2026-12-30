"""Aircraft: origin at the centre of mass, single Hull mesh, engine empties."""
import math

from kit import (AFTERBURNER, DARK, GLASS, SOOT, STEEL, TAILLIGHT, TEAM, HEADLIGHT, bomb, fin, jet_nozzle, paint, section)

GREY = paint("93A3B8")
SLATE = paint("74859C")
BELLY = paint("A9B7C7")
COCKPIT = paint("3A4E70", edge=1.6)
NAVY = paint("4C6A8A")
STORM = paint("3C5672")
SKY = paint("8FB6CC")
STARBOARD = paint("4DFF9A", 0.0, 1.0)


def two_tone(top, belly):
    return lambda face: belly if face.normal.z < -0.25 else top


def intake(node, rings, colour):
    """Lofted air intake whose front cap is a dark mouth; mirrored."""
    node.loft(rings, lambda face: SOOT if face.normal.y > 0.8 and len(face.verts) > 4 else colour(face), bevel=0.0, mirror=True)


def f35(v):
    hull = v.node("Hull")
    skin = two_tone(GREY, BELLY)
    hull.loft([section(7.85, 0.05, 0.02, -0.06, -0.02), section(7.3, 0.4, 0.22, -0.32, -0.04), section(6.2, 0.84, 0.56, -0.62, 0.0),
               section(4.8, 1.12, 0.84, -0.76, 0.05), section(3.0, 1.28, 0.98, -0.88, 0.1), section(0.5, 1.5, 1.05, -0.92, 0.15),
               section(-2.5, 1.45, 0.92, -0.8, 0.12), section(-5.0, 1.0, 0.72, -0.62, 0.05), section(-6.3, 0.72, 0.68, -0.6, 0.04)], skin)
    # Diamond intakes that blend into the shoulders.
    intake(hull, [[(0.8, y, -0.62 * k), (1.62 * w, y, -0.5 * k), (1.95 * w, y, 0.12), (1.5 * w, y, 0.62 * k), (0.8, y, 0.62 * k)]
                  for y, w, k in ((3.6, 0.92, 0.95), (2.6, 1.0, 1.1), (-1.5, 1.02, 1.15), (-4.4, 0.92, 0.9))], skin)
    # Tail booms carrying the stabilisers.
    hull.loft([[(0.9, y, -0.3), (w, y, -0.22), (w, y, 0.3), (0.9, y, 0.45)] for y, w in ((-3.6, 1.8), (-6.4, 1.6), (-6.95, 1.45))],
              skin, 0.05, mirror=True)
    jet_nozzle(hull, 0, -6.2, 0.04, 0.7, 1.15, mirror=False)
    # Bubble canopy with frame.
    hull.loft([section(y, w, t, 0.3, 0.45, 0.95) for y, w, t in ((6.1, 0.14, 0.55), (5.5, 0.52, 1.02), (4.7, 0.68, 1.42), (3.8, 0.66, 1.48), (2.9, 0.52, 1.24), (2.1, 0.2, 1.0))],
              COCKPIT)
    hull.loft([section(y, 0.71, 1.52, 0.35, 0.5, 0.95) for y in (4.0, 3.84)], SLATE)
    # Spine and weapon bay panels.
    hull.box((0, -0.4, 1.05), (0.7, 4.6, 0.12), SLATE, 0.05)
    hull.box((0, -1.7, 1.12), (0.9, 1.3, 0.06), TEAM, 0.02)
    fin(hull, ((1.7, 2.3, 0.12), (1.7, -3.1, 0.12)), ((5.35, -0.7, 0.02), (5.35, -2.2, 0.02)), 0.34, [(0.46, GREY), (0.68, TEAM), (0.92, GREY), (1.0, SLATE)])
    fin(hull, ((1.55, -4.5, 0.05), (1.55, -7.0, 0.05)), ((3.45, -6.5, 0.0), (3.45, -7.75, 0.0)), 0.18, [(0.8, SLATE), (1.0, GREY)])
    fin(hull, ((1.35, -2.7, 0.4), (1.35, -5.7, 0.4)), ((2.45, -4.6, 2.75), (2.45, -6.2, 2.75)), 0.2, [(0.7, GREY), (1.0, TEAM)])
    hull.box((0, 6.35, -0.58), (0.3, 0.4, 0.16), GLASS, 0.04)
    hull.box((5.36, -1.2, 0.02), (0.06, 0.6, 0.08), STARBOARD, 0.0)
    hull.box((-5.36, -1.2, 0.02), (0.06, 0.6, 0.08), TAILLIGHT, 0.0)
    for name in ("EngineL", "EngineR"):
        v.empty(name, (0, -7.4, 0.04))


def su34(v):
    hull = v.node("Hull")
    skin = two_tone(NAVY, SKY)
    # Flat platypus nose with sharp chines, then the humped spine.
    hull.loft([section(11.3, 0.5, 0.05, -0.05, 0.0, 1.0), section(10.9, 0.86, 0.13, -0.12, 0.0, 1.0), section(9.4, 1.28, 0.42, -0.36, 0.0, 1.0),
               section(7.6, 1.46, 0.85, -0.62, 0.02, 0.95), section(5.4, 1.45, 1.2, -0.72, 0.08), section(3.0, 1.4, 1.3, -0.62, 0.1),
               section(0.0, 1.3, 1.05, -0.45, 0.1), section(-4.0, 1.0, 0.72, -0.4, 0.05), section(-7.5, 0.62, 0.5, -0.4, 0.02)], skin)
    hull.lathe((0, -7.2, 0.04), (0, -1, 0), [(0, 0.5), (2.6, 0.42), (4.2, 0.3), (4.5, 0.16), (4.5, 0)], [NAVY, STORM, DARK, DARK], seg=10, caps=(False, False))
    # Broad lifting body between the engines.
    hull.loft([[(-w, y, -0.2), (w, y, -0.2), (w, y, 0.18), (w * 0.86, y, 0.42), (-w * 0.86, y, 0.42), (-w, y, 0.18)]
               for y, w in ((3.4, 1.5), (1.8, 2.5), (-4.5, 2.6), (-8.2, 2.35))], skin, 0.06)
    # Engine nacelles with raked intakes.
    intake(hull, [[(0.62, y - r * 0.0, -1.12 * k), (2.15, y, -1.12 * k), (2.3, y, -0.6), (2.15, y + r, 0.0), (0.62, y + r, 0.0), (0.5, y, -0.6)]
                  for y, r, k in ((2.5, 0.7, 1.0), (1.4, 0.0, 1.05), (-4.5, 0.0, 1.0), (-7.4, 0.0, 0.88))], skin)
    jet_nozzle(hull, 1.42, -7.3, -0.45, 0.66, 1.9)
    # Side-by-side armoured cockpit.
    hull.loft([section(y, w, t, 0.4, 0.55, 0.9) for y, w, t in ((8.9, 0.6, 0.62), (8.1, 1.0, 1.14), (7.2, 1.12, 1.56), (6.3, 1.06, 1.64), (5.2, 0.8, 1.38))], COCKPIT)
    hull.box((0, 7.62, 1.4), (0.12, 1.5, 0.1), NAVY, 0.02, rot=(-25, 0, 0))
    hull.loft([section(y, 1.15, 1.7, 0.45, 0.6, 0.9) for y in (6.75, 6.53)], NAVY)
    hull.box((0, 1.4, 1.2), (0.95, 2.1, 0.08), TEAM, 0.02, rot=(4.5, 0, 0))
    # Root extensions, wings, canards, tails.
    fin(hull, ((1.25, 6.6, 0.08), (1.25, 1.0, 0.08)), ((2.75, 2.2, 0.1), (2.75, 1.0, 0.1)), 0.24, [(1.0, STORM)])
    fin(hull, ((2.3, 2.9, 0.1), (2.3, -4.0, 0.1)), ((7.35, -2.3, 0.0), (7.35, -4.3, 0.0)), 0.42, [(0.44, NAVY), (0.64, TEAM), (0.94, NAVY), (1.0, STORM)])
    fin(hull, ((1.35, 5.9, 0.25), (1.35, 4.3, 0.25)), ((3.3, 4.2, 0.35), (3.3, 3.4, 0.35)), 0.16, [(0.75, STORM), (1.0, NAVY)])
    fin(hull, ((2.3, -6.2, 0.05), (2.3, -9.4, 0.05)), ((4.9, -8.7, 0.0), (4.9, -10.3, 0.0)), 0.22, [(1.0, STORM)])
    fin(hull, ((2.35, -4.4, 0.3), (2.35, -8.6, 0.3)), ((2.75, -7.0, 3.7), (2.75, -8.9, 3.7)), 0.24, [(0.68, NAVY), (0.9, TEAM), (1.0, STORM)])
    for x, y in ((3.6, -1.0), (5.1, -1.9)):
        hull.box((x, y, -0.22), (0.12, 1.3, 0.3), STORM, 0.0, mirror=True)
        bomb(hull, x, y + 0.3, -0.5, 3.0, 0.19, SKY, STEEL)
    hull.box((7.38, -3.1, 0.0), (0.06, 0.7, 0.1), STARBOARD, 0.0)
    hull.box((-7.38, -3.1, 0.0), (0.06, 0.7, 0.1), TAILLIGHT, 0.0)
    v.empty("EngineL", (-1.42, -9.3, -0.45))
    v.empty("EngineR", (1.42, -9.3, -0.45))


def drone(v):
    hull = v.node("Hull")
    # Chunky recon quadcopter with ducted rotors.
    hull.convex([(x, y, z) for x, y, z in ((-0.3, 0.72, 0.0), (0.3, 0.72, 0.0), (-0.44, 0.3, -0.16), (0.44, 0.3, -0.16), (-0.44, 0.3, 0.2), (0.44, 0.3, 0.2),
                                           (-0.42, -0.55, -0.14), (0.42, -0.55, -0.14), (-0.36, -0.55, 0.22), (0.36, -0.55, 0.22), (-0.24, -0.74, 0.04), (0.24, -0.74, 0.04))],
                GREY, 0.06)
    hull.box((0, -0.12, 0.22), (0.52, 0.62, 0.06), TEAM, 0.02)
    hull.box((0, 0.36, 0.2), (0.4, 0.22, 0.1), SLATE, 0.03)
    for sy in (1, -1):
        y = 0.96 * sy
        hull.box((0.62, 0.6 * sy, 0.05), (0.85, 0.2, 0.13), SLATE, 0.04, rot=(0, 0, 45 * sy), mirror=True)
        # Duct ring: a chamfered closed profile.
        hull.lathe((0.98, y, -0.1), (0, 0, 1), [(0.0, 0.46), (0.0, 0.5), (0.05, 0.54), (0.18, 0.54), (0.23, 0.5), (0.23, 0.46), (0.0, 0.46)],
                   [DARK, GREY.lit(), TEAM if sy > 0 else GREY, GREY.lit(), GREY.lit(), DARK], seg=20, mirror=True, caps=(False, False))
        hull.cyl((0.98, y, -0.08), (0.98, y, 0.16), 0.1, STEEL, seg=10, mirror=True)
        hull.box((0.98, y, -0.04), (0.92, 0.07, 0.05), DARK, 0.0, mirror=True, rot=(0, 0, 45 * sy))
        for angle in (20, 140, 260):
            a = math.radians(angle + 25 * sy)
            hull.box((0.98 + math.cos(a) * 0.24, y + math.sin(a) * 0.24, 0.1), (0.4, 0.1, 0.025), SOOT, 0.0, rot=(14, 0, math.degrees(a)), mirror=True)
    # Gimbal camera under the nose.
    hull.cyl((0, 0.45, -0.24), (0, 0.45, -0.08), 0.12, DARK, seg=10)
    hull.lathe((0, 0.3, -0.34), (0, 1, 0), [(0, 0.1), (0.07, 0.18), (0.24, 0.19), (0.33, 0.13), (0.36, 0.12)], [SLATE, SLATE, DARK, STEEL], seg=12, caps=(True, True), cap=GLASS)
    # Skids and lamps.
    for y in (0.35, -0.4):
        hull.box((0.36, y, -0.28), (0.05, 0.07, 0.32), DARK, 0.0, mirror=True, rot=(0, -18, 0))
    hull.box((0.42, -0.02, -0.44), (0.07, 1.15, 0.06), DARK, 0.02, mirror=True)
    hull.box((0.18, 0.7, 0.04), (0.13, 0.05, 0.07), HEADLIGHT, 0.0, mirror=True)
    hull.box((0.0, -0.75, 0.05), (0.2, 0.05, 0.07), TAILLIGHT, 0.0)
    hull.cyl((-0.2, -0.45, 0.2), (-0.2, -0.45, 0.62), 0.018, DARK, seg=4, bevel=0.0)
    v.empty("EngineL", (-0.98, -0.96, 0.05))
    v.empty("EngineR", (0.98, -0.96, 0.05))


def missile(v):
    hull = v.node("Hull")
    # Ballistic missile: ringed body, ogive nose with a coloured tip, stubby wings and tail fins.
    hull.lathe((0, -4.0, 0), (0, 1, 0), [(0.0, 0.5), (0.25, 0.62), (0.9, 0.62), (1.05, 0.56), (4.3, 0.56), (4.42, 0.6), (4.75, 0.6), (4.87, 0.55), (6.3, 0.47), (7.3, 0.3), (8.0, 0.1), (8.12, 0.0)],
               [DARK, SLATE, SLATE, GREY, SLATE, TEAM, SLATE, GREY, GREY, TEAM, TEAM], seg=14, caps=(True, False), cap=SOOT)
    hull.lathe((0, -2.0, 0), (0, 1, 0), [(0.0, 0.57), (0.02, 0.585), (0.5, 0.585), (0.52, 0.57)], [DARK, DARK, DARK], seg=14, caps=(False, False))
    jet_nozzle(hull, 0, -3.95, 0, 0.42, 0.75, mirror=False)
    for quarter in range(4):
        turn = math.radians(45 + 90 * quarter)
        out = (math.cos(turn), math.sin(turn))

        def at(r, y):
            return (out[0] * r, y, out[1] * r)
        fin(hull, (at(0.5, -2.3), at(0.5, -3.9)), (at(1.55, -3.3), at(1.55, -4.15)), 0.14, [(0.62, SLATE), (1.0, TEAM)], mirror=False)
        fin(hull, (at(0.5, 0.1), at(0.5, -1.0)), (at(1.0, -0.6), at(1.0, -1.05)), 0.12, [(1.0, SLATE)], mirror=False)
    v.empty("EngineL", (0, -4.7, 0))
    v.empty("EngineR", (0, -4.7, 0))


BUILDERS = {f.__name__: f for f in (f35, su34, drone, missile)}
