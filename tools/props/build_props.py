"""Model the map props: blender -b --python-exit-code 1 -P tools/props/build_props.py [-- preview.png]

Vertex colour RGB is linear albedo with occlusion. Alpha is a mask: 1 takes the instance tint, 0.5 keeps its own
colour, 0 is a light source. Mesh names ending in _1 and _2 are the middle and far detail levels.
"""

import math
import random
import sys
from pathlib import Path

import bmesh
import bpy
import numpy as np

OUT = Path(__file__).resolve().parents[2] / "assets" / "props" / "props.glb"
TINTED, OWN, LIGHT = 1.0, 0.5, 0.0


def linear(rgb):
    return tuple((c / 255 / 12.92) if c / 255 <= 0.04045 else ((c / 255 + 0.055) / 1.055) ** 2.4 for c in rgb)


def publish(name, verts, faces, colours, smooth=True):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], [tuple(f) for f in faces])
    mesh.validate()
    layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    layer.data.foreach_set("color", np.asarray(colours, np.float32).ravel())
    mesh.color_attributes.active_color = layer
    mesh.polygons.foreach_set("use_smooth", [smooth] * len(mesh.polygons))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    return obj


def icosphere(level):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=level, radius=1)
    v = np.array([p.co[:] for p in bm.verts])
    f = np.array([[q.index for q in p.verts] for p in bm.faces])
    bm.free()
    return v, f


def clump(blobs, level, top, bottom, trunk=None):
    """Union of puffy spheres: buried triangles are dropped and creases are darkened."""
    unit, tris = icosphere(level)
    centres, radii = np.array([b[:3] for b in blobs], float), np.array([b[3] for b in blobs], float)
    low, high = (centres[:, 2] - radii).min(), (centres[:, 2] + radii).max()
    V, F, C, base = [], [], [], 0
    for i, (c, r) in enumerate(zip(centres, radii)):
        p = unit * r * np.array([1, 1, 0.94]) + c
        gap = np.full(len(p), 9.0)
        for j, (c2, r2) in enumerate(zip(centres, radii)):
            if i != j:
                gap = np.minimum(gap, np.linalg.norm((p - c2) / np.array([1, 1, 0.94]), axis=1) - r2)
        keep = tris[(gap[tris] > -0.02 * r).any(1)]
        h = np.clip((p[:, 2] - low) / (high - low), 0, 1)
        shade = 0.5 + 0.5 * np.clip(gap / (0.5 * r) + 0.15, 0, 1)
        up = 0.80 + 0.20 * unit[:, 2]
        rgb = (np.outer(1 - h, bottom) + np.outer(h, top)) * (shade * up)[:, None]
        used = np.unique(keep)
        remap = np.full(len(p), -1)
        remap[used] = np.arange(len(used))
        V.append(p[used])
        F += (remap[keep] + base).tolist()
        C.append(np.column_stack([rgb[used], np.full(len(used), TINTED)]))
        base += len(used)
    if trunk:
        radius, height, sides = trunk
        colour = linear((112, 76, 62))
        ring = [(math.cos(a) , math.sin(a)) for a in np.linspace(0, math.tau, sides, endpoint=False)]
        tv = [(x * radius * 1.35, y * radius * 1.35, -0.4) for x, y in ring] + [(x * radius * 0.8, y * radius * 0.8, height) for x, y in ring]
        V.append(np.array(tv))
        F += [[base + k, base + (k + 1) % sides, base + sides + (k + 1) % sides, base + sides + k] for k in range(sides)]
        C.append(np.array([(*[x * (0.75 if k < sides else 0.5) for x in colour], OWN) for k in range(2 * sides)]))
    return np.vstack(V), F, np.vstack(C)


def crown(rng, count, radius, height, lift, squash=1.0):
    """Spheres spread over an egg-shaped crown."""
    out = [(0, 0, lift + height * 0.5, radius * 0.78)]
    for k in range(count):
        t = (k + 0.5) / count
        z = 1 - 2 * t
        a = k * 2.39996 + rng.uniform(-0.25, 0.25)
        ring = math.sqrt(1 - z * z)
        out.append((math.cos(a) * ring * radius * 0.66, math.sin(a) * ring * radius * 0.66,
                    lift + height * (0.5 + z * 0.34) * squash, radius * rng.uniform(0.44, 0.58)))
    return out


