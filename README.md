# Steel Dusk

A real-time tank battle between NATO and Russia, fought at dusk over real German cities and fields.
Runs on iPhone, iPad, Linux, macOS and Windows. Built with Godot 4.8.

![Berlin, fighting for the Rotes Rathaus](docs/berlin.jpg)

## Play

1. Install [Godot 4.8](https://godotengine.org/download) and run `godot --path .` in this folder.
2. Choose a map, a side and an enemy commander, then press **To battle**.
3. Hold more control points than the enemy. Every point you hold more, and every vehicle you destroy, costs the enemy tickets. The side that runs out of tickets loses.

| Map | Ground |
|-----|--------|
| Berlin, Hamburg, Cologne, Frankfurt, Dresden | City centres |
| Fulda Gap, Magdeburg Börde | Open fields, villages, wind farm |

![Cologne, tanks in front of the cathedral](docs/cologne.jpg)

### Controls

| Action | iPhone and iPad | Mouse and keyboard |
|--------|-----------------|--------------------|
| Move the camera | Drag with one finger | WASD, arrows or middle drag |
| Rotate the camera | Turn two fingers | Right drag, or Q and E |
| Zoom | Pinch with two fingers | Wheel |
| Select a vehicle | Tap it | Click it |
| Select several | Hold, then drag a box | Drag a box |
| Select all of one type | Double tap | Double click |
| Move | Tap the ground | Click the ground |
| Attack | Tap an enemy | Click an enemy |
| Attack-move, stop | Buttons beside the minimap | F, X |
| Select all, centre on selection | Button beside the minimap | C, Space |
| Groups | – | Ctrl+1 to 9, then 1 to 9 |

### Worth knowing

- Side and rear armour is thin: flank heavy tanks.
- Tank guns and howitzers cannot hit aircraft. Autocannons and mobile SAMs can.
- Without a SAM nearby an air strike always gets through. With one it is usually shot down first.
- Air strikes and barrages cannot be called on the enemy headquarters.

![Magdeburg Börde](docs/boerde.jpg)

## Export

Install the Godot 4.8 export templates once (Editor > Manage Export Templates), then:

```bash
godot --headless --path . --export-release Linux      # build/linux
godot --headless --path . --export-release Windows    # build/windows
godot --headless --path . --export-release macOS      # build/macos
```

The macOS and Windows builds are not signed or notarised, so both systems warn on first start.

### iPhone and iPad

This part needs a Mac with Xcode and an Apple developer team.

1. In Godot open Project > Export > iOS. Enter your **App Store Team ID** and change the bundle identifier if you want your own.
2. Run `godot --headless --path . --export-release iOS`.
3. Open `build/ios/SteelDusk.xcodeproj` in Xcode, choose your device and press Run.

If a device runs warm or slow, choose **Balanced** or **Battery** under Settings > Graphics.

## Rebuild the assets

Scripts in `tools/` generate everything in `maps/` and `assets/`, except the fonts, the shaders and the interface icons.

| What | Command | Needs |
|------|---------|-------|
| Maps | `cd tools && uv run python -m mapgen.build [id...]` | uv, internet the first time |
| Vehicles, unit icons, key art | `blender -b -P tools/models/build_vehicles.py -- [id...]` | Blender |
| Trees, lamps, parked cars | `blender -b -P tools/props/build_props.py` | Blender |
| Sounds and music | `cd tools && uv run python audio/synth.py [name...]` | uv, ffmpeg |

To add a place, add an entry with its latitude and longitude to `tools/mapgen/maps.json` and build it.
The menu lists every file in `maps/`.

Cities are drawn larger than life so that tanks fit the small streets: 1.4 times wider and 1.2 times taller (`CITY_SCALE` in `tools/mapgen/build.py`). Fields keep their real size.

## Test

```bash
godot --headless --path . -s tests/run_tests.gd                                     # game rules, camera, touch
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/flow.tscn            # menu, maps, battle and back
cd tools && uv run pytest -q                                                        # map pipeline
python3 tools/models/check_vehicles.py                                              # vehicle models
godot --headless --fixed-fps 20 --path . res://tests/sim.tscn -- berlin 420 7       # unattended battle: map, seconds, seed
godot --headless --fixed-fps 20 --path . res://tests/strikes.tscn -- fulda 30       # SAMs against air strikes
```

`tests/play.gd` plays the real game with injected touches, clicks and keys. Its header lists the steps it understands.

## Where things are

| Folder | Content |
|--------|---------|
| `src/core` | Rules without scenes: units, damage, capture, economy, settings |
| `src/map` | Loads a map file and builds terrain, buildings, trees, navigation |
| `src/battle` | Units, weapons, helicopters, support strikes, enemy commander |
| `src/camera`, `src/control` | Camera, touch gestures, orders |
| `src/ui`, `src/fx`, `src/audio` | Menu, HUD, effects, sound |

## Credits

- Map data © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors, available under the Open Database License. The files in `maps/` are derived from it.
- Elevation: [Terrain Tiles](https://registry.opendata.aws/terrain-tiles/) by Mapzen, hosted on AWS.
- Font: Barlow Semi Condensed, SIL Open Font License (`assets/fonts/OFL.txt`).
- Vehicles, props, icons, sounds and music were made for this game.
