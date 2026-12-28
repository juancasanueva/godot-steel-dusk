"""From collected parts to game asset: hidden face removal, baked AO, glTF export."""
import math
from pathlib import Path

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

from kit import Triangle

AO_FLOOR = 0.48          # darkest AO factor
BURIED = 0.62            # contact AO for corners sunk into other parts
RAYS = 56
TURRET_YAWS = ((0, 0.55), (90, 0.15), (180, 0.15), (270, 0.15))


def hemisphere(count, uniform=False):
    """Deterministic spiral of directions around +Z (cosine weighted by default)."""
    golden = math.pi * (3 - math.sqrt(5))
    out = []
    for i in range(count):
        t = (i + 0.5) / count
        z = 1 - t * 0.97 if uniform else math.sqrt(1 - t)
        r = math.sqrt(1 - z * z)
        out.append(Vector((r * math.cos(i * golden), r * math.sin(i * golden), z)))
    return out


AO_DIRECTIONS = hemisphere(RAYS)
CULL_DIRECTIONS = hemisphere(28, uniform=True)


def basis(normal):
    helper = Vector((1, 0, 0)) if abs(normal.x) < 0.8 else Vector((0, 1, 0))
    u = normal.cross(helper).normalized()
    return Matrix((u, normal.cross(u), normal)).transposed()


def tree_of(nodes):
    verts, faces = [], []
    for node in nodes:
        base = len(verts)
        verts += node.verts
        faces += [[base + i for i in tri.v] for tri in node.tris]
    return BVHTree.FromPolygons(verts, faces) if faces else None


BODY, WEAPONS = ("Hull", "TrackL", "TrackR"), ("Turret", "Gun")


def shade_group(name):
    """Which neighbours shade a node: body and weapons see each other, a rotor only itself."""
    return "body" if name in BODY else "weapons" if name in WEAPONS else name


def rigid_groups(vehicle):
    """Sets of nodes that never move against each other."""
    body = [n for name, n in vehicle.nodes.items() if name in BODY]
    return [body] + [[n] for name, n in vehicle.nodes.items() if name not in BODY]


def surface_samples(a, b, c, spacing=0.11):
    """Points all over a triangle, dense enough to find narrow gaps between covering parts."""
    longest = max((a - b).length, (b - c).length, (c - a).length)
    steps = max(3, min(14, math.ceil(longest / spacing)))
    return [(a * (i + 1 / 3) + b * (j + 1 / 3) + c * (steps - i - j - 2 / 3)) / steps
            for i in range(steps) for j in range(steps - i)]


def cull_hidden(vehicle):
    """Drop triangles that cannot see out of their own rigid group."""
    removed = 0
    for group in rigid_groups(vehicle):
        tree = tree_of(group)
        for node in group:
            kept = []
            for tri in node.tris:
                a, b, c = (node.verts[i] for i in tri.v)
                normal = (b - a).cross(c - a)
                if normal.length < 1e-9:
                    removed += 1
                    continue
                normal.normalize()
                frame = basis(normal)
                samples = surface_samples(a, b, c)
                if any(tree.ray_cast(p + normal * 0.004, frame @ d)[0] is None for p in samples for d in CULL_DIRECTIONS):
                    kept.append(tri)
                else:
                    removed += 1
            node.tris = kept
    return removed


class Occlusion:
    """Soft ambient occlusion, averaged over turret headings for the body."""

    def __init__(self, vehicle, reach):
        self.reach, self.air, self.cache = reach, vehicle.air, {}
        weapons = [vehicle.nodes[name] for name in WEAPONS if name in vehicle.nodes]
        self.body, self.weapons = tree_of(rigid_groups(vehicle)[0]), tree_of(weapons)
        self.rotors = {name: tree_of([n]) for name, n in vehicle.nodes.items() if name.startswith("Rotor")}
        self.pivot = vehicle.nodes["Turret"].origin if weapons else None

    def _nearest(self, tree, origin, direction):
        hit = tree.ray_cast(origin, direction, self.reach)
        if hit[0] is None:
            return self.reach, False
        return hit[3], hit[1].dot(direction) > 0

    def at(self, position, normal, group):
        key = (group, *(round(c, 3) for c in position), *(round(c, 2) for c in normal))
        if key not in self.cache:
            self.cache[key] = self._bake(position, normal, group)
        return self.cache[key]

    def _bake(self, position, normal, group):
        frame = basis(normal)
        origin = position + normal * 0.012
        moving = group == "weapons"
        body = self.rotors.get(group, self.body)
        weapons = None if group in self.rotors else self.weapons
        yaws = TURRET_YAWS if weapons and not moving else ((0, 1.0),)
        turned = []
        for yaw, weight in yaws:
            spin = Matrix.Rotation(math.radians(-yaw), 3, "Z")
            turned.append((spin, self.pivot + spin @ (origin - self.pivot) if self.pivot else origin, weight))
        shade, inside = 0.0, 0
        for local in AO_DIRECTIONS:
            direction = frame @ local
            near, buried = self._nearest(body, origin, direction)
            own_buried = buried
            if weapons:
                total = 0.0
                for spin, start, weight in turned:
                    distance, behind = self._nearest(weapons, start, spin @ direction)
                    if moving and distance < near:
                        own_buried = behind
                    total += weight * min(near, distance)
                near = total
            inside += own_buried
            block = (1 - near / self.reach) ** 1.4 if near < self.reach else 0.0
            if direction.z < -0.02 and not self.air:
                ground = origin.z / -direction.z
                block = max(block, 0.55 * max(0.0, 1 - ground / (self.reach * 1.3)))
            shade += block
        if inside > RAYS * 0.45:
            return 0.75 if self.air else BURIED
        return max(AO_FLOOR, 1 - (0.6 if self.air else 0.85) * shade / RAYS)


