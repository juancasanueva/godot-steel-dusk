"""Build every Steel Dusk vehicle and defence from scratch.

    blender -b --python-exit-code 1 -P tools/models/build_vehicles.py -- [ids...] [--icons] [--art] [--preview DIR]

Without ids all vehicles are exported to assets/vehicles. Without ids and flags
the icons and the hero art are rendered too. With ids alone only those models
are exported, and with --art alone only the art is rendered. Without
--python-exit-code Blender reports success even when this script fails.
"""
import argparse
import math
import sys
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
sys.dont_write_bytecode = True

import air      # noqa: E402
import defences  # noqa: E402
import depots   # noqa: E402
import finish   # noqa: E402
import helicopters  # noqa: E402
import kit      # noqa: E402
import nato     # noqa: E402
import russia   # noqa: E402
import studio   # noqa: E402
import trucks   # noqa: E402

ASSETS = HERE.parents[1] / "assets"
BUILDERS = {**nato.BUILDERS, **russia.BUILDERS, **air.BUILDERS, **helicopters.BUILDERS, **defences.BUILDERS, **trucks.BUILDERS, **depots.BUILDERS}
TEAMS = {**{k: "nato" for k in nato.BUILDERS}, **{k: "russia" for k in russia.BUILDERS},
         "f35": "nato", "drone": "nato", "missile": "nato", "ah64": "nato", "su34": "russia", "ka52": "russia",
         **{k: "nato" for k in (*defences.BUILDERS, *trucks.BUILDERS, *depots.BUILDERS)}}
PREVIEWS = {"front": (38, 24), "rear": (215, 30), "side": (90, 3), "top": (0, 88), "rts": (60, 48), "low": (62, 9), "nose": (12, 12)}


def model(vehicle_id):
    flies = vehicle_id in air.BUILDERS or vehicle_id in helicopters.BUILDERS
    vehicle = kit.Vehicle(vehicle_id, TEAMS[vehicle_id], air=flies, budget=4950 if flies or vehicle_id in defences.BUILDERS or vehicle_id in depots.BUILDERS else 8950)
    BUILDERS[vehicle_id](vehicle)
    return vehicle


def still(path, azimuth, elevation, width, height, samples=48, crop_rotors=False):
    """One lit portrait of the exported scene; its studio objects are removed afterwards.

    `crop_rotors` frames the airframe and lets the long blades leave the picture."""
    scene = bpy.context.scene
    before = set(scene.objects)
    scene.render.resolution_x, scene.render.resolution_y = width, height
    cam, view = studio.camera(azimuth, elevation)
    studio.dusk_lights(view)
    subject = [o for o in before if o.type == "MESH" and not (crop_rotors and o.name.startswith("Rotor"))]
    studio.frame(cam, subject, margin=1.15 if crop_rotors else 1.04)
    studio.render(path, width, height, samples)
    for obj in set(scene.objects) - before:
        bpy.data.objects.remove(obj)


def plan(options):
    """The vehicles to export, whether to render their icons and whether to render the art."""
    everything = not (options.icons or options.art or options.preview or options.ids)
    only_art = options.art and not (options.icons or options.preview)
    return options.ids or ([] if only_art else list(BUILDERS)), options.icons or everything, options.art or everything


def one_of(known):
    """Accepts one of the known names. Argparse's own choices refuse an empty list."""
    def convert(text):
        if text not in known:
            raise argparse.ArgumentTypeError(f"unknown name {text}, choose from {', '.join(known)}")
        return text
    return convert


def read(words):
    parser = argparse.ArgumentParser(prog="build_vehicles.py")
    parser.add_argument("ids", nargs="*", type=one_of(BUILDERS), help="vehicles to export, all when left out")
    parser.add_argument("--icons", action="store_true", help="also render the unit icons")
    parser.add_argument("--art", action="store_true", help="also render the app icon and the key art")
    parser.add_argument("--preview", type=Path, help="write review renders to this directory instead of icons")
    parser.add_argument("--views", default="front,rear,side,top", type=lambda text: [one_of(PREVIEWS)(v) for v in text.split(",")],
                        help=f"review renders to make, from {','.join(PREVIEWS)}")
    return parser.parse_args(words)


def main():
    options = read(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    vehicles, icons, art_too = plan(options)

    for vehicle_id in vehicles:
        studio.reset()
        vehicle = model(vehicle_id)
        finish.finish(vehicle)
        finish.export(ASSETS / "vehicles" / f"{vehicle_id}.glb")
        studio.preview_material(finish.vehicle_material(), vehicle.team, glow=3.0)
        if vehicle_id in SHOWN_ELEVATION:
            bpy.data.objects["Gun"].rotation_euler.x = math.radians(SHOWN_ELEVATION[vehicle_id])
        if icons and vehicle_id not in trucks.BUILDERS and vehicle_id not in depots.BUILDERS:  # Nobody can buy these.
            still(ASSETS / "icons/units" / f"{vehicle_id}.png", *(ICON_VIEWS.get(vehicle_id, (38, 20))), 384, 256, 128,
                  crop_rotors=vehicle_id in helicopters.BUILDERS)
            if vehicle_id in defences.BUILDERS:  # One model for both sides, but a picture for each.
                studio.preview_material(finish.vehicle_material(), "russia", glow=3.0)
                still(ASSETS / "icons/units" / f"{vehicle_id}_russia.png", *ICON_VIEWS[vehicle_id], 384, 256, 128)
                studio.preview_material(finish.vehicle_material(), vehicle.team, glow=3.0)
        if options.preview:
            for view in options.views:
                still(options.preview / f"{vehicle_id}_{view}.png", *PREVIEWS[view], 640, 430, 12)
    if art_too:
        import art
        art.app_icon(ASSETS / "icons/app_icon.png")
        art.key_art(ASSETS / "icons/key_art.png")


# Missile launchers are exported level like every gun, but pose better raised.
SHOWN_ELEVATION = {"iris_t": 38, "pantsir": 24}
ICON_VIEWS = {"f35": (32, 28), "su34": (32, 28), "drone": (32, 26), "missile": (60, 14), "ah64": (40, 16), "ka52": (40, 16),
              "sandbags": (24, 24), "traps": (24, 24), "nest": (34, 30), "at_gun": (42, 24)}

if __name__ == "__main__":
    main()