def trees():
    green_top, green_low = linear((104, 176, 84)), linear((40, 104, 66))
    rng = random.Random(4)
    round_ = crown(rng, 11, 3.1, 5.6, 2.4)
    oval = crown(rng, 12, 2.5, 7.4, 2.3)
    for name, blobs, trunk in (("tree_round", round_, (0.3, 4.4, 6)), ("tree_oval", oval, (0.26, 4.2, 6))):
        publish(name, *clump(blobs, 2, green_top, green_low, trunk))
        big = [(x, y, z, r * 1.12) for x, y, z, r in blobs[:1] + blobs[1::2]]
        publish(name + "_1", *clump(big, 1, green_top, green_low, (trunk[0], trunk[1], 4)))
        c = np.array(blobs)
        middle = (c[:, 2].max() + c[:, 2].min()) / 2
        rx = np.linalg.norm(c[:, :2], axis=1).max() + 1.2
        v, f, col = clump([(0, 0, 0, 1.0)], 1, green_top, green_low)
        v = v * np.array([rx, rx, (c[:, 2].max() - c[:, 2].min()) / 2 + 1.5]) + np.array([0, 0, middle])
        col[:, :3] *= 0.88
        publish(name + "_2", v, f, col)
    top, low = linear((66, 138, 92)), linear((26, 82, 70))
    cone = [(0, 0, 1.9 + k * 1.25, 1.95 * (1 - k / 7.6)) for k in range(7)]
    publish("tree_cone", *clump(cone, 2, top, low, (0.22, 1.4, 5)))
    publish("tree_cone_1", *clump(cone[::2], 1, top, low, (0.22, 1.4, 4)))
    v, f, col = clump([(0, 0, 0, 1.0)], 1, top, low)
    v = v * np.array([1.8, 1.8, 5]) + np.array([0, 0, 5.0])
    v[:, :2] *= np.clip(1.25 - v[:, 2:3] / 10, 0.1, 1)
    publish("tree_cone_2", v, f, col)
    bush = [(0, 0, 0.55, 0.85), (0.7, 0.2, 0.4, 0.62), (-0.6, 0.35, 0.42, 0.6), (0.05, -0.65, 0.4, 0.58)]
    publish("bush", *clump(bush, 1, green_top, green_low))
    v, f, col = clump([(0, 0, 0.45, 1.05)], 1, green_top, green_low)
    publish("bush_1", v, f, col)


class Solid:
    """Bevelled primitives merged into one vertex-coloured mesh."""

    def __init__(self):
        self.v, self.f, self.c = [], [], []

    def _take(self, bm, colour, alpha, shade=0.72):
        bm.verts.index_update()
        zs = [p.co.z for p in bm.verts]
        low, high = min(zs), max(zs)
        base = len(self.v)
        rgb = linear(colour)
        for p in bm.verts:
            k = shade + (1 - shade) * (p.co.z - low) / max(high - low, 1e-6)
            self.v.append(tuple(p.co))
            self.c.append((*[x * k for x in rgb], alpha))
        self.f += [[base + q.index for q in p.verts] for p in bm.faces]
        bm.free()

    def profile(self, pts, width, colour, alpha=OWN, bevel=0.08, taper=1.0, shade=0.72, segments=1):
        """Extrude a side profile given as (y forward, z up) across x, narrowing the top by taper."""
        bm = bmesh.new()
        zs = [z for _, z in pts]
        w = lambda z: width / 2 * (1 - (1 - taper) * (z - min(zs)) / max(max(zs) - min(zs), 1e-6))  # noqa: E731
        left = [bm.verts.new((-w(z), y, z)) for y, z in pts]
        right = [bm.verts.new((w(z), y, z)) for y, z in pts]
        n = len(pts)
        bm.faces.new(left)
        bm.faces.new(right[::-1])
        for k in range(n):
            bm.faces.new((left[k], right[k], right[(k + 1) % n], left[(k + 1) % n]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel:
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=segments, affect="EDGES", profile=0.6, clamp_overlap=True)
        self._take(bm, colour, alpha, shade)

    def box(self, centre, size, colour, alpha=OWN, bevel=0.0, shade=0.8):
        (x, y, z), (a, b, c) = centre, size
        bm = bmesh.new()
        bmesh.ops.create_cube(bm, size=1)
        for p in bm.verts:
            p.co = (x + p.co.x * a, y + p.co.y * b, z + p.co.z * c)
        if bevel:
            bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect="EDGES", profile=0.6)
        self._take(bm, colour, alpha, shade)

    def cylinder(self, a, b, r0, r1, colour, alpha=OWN, sides=10, shade=0.8):
        bm = bmesh.new()
        a, b = np.array(a, float), np.array(b, float)
        axis = (b - a) / np.linalg.norm(b - a)
        side = np.cross(axis, [0, 0, 1] if abs(axis[2]) < 0.9 else [1, 0, 0])
        side /= np.linalg.norm(side)
        up = np.cross(axis, side)
        rings = [[bm.verts.new(tuple(c + (side * math.cos(t) + up * math.sin(t)) * r))
                  for t in np.linspace(0, math.tau, sides, endpoint=False)] for c, r in ((a, r0), (b, r1))]
        for k in range(sides):
            bm.faces.new((rings[0][k], rings[0][(k + 1) % sides], rings[1][(k + 1) % sides], rings[1][k]))
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        self._take(bm, colour, alpha, shade)

    def ball(self, centre, radius, colour, alpha=OWN, level=2):
        v, f = icosphere(level)
        base = len(self.v)
        self.v += [tuple(p) for p in v * radius + np.array(centre)]
        self.c += [(*linear(colour), alpha)] * len(v)
        self.f += (f + base).tolist()

    def publish(self, name, angle=38):
        obj = publish(name, self.v, self.f, self.c)
        obj.data.set_sharp_from_angle(angle=math.radians(angle))
        return obj


