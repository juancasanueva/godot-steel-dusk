"""Hero renders: the app icon and the menu key art, staged in a small dusk diorama."""
import math
import random

import bpy
from mathutils import Vector

import finish
import studio
from kit import srgb

ORANGE, VIOLET, NIGHT = srgb("FF9A52"), srgb("5B4590"), srgb("1D1A38")
LAMP = srgb("FFC46E")


def place(vehicle_id, position, heading, turret=0.0, elevation=0.0):
    """Build a vehicle, park it and aim its gun. Heading 0 looks along +Y, positive turns left."""
    from build_vehicles import model
    before = set(bpy.data.objects)
    vehicle = model(vehicle_id)
    root, _ = finish.finish(vehicle)
    material = finish.vehicle_material()
    material.name = f"Vehicle {vehicle_id}"
    studio.preview_material(material, vehicle.team, glow=5.0)
    parts = {o.name.split(".")[0]: o for o in set(bpy.data.objects) - before}
    root.location, root.rotation_euler.z = position, math.radians(heading)
    parts["Turret"].rotation_euler.z = math.radians(turret)
    parts["Gun"].rotation_euler.x = math.radians(elevation)
    return parts


def sky(glow_at, glow_size, stops, ambient=0.55):
    """Camera-only backdrop: vertical dusk gradient plus a warm glow; violet light for everything else."""
    studio.world(srgb("7A6FD0"), ambient)
    tree = bpy.context.scene.world.node_tree
    new, link = tree.nodes.new, tree.links.new
    background = next(n for n in tree.nodes if n.type == "BACKGROUND")
    output = next(n for n in tree.nodes if n.type == "OUTPUT_WORLD")
    window, split = new("ShaderNodeTexCoord"), new("ShaderNodeSeparateXYZ")
    link(window.outputs["Window"], split.inputs[0])
    ramp = new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "EASE"
    while len(ramp.color_ramp.elements) < len(stops):
        ramp.color_ramp.elements.new(0.5)
    for element, (at, colour) in zip(ramp.color_ramp.elements, stops):
        element.position, element.color = at, (*colour, 1)
    link(split.outputs["Y"], ramp.inputs[0])
    offset = new("ShaderNodeVectorMath")
    offset.operation = "SUBTRACT"
    offset.inputs[1].default_value = (*glow_at, 0)
    link(window.outputs["Window"], offset.inputs[0])
    squash = new("ShaderNodeVectorMath")
    squash.operation = "DIVIDE"
    squash.inputs[1].default_value = (*glow_size, 1e6)
    link(offset.outputs[0], squash.inputs[0])
    length = new("ShaderNodeVectorMath")
    length.operation = "LENGTH"
    link(squash.outputs[0], length.inputs[0])
    falloff = new("ShaderNodeMapRange")
    falloff.interpolation_type = "SMOOTHERSTEP"
    falloff.inputs["To Min"].default_value, falloff.inputs["To Max"].default_value = 1, 0
    link(length.outputs["Value"], falloff.inputs["Value"])
    glow = new("ShaderNodeMix")
    glow.data_type, glow.blend_type = "RGBA", "SCREEN"
    sockets = {s.identifier: s for s in glow.inputs}
    sockets["B_Color"].default_value = (*ORANGE, 1)
    link(falloff.outputs[0], sockets["Factor_Float"])
    link(ramp.outputs[0], sockets["A_Color"])
    backdrop = new("ShaderNodeBackground")
    link(next(s for s in glow.outputs if s.identifier == "Result_Color"), backdrop.inputs[0])
    rays, mix = new("ShaderNodeLightPath"), new("ShaderNodeMixShader")
    link(rays.outputs["Is Camera Ray"], mix.inputs[0])
    link(background.outputs[0], mix.inputs[1])
    link(backdrop.outputs[0], mix.inputs[2])
    link(mix.outputs[0], output.inputs[0])


def solid(kind, material, location, scale, rotation=0.0, bevel=0.0, **options):
    getattr(bpy.ops.mesh, f"primitive_{kind}_add")(location=location, **options)
    obj = bpy.context.object
    obj.scale, obj.rotation_euler.z = scale, math.radians(rotation)
    obj.data.materials.append(material)
    if bevel:
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        modifier = obj.modifiers.new("Bevel", "BEVEL")
        modifier.width, modifier.segments = bevel, 3
    if kind != "plane":
        obj.data.shade_smooth() if kind != "cube" else None
    return obj


