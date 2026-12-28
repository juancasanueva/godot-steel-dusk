"""Dusk studio: preview material, lighting, framing and still renders."""
import math

import bpy
from mathutils import Vector

from kit import srgb

TEAM_COLOURS = {"nato": srgb("4DA3FF"), "russia": srgb("FF5A4D")}


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def preview_material(material, team, glow=6.0):
    """Shade the Color attribute the way the game does: paint, team accent or lamp."""
    material.use_nodes = True
    tree = material.node_tree
    tree.nodes.clear()

    def node(kind, **inputs):
        made = tree.nodes.new(kind)
        for key, value in inputs.items():
            setattr(made, key, value)
        return made

    link = tree.links.new
    colour = node("ShaderNodeVertexColor", layer_name="Color")
    is_team = node("ShaderNodeMath", operation="COMPARE")
    is_team.inputs[1].default_value, is_team.inputs[2].default_value = 0.5, 0.25
    is_lamp = node("ShaderNodeMath", operation="LESS_THAN")
    is_lamp.inputs[1].default_value = 0.25
    tint = node("ShaderNodeMix", data_type="RGBA", blend_type="MULTIPLY")
    sockets = {s.identifier: s for s in tint.inputs}
    sockets["B_Color"].default_value = (*TEAM_COLOURS[team], 1)
    surface = node("ShaderNodeBsdfPrincipled")
    surface.inputs["Roughness"].default_value = 0.5
    surface.inputs["Specular IOR Level"].default_value = 0.35
    lamp = node("ShaderNodeEmission")
    lamp.inputs["Strength"].default_value = glow
    mix, out = node("ShaderNodeMixShader"), node("ShaderNodeOutputMaterial")
    link(colour.outputs["Alpha"], is_team.inputs[0])
    link(colour.outputs["Alpha"], is_lamp.inputs[0])
    link(is_team.outputs[0], sockets["Factor_Float"])
    link(colour.outputs["Color"], sockets["A_Color"])
    link(next(s for s in tint.outputs if s.identifier == "Result_Color"), surface.inputs["Base Color"])
    link(colour.outputs["Color"], lamp.inputs["Color"])
    link(is_lamp.outputs[0], mix.inputs[0])
    link(surface.outputs[0], mix.inputs[1])
    link(lamp.outputs[0], mix.inputs[2])
    link(mix.outputs[0], out.inputs[0])


def plain_material(name, colour, roughness=0.8, emission=0.0):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    surface = next(n for n in material.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    surface.inputs["Base Color"].default_value = (*colour, 1)
    surface.inputs["Roughness"].default_value = roughness
    surface.inputs["Emission Color"].default_value = (*colour, 1)
    surface.inputs["Emission Strength"].default_value = emission
    return material


def sun(direction, colour, energy, angle=8):
    data = bpy.data.lights.new("Sun", "SUN")
    data.color, data.energy, data.angle = colour, energy, math.radians(angle)
    lamp = bpy.data.objects.new("Sun", data)
    bpy.context.scene.collection.objects.link(lamp)
    lamp.rotation_euler = Vector(direction).to_track_quat("-Z", "Y").to_euler()
    return lamp


def spot(location, target, colour, power, size=60, radius=0.5):
    data = bpy.data.lights.new("Spot", "SPOT")
    data.color, data.energy, data.spot_size = colour, power, math.radians(size)
    data.spot_blend, data.shadow_soft_size = 0.9, radius
    lamp = bpy.data.objects.new("Spot", data)
    bpy.context.scene.collection.objects.link(lamp)
    lamp.location = location
    lamp.rotation_euler = (Vector(target) - Vector(location)).to_track_quat("-Z", "Y").to_euler()
    return lamp


def world(colour, strength):
    scene = bpy.context.scene
    scene.world = bpy.data.worlds.new("Dusk")
    scene.world.use_nodes = True
    background = next(n for n in scene.world.node_tree.nodes if n.type == "BACKGROUND")
    background.inputs[0].default_value = (*colour, 1)
    background.inputs[1].default_value = strength


def dusk_lights(view):
    """Warm key from camera left, violet fill, blue rim from behind. `view` points at the subject."""
    flat = Vector((view.x, view.y, 0)).normalized()
    right = Vector((flat.y, -flat.x, 0))
    world(srgb("8C86D8"), 0.75)
    sun(flat * 0.55 + right * 0.9 + Vector((0, 0, -0.62)), srgb("FFD0A0"), 4.6)
    sun(flat * 0.8 - right * 0.9 + Vector((0, 0, -0.5)), srgb("8E7BFF"), 1.1)
    sun(-flat * 1.0 - right * 0.7 + Vector((0, 0, -0.55)), srgb("86A8FF"), 2.6)


def camera(azimuth, elevation, target=(0, 0, 0), distance=30, lens=80):
    """Camera looking at the target; azimuth 0 is straight ahead of the vehicle (+Y), positive to its right."""
    data = bpy.data.cameras.new("Camera")
    data.lens, data.clip_end = lens, 1000
    cam = bpy.data.objects.new("Camera", data)
    scene = bpy.context.scene
    scene.collection.objects.link(cam)
    scene.camera = cam
    a, e = math.radians(azimuth), math.radians(elevation)
    offset = Vector((math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))
    cam.location = Vector(target) + offset * distance
    cam.rotation_euler = (-offset).to_track_quat("-Z", "Y").to_euler()
    return cam, -offset


def frame(cam, objects, margin=1.04):
    """Slide and dolly the camera until the objects fill the picture."""
    scene = bpy.context.scene
    aspect = scene.render.resolution_x / scene.render.resolution_y
    bpy.context.view_layer.update()
    points = [o.matrix_world @ v.co for o in objects if o.type == "MESH" for v in o.data.vertices]
    turn = cam.rotation_euler.to_matrix()
    half = 18 / cam.data.lens                                  # tan of the half field of view (36 mm sensor)
    hx, hy = (half, half / aspect) if aspect >= 1 else (half * aspect, half)
    local = [turn.transposed() @ p for p in points]
    # Solve each axis exactly: the closest camera that still sees both extremes.
    best_z, centre = None, []
    for axis, h in ((0, hx / margin), (1, hy / margin)):
        high = max(p[axis] + p.z * h for p in local)
        low = min(p[axis] - p.z * h for p in local)
        centre.append(((high + low) / 2, h))
        z = (high - low) / (2 * h)
        best_z = z if best_z is None else max(best_z, z)
    position = []
    for axis, h in ((0, hx), (1, hy)):
        high = max((p[axis]) / (best_z - p.z) for p in local)
        low = min((p[axis]) / (best_z - p.z) for p in local)
        c = 0.0
        for _ in range(30):                                    # balance the borders
            high = max((p[axis] - c) / (best_z - p.z) for p in local)
            low = min((p[axis] - c) / (best_z - p.z) for p in local)
            c += (high + low) / 2 * best_z * 0.5
        position.append(c)
    cam.location = turn @ Vector((*position, best_z))


def render(path, width, height, samples=48, transparent=True):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.seed = 7
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 4
    scene.render.film_transparent = transparent
    scene.render.resolution_x, scene.render.resolution_y = width, height
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA" if transparent else "RGB"
    scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