def refine(vehicle, occlusion, budget):
    """Split long edges where AO bends, so soft shadows need no dense mesh."""
    count = sum(len(n.tris) for n in vehicle.nodes.values())
    for _ in range(14):
        wanted = []
        for name, node in vehicle.nodes.items():
            group, edges = shade_group(name), {}
            for index, tri in enumerate(node.tris):
                if tri.refine:
                    for k in range(3):
                        i, j = tri.v[k], tri.v[(k + 1) % 3]
                        edges.setdefault((min(i, j), max(i, j)), []).append((index, k))
            for (i, j), users in edges.items():
                a, b = node.verts[i], node.verts[j]
                length = (a - b).length
                if length < 0.3:
                    continue
                error = 0.0
                for index, k in users:
                    tri = node.tris[index]
                    n0, n1 = tri.n[k], tri.n[(k + 1) % 3]
                    mid = occlusion.at((a + b) / 2, (n0 + n1).normalized(), group)
                    ends = [occlusion.at(node.verts[tri.v[k]], n0, group),
                            occlusion.at(node.verts[tri.v[(k + 1) % 3]], n1, group)]
                    error = max(error, abs(mid - sum(ends) / 2))
                if error > 0.045:
                    wanted.append((-error * min(length, 1.5), name, (i, j), users))
        wanted.sort(key=lambda w: w[:3])
        touched, split = set(), 0
        for _, name, (i, j), users in wanted:
            if count + len(users) > budget:
                break
            if any((name, index) in touched for index, _ in users):
                continue
            node = vehicle.nodes[name]
            middle = len(node.verts)
            node.verts.append((node.verts[i] + node.verts[j]) / 2)
            for index, k in users:
                touched.add((name, index))
                tri = node.tris[index]
                a, b, c = k, (k + 1) % 3, (k + 2) % 3
                normal = (tri.n[a] + tri.n[b]).normalized()

                def corner(order):
                    pick = lambda seq, extra: [extra if o is None else seq[o] for o in order]
                    return Triangle(pick(tri.v, middle), pick(tri.n, normal), list(tri.uv), list(tri.travel), tri.paint)

                node.tris[index], extra = corner((a, None, c)), corner((None, b, c))
                node.tris.append(extra)
                count += 1
            split += 1
        if not split:
            break
    return count


def vehicle_material():
    """Preview material reading the Color mask; the game replaces it with its own shader."""
    material = bpy.data.materials.get("Vehicle") or bpy.data.materials.new("Vehicle")
    return material


def build_objects(vehicle, occlusion):
    """Create the Blender node tree in the current scene and return its root."""
    scene = bpy.context.scene
    root = bpy.data.objects.new(vehicle.name, None)
    scene.collection.objects.link(root)
    objects = {None: root}
    material = vehicle_material()
    for name, node in vehicle.nodes.items():
        used = sorted({i for tri in node.tris for i in tri.v})
        remap = {i: k for k, i in enumerate(used)}
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([node.verts[i] - node.origin for i in used], [], [[remap[i] for i in t.v] for t in node.tris])
        group = shade_group(name)
        colours, uvs, travels, normals = [], [], [], []
        for tri in node.tris:
            for k in range(3):
                shade = occlusion.at(node.verts[tri.v[k]], tri.n[k], group) if tri.paint.mask > 0.25 else 1.0
                colours += [c * shade for c in tri.paint.rgb] + [tri.paint.mask]
                uvs += [tri.uv[k][0], 1 - tri.uv[k][1]]            # the exporter flips V
                travels += [tri.travel[k][0], 1 - tri.travel[k][1]]
                normals.append(tri.n[k])
        layer = mesh.uv_layers.new(name="UVMap")
        layer.data.foreach_set("uv", uvs)
        if any(any(t) for tri in node.tris for t in tri.travel):
            mesh.uv_layers.new(name="Travel").data.foreach_set("uv", travels)
        colour = mesh.color_attributes.new("Color", "FLOAT_COLOR", "CORNER")
        colour.data.foreach_set("color", colours)
        mesh.color_attributes.active_color = colour
        mesh.shade_smooth()
        mesh.normals_split_custom_set(normals)
        mesh.materials.append(material)
        obj = bpy.data.objects.new(name, mesh)
        scene.collection.objects.link(obj)
        objects[name] = obj
        parent = vehicle.nodes[node.parent].origin if node.parent else Vector()
        obj.parent, obj.location = objects[node.parent], node.origin - parent
    for name, (origin, parent) in vehicle.empties.items():
        obj = bpy.data.objects.new(name, None)
        scene.collection.objects.link(obj)
        obj.parent, obj.location = objects[parent], origin - (vehicle.nodes[parent].origin if parent else Vector())
    return root


def export(path: Path):
    """Write the whole current scene as one glb."""
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(path), export_format="GLB", export_yup=True, export_apply=False,
        export_texcoords=True, export_normals=True, export_tangents=False,
        export_materials="EXPORT", export_vertex_color="NAME", export_vertex_color_name="Color",
        export_all_vertex_colors=False, export_animations=False, export_cameras=False,
        export_lights=False, export_extras=False, use_selection=False)


def finish(vehicle):
    """Cull, bake and refine; returns (root object, triangle count)."""
    removed = cull_hidden(vehicle)
    occlusion = Occlusion(vehicle, reach=1.5)
    base = sum(len(n.tris) for n in vehicle.nodes.values())
    count = refine(vehicle, occlusion, 4950 if vehicle.air else 8950)
    print(f"[{vehicle.name}] {base} modelled + {count - base} for AO = {count} triangles ({removed} hidden removed)")
    return build_objects(vehicle, occlusion), count