class Diorama:
    """The map's look in miniature: asphalt, kerbs, lamps, clustered trees, lit houses."""

    def __init__(self):
        plain = studio.plain_material
        self.asphalt = plain("Asphalt", srgb("4A4258"), 0.75)
        self.pavement = plain("Pavement", srgb("8C7C8C"), 0.9)
        self.kerb = plain("Kerb", srgb("D9CBD2"), 0.8)
        self.line = plain("Line", srgb("E9E2EA"), 0.8)
        self.pole = plain("Pole", srgb("2B2740"), 0.6)
        self.bulb = plain("Bulb", LAMP, 0.5, 9.0)
        self.window = plain("Window", srgb("FFD488"), 0.5, 1.7)
        self.trunk = plain("Trunk", srgb("5A4038"), 0.9)
        self.leaves = [plain(f"Leaf{i}", srgb(c), 0.8) for i, c in enumerate(("3F8A4C", "357A48", "4C9A50"))]
        self.dark = plain("Dark", srgb("3A3458"), 0.9)
        self.walls = [plain(f"Wall{i}", srgb(c), 0.9) for i, c in enumerate(("6E6790", "7C5F6E", "5B567E", "8A7484"))]

    def lamp(self, x, y, power=900, height=7.0):
        solid("cylinder", self.pole, (x, y, height / 2), (0.09, 0.09, height / 2), vertices=12)
        solid("uv_sphere", self.bulb, (x, y, height + 0.2), (0.32,) * 3, segments=24, ring_count=12)
        studio.spot((x, y, height - 0.2), (x, y, 0), srgb("FFB566"), power, size=125, radius=0.3)

    def tree(self, x, y, size, rng):
        solid("cylinder", self.trunk, (x, y, size * 0.5), (size * 0.1, size * 0.1, size * 0.5), vertices=10)
        for i in range(9):
            a, r = math.tau * i / 8, 0 if i == 8 else size * 0.42
            at = (x + math.cos(a) * r, y + math.sin(a) * r, size * (1.25 + 0.3 * (i % 2) + (0.35 if i == 8 else 0)))
            solid("ico_sphere", rng.choice(self.leaves), at, (size * rng.uniform(0.38, 0.5),) * 3, subdivisions=4)

    def house(self, x, y, wide, deep, high, rng, lit=True):
        solid("cube", rng.choice(self.walls) if lit else self.dark, (x, y, high / 2), (wide / 2, deep / 2, high / 2), bevel=0.12)
        solid("cube", self.pavement if lit else self.dark, (x, y, high), (wide / 2 + 0.15, deep / 2 + 0.15, 0.22), bevel=0.08)
        for floor in range(int(high // 3)):
            for i in range(int(wide // 2.2)):
                if rng.random() < (0.45 if lit else 0.08):
                    along = (i + 0.5) * 2.2 - (wide // 2.2) * 1.1
                    solid("cube", self.window, (x + along, y - deep / 2 - 0.02, floor * 3 + 1.8), (0.6, 0.04, 0.55))


def look(position, target, lens):
    data = bpy.data.cameras.new("Camera")
    data.lens, data.clip_end = lens, 2000
    cam = bpy.data.objects.new("Camera", data)
    bpy.context.scene.collection.objects.link(cam)
    cam.location = position
    cam.rotation_euler = (Vector(target) - Vector(position)).to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam


def app_icon(path, size=1024, samples=160):
    studio.reset()
    parts = place("leopard2a7", (0, 0, 0), 0, turret=-17, elevation=3)
    solid("plane", studio.plain_material("Ground", srgb("5A3A5E"), 0.9), (0, 0, 0), (300, 300, 1), size=2)
    sky((0.5, 0.56), (0.75, 0.5), ((0.0, srgb("FF8B4A")), (0.5, srgb("FF8B4A")), (0.68, srgb("C2558A")), (1.0, srgb("3B2A78"))))
    look((6.3, 12.0, 3.1), (0.3, 1.0, 1.42), 63)
    studio.sun((-0.95, -0.25, -0.5), srgb("FFD0A0"), 5.0)
    # The blue rim must not wash out the ground's gradient.
    rim, tank = studio.sun((0.8, 0.75, -0.3), srgb("8FA6FF"), 3.0), bpy.data.collections.new("Tank")
    for obj in parts.values():
        tank.objects.link(obj)
    rim.light_linking.receiver_collection = tank
    studio.sun((-0.2, -0.95, -0.3), srgb("9A7BFF"), 1.3)
    studio.spot((2.5, 6.5, 8), (0.8, 2.5, 0), srgb("FFB060"), 1500, size=60, radius=1.0)
    studio.render(path, size, size, samples, transparent=False)


def key_art(path, width=2048, height=1152, samples=160):
    studio.reset()
    rng = random.Random(4)
    place("leopard2a7", (5.8, 17.0, 0), 136, turret=-7, elevation=3)
    place("t90m", (-3.4, 23.6, 0), -136, turret=-15, elevation=5)
    scenery = Diorama()
    solid("plane", scenery.asphalt, (0, 60, 0), (400, 400, 1), size=2)
    # Road dashes, far pavement with a pale kerb, and the town behind it.
    for i in range(16):
        solid("cube", scenery.line, (-26 + i * 4.6, 20.2, 0.012), (1.1, 0.1, 0.012))
    solid("cube", scenery.pavement, (0, 50, 0.07), (120, 19, 0.09))
    solid("cube", scenery.kerb, (0, 30.9, 0.09), (120, 0.16, 0.11))
    for x, power in ((-6.5, 3500), (4.6, 9000), (14.5, 9000), (25, 6000)):
        scenery.lamp(x, 31.8, power)
    for x, size in ((-21, 2.6), (-11.5, 2.5), (-1.2, 2.2), (9.6, 2.6), (19.5, 2.3), (29, 2.6)):
        scenery.tree(x, 35 + rng.uniform(-1, 1), size, rng)
    for x, wide, high in ((-37, 14, 9), (-20, 14, 12), (-4, 13, 9), (11, 13, 12), (27, 14, 9), (44, 15, 12)):
        scenery.house(x, 50, wide, 10, high, rng, lit=x > -15)
    sky((0.68, 0.66), (0.46, 0.4), ((0.0, NIGHT), (0.45, srgb("6B3F78")), (0.75, srgb("3E2F6E")), (1.0, NIGHT)), ambient=0.36)
    look((0.0, 1.5, 2.9), (-1.25, 28, 4.1), 36)
    studio.sun((-0.9, 0.45, -0.42), srgb("FFA968"), 2.4)
    studio.sun((0.6, -0.8, -0.3), srgb("8D9BFF"), 0.9)
    studio.spot((-2.5, 7, 9), (4.2, 15.8, 0.9), srgb("FFCB94"), 6500, size=60, radius=0.8)
    studio.spot((-5.0, 16, 8), (-1.8, 23, 1.0), srgb("FFC78E"), 7500, size=55, radius=0.8)
    studio.render(path, width, height, samples, transparent=False)