def cars():
    glass, tyre, white = (44, 48, 72), (38, 34, 44), (252, 252, 252)
    shapes = {
        "car_hatch": (4.1, 1.8, [(-2.02, 0.34), (2.02, 0.34), (2.02, 0.72), (1.1, 0.95), (-2.0, 0.98)],
                      [(-1.9, 0.92), (1.0, 0.92), (0.25, 1.48), (-1.55, 1.5)]),
        "car_sedan": (4.7, 1.84, [(-2.3, 0.34), (2.3, 0.34), (2.3, 0.7), (1.3, 0.92), (-2.28, 0.95)],
                      [(-1.6, 0.9), (1.15, 0.9), (0.35, 1.42), (-0.95, 1.43)]),
        "car_van": (5.2, 2.0, [(-2.55, 0.4), (2.55, 0.4), (2.55, 1.0), (1.9, 1.15), (-2.55, 1.2)],
                    [(-2.52, 1.1), (1.95, 1.1), (1.25, 2.12), (-2.5, 2.18)]),
    }
    for name, (length, width, body, cabin) in shapes.items():
        s = Solid()
        s.profile(body, width, white, TINTED, 0.11, 0.96)
        s.profile(cabin, width * 0.9, glass, OWN, 0.06, 0.82)
        top = [(y, z) for y, z in cabin[2:]]
        y0, y1 = min(p[0] for p in top), max(p[0] for p in top)
        s.box((0, (y0 + y1) / 2, max(p[1] for p in top) + 0.0), (width * 0.76, y1 - y0 + 0.1, 0.09), white, TINTED, 0.035)
        wheel = 0.33 if name != "car_van" else 0.38
        for x in (-1, 1):
            for y in (-length * 0.31, length * 0.31):
                s.cylinder((x * (width / 2 - 0.2), y, wheel), (x * (width / 2 + 0.03), y, wheel), wheel, wheel, tyre, OWN, 9)
            s.box((x * width * 0.34, length / 2 - 0.02, 0.62), (0.36, 0.08, 0.14), (255, 244, 214))
            s.box((x * width * 0.36, -length / 2 + 0.02, 0.74), (0.28, 0.08, 0.14), (214, 44, 40))
        s.publish(name)
        far = Solid()
        far.profile(body, width, white, TINTED, 0)
        far.profile(cabin, width * 0.9, glass, OWN, 0, 0.82)
        far.box((0, (y0 + y1) / 2, max(p[1] for p in top)), (width * 0.76, y1 - y0 + 0.1, 0.09), white, TINTED)
        far.publish(name + "_1")


def street():
    pole = (92, 84, 104)
    s = Solid()
    s.cylinder((0, 0, -0.3), (0, 0, 0.7), 0.14, 0.1, pole, OWN, 6)
    s.cylinder((0, 0, 0.7), (0, 0, 4.7), 0.07, 0.055, pole, OWN, 6)
    s.cylinder((0, 0, 4.62), (0, 0, 4.76), 0.16, 0.2, pole, OWN, 8)
    s.ball((0, 0, 5.05), 0.34, (255, 206, 128), LIGHT, 2)
    s.publish("lamp")
    s = Solid()
    s.cylinder((0, 0, -0.4), (0, 0, 15), 0.2, 0.11, pole, OWN, 6)
    s.box((0, 0, 15.2), (2.6, 0.24, 0.16), pole)
    for k in range(4):
        s.box((-0.98 + k * 0.65, 0.1, 15.5), (0.5, 0.26, 0.42), (255, 244, 220), LIGHT, 0.05)
    s.publish("mast")
    s = Solid()
    s.cylinder((-0.65, 0, 0.72), (0.65, 0, 0.72), 0.75, 0.75, (226, 188, 104), OWN, 14, 0.6)
    s.cylinder((-0.67, 0, 0.72), (-0.64, 0, 0.72), 0.5, 0.52, (198, 154, 82), OWN, 12)
    s.cylinder((0.64, 0, 0.72), (0.67, 0, 0.72), 0.52, 0.5, (198, 154, 82), OWN, 12)
    s.publish("bale")
    s = Solid()
    white = (236, 230, 234)
    s.cylinder((0, 0, -1), (0, 0, 78), 2.4, 1.3, white, OWN, 16, 0.85)
    s.profile([(-4.6, 77.6), (2.4, 77.6), (3.2, 79.4), (2.4, 81.2), (-4.6, 81)], 3.2, white, OWN, 0.5)
    s.publish("turbine")
    s = Solid()
    s.ball((0, 0, 0), 1.5, white)
    for k in range(3):
        bm = bmesh.new()
        a = k * math.tau / 3
        rows = [(0.5, 0.9, 0.7), (8, 1.9, 0.42), (22, 1.1, 0.26), (40, 0.28, 0.1)]
        rings = []
        for r, chord, thick in rows:
            corners = [(-chord * 0.35, 0), (0, thick), (chord * 0.65, 0), (0, -thick)]
            rings.append([bm.verts.new((math.cos(a) * r - math.sin(a) * u, w, math.sin(a) * r + math.cos(a) * u)) for u, w in corners])
        for p, q in zip(rings, rings[1:]):
            for i in range(4):
                bm.faces.new((p[i], p[(i + 1) % 4], q[(i + 1) % 4], q[i]))
        bm.faces.new(rings[-1])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        s._take(bm, white, OWN, 0.95)
    s.publish("turbine_rotor", 60)


def preview(path):
    scene = bpy.context.scene
    objs = [o for o in scene.objects if o.type == "MESH" and not o.name.startswith("turbine")]
    mat = bpy.data.materials.new("p")
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    attr = nt.nodes.new("ShaderNodeVertexColor")
    attr.layer_name = "Color"
    nt.links.new(attr.outputs[0], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.8
    x = 0
    for o in objs:
        o.data.materials.append(mat)
        w = max(o.dimensions.x, 1.5)
        o.location = (x + w / 2, 0 if not o.name[-1].isdigit() else 7, 0)
        x += w + 0.8
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    scene.collection.objects.link(cam)
    cam.data.type, cam.data.ortho_scale = "ORTHO", x + 2
    cam.location, cam.rotation_euler = (x / 2, -50, 42), (math.radians(52), 0, 0)
    scene.camera = cam
    sun = bpy.data.objects.new("s", bpy.data.lights.new("s", "SUN"))
    sun.data.energy, sun.rotation_euler = 3.5, (0.8, 0.3, 0.5)
    scene.collection.objects.link(sun)
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    next(n for n in world.node_tree.nodes if n.type == "BACKGROUND").inputs[0].default_value = (0.35, 0.28, 0.5, 1)
    scene.world = world
    scene.render.resolution_x, scene.render.resolution_y = 1900, 420
    scene.view_settings.view_transform = "Standard"
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    trees()
    cars()
    street()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    for o in bpy.context.scene.objects:
        print("PROP", o.name, sum(len(p.vertices) - 2 for p in o.data.polygons), "tris")
    bpy.ops.export_scene.gltf(filepath=str(OUT), export_format="GLB", export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_materials="NONE", export_yup=True, export_texcoords=False, export_animations=False)
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if args:
        preview(args[0])


main()
