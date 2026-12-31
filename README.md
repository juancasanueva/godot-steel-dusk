# Steel Dusk

A real-time tank battle between BLUE and RED, fought by day and night, in rain and snow, over real German cities, small towns and fields.
Runs on iPhone, iPad, Linux, macOS and Windows, in 14 languages. Built with Godot 4.8.

![The campaign map with the front line](docs/campaign.jpg)

## Play

1. Install [Godot 4.8](https://godotengine.org/download) and run `godot --path .` in this folder.
2. Choose a side, then a place beside the front line, and press **Attack**.
3. Place your vehicles behind the dashed line and press **Start battle**. **Auto** places them for you.
4. Hold more control points than the enemy. Every point you hold more, and every vehicle you destroy, costs the enemy tickets. The side that runs out of its 1200 tickets loses.

### Setting up

![Setting up a defence in Leer: guns, a nest and tank traps around point B](docs/setup.jpg)

Before a battle you have 1400 supplies to spend, and all the time you want. What you do not spend, you keep for reinforcements. The enemy has the same and sets up when the battle starts.

- Choose a card below, then a place behind the line. Select a vehicle to move it, turn it or take it back for its full price.
- Attackers set up near their headquarters. Defenders reach beyond the two points they hold.
- Veterans cost nothing, but take the place of ordinary vehicles in your budget.
- When you fight the same battle again, your last plan is already in place.

### Defences

![Building guns, sandbags and tank traps around a captured flag in Leer](docs/field.jpg)

Defences cost no tickets when they fall, but hold no control points either. A side can have twelve.

| Defence | Use |
|---------|-----|
| Sandbags | Vehicles parked behind them take far less damage from the front |
| Tank traps | Hold up every vehicle until it has broken through |
| Machine gun nest | Stops light vehicles and helicopters, but no tanks |
| Anti-tank gun | Stops tanks and is hard to see until it fires. Weak from the side |

During the battle you can build them around the flags you hold:

- Click the circle of the flag. With vehicles selected, that click sends them there, so click its letter instead. A plus on the letter shows where you can build.
- Choose a card, then places inside the lit ring. A click outside the ring closes it.
- The flag has to be fully yours, with no enemy in its circle.
- A gun or a nest takes 15 seconds, sandbags and tank traps take 5. Until then they are weak and of no use, and nothing is refunded.
- The enemy digs in at its flags too. Flank its guns or shell them.

### Strikes

![A missile hits the guns on Hill 360 in the Fulda Gap](docs/missile.jpg)

The round buttons call in help from outside the map. Choose a strike, then a place.

| Strike | Supply | Wait | Use |
|--------|--------|------|-----|
| Recon drone | 60 | 25 s | Shows an area for 25 seconds |
| Artillery barrage | 170 | 50 s | Ten heavy shells spread over a wide circle |
| Air strike | 260 | 80 s | A jet drops a line of bombs within seconds, unless a SAM shoots it down |
| Missile strike | 320 | 120 s | One huge warhead after seven seconds. Nothing can stop it |

- Both sides see where a missile will land, and an inner ring closes as it comes down. Drive out of the circle in time. Guns cannot.
- The enemy saves its missiles for guns and parked groups, so spread out what you leave behind.

### The enemy commander

| Commander | Supply | Plays like this |
|-----------|--------|-----------------|
| Recruit | 3/4 of yours | Attacks everywhere at once, never repairs and does not see missiles coming |
| Veteran | as much as you | The same, but saves its damaged vehicles and strikes more often |
| Ace | 1.6 times yours | Plans every attack |

Guns at your flags alone do not stop **Ace**. It gathers a group out of their reach, looks with a drone, and lets howitzers and strikes wear them down before everything attacks at once. To beat it:

- Shoot down its drones. Howitzers hit nothing that nobody sees, so keep a SAM near your guns.
- Hunt the howitzers behind the group with helicopters or an air strike.
- Hit the group while it gathers, before it comes for you.

### After the battle

![The battle report: what both sides bought, and the damage it did](docs/report.jpg)

**Battle report** shows for both sides what everything cost beside the damage that it did, how many there were and how many were lost.

- Damage counts at the price of what it hits. Half the health of a tank for 280 supplies is worth 140.
- Sandbags count the damage that they keep off your vehicles. Air defence counts the strike when it shoots down the jet.
- Veterans show a price of 0, because they come for free.

### Campaign

- BLUE attacks from the west, RED from the east. Each side has its own campaign, and progress is saved after every victory.
- Only places that touch your own ground can be attacked. A victory takes the place and moves the front line. After a defeat the line stays where it was.
- The enemy strikes back. After a battle it may march on one of your places at the front, more often under a better commander and after a failed attack. **Defend** the place in your next battle, where you start with the two points near your base, or it falls. Places with a reward are twice as likely to be its target.
- Your three best surviving vehicles with a rank are veterans. They wait at your headquarters before your next battle and keep their rank for as long as they survive.
- You can leave a battle at any time, or close the game. The place then offers **Resume battle**, which opens it paused. Only one battle waits; attacking elsewhere gives it up, after a question.
- The campaign is won when all of Germany is yours. **Start over** gives everything back.
- Drag the map to move it, and pinch or scroll to zoom.
- The game speaks the language of the device, or English when it has no translation for it. The flag in the menu opens all of them: English, German, Spanish, French, Italian, Portuguese, Dutch, Polish, Czech, Turkish, Russian, Chinese, Japanese and Korean.

#### Rewards

Eight places give you something for as long as you hold them. A green sign marks them on the map, and the card of the place says what it is. Two places of the same kind add up.

| Sign | Places | What you get in every battle of the campaign |
|------|--------|------|
| Anchor: port | Hamburg, Wismar | 100 more supply to set up your force |
| Aircraft: airport | Frankfurt, Berlin | One free air strike |
| Chimney: factory | Cologne, Görlitz | Your battle tank, the Leopard 2A7 or the T-90M, costs 20 less |
| Cross: hospital | Tübingen, Dresden | The best vehicle with a rank that you lose comes back for the next battle |

A place counts from the next battle after you took it. If it falls, its reward is gone too. The enemy gets no rewards, and skirmishes have none.

### Missions

![The bridge of Friedrichstadt under attack, with the countdown at the top](docs/mission.jpg)

A white sign on the campaign map marks a place where the attack is a mission: a bridge for Friedrichstadt and Dresden, a truck for Leer and Wismar, a flame for the Fulda Gap and Straubing. In a mission tickets do not count, and a counter-attack on one of these places is an ordinary battle.

**Hold the bridge.** Your spearhead has already taken the bridge in the middle of the map. Set up around it and hold it for six minutes until help arrives.

- Other flags bring supply, but only the bridge decides.
- The enemy comes in waves. Red dots on the countdown show when it gets reinforcements.
- When the bridge falls you have 45 seconds to take it back. When you do, the 45 seconds start anew.
- If the time is up while the bridge is not yours, help cannot cross: take it back to win.

![A convoy in Leer after an air strike](docs/convoy.jpg)

**Bring the convoy through.** Six trucks have to cross the town, past two flags to a third one. Three have to arrive within eight minutes.

- The trucks leave after 45 seconds, or as soon as you press **Set off**. They follow the marked road by themselves and have no weapons.
- They wait before every flag on their road until it is yours, and when they see an enemy ahead. They also drive out of the circle of a strike.
- One button (or T) commands them. **Halt** stops the convoy and **Drive on** lets it go again. **Break through** sends it past a flag or an enemy that it waits for.
- The line at the top shows the road with its flags and the trucks on it. Below it you see how many trucks have arrived (green), are on the road (white) or are lost (red).
- Nobody can build on the road of the convoy.

![Raiders at the fuel stores in the Fulda Gap](docs/raid.jpg)

**Raid behind enemy lines.** Destroy three fuel stores deep in enemy country and leave through the marked place at the edge of the map. At least half of your vehicles have to get out within eight minutes.

- What you set up is all you get, so you start with 500 more supply. There are no reinforcements, no new supply and no defences. What you do not spend pays for drones and strikes.
- Howitzers are too slow to come along, and two helicopters are the most.
- The enemy knows nothing at first. Its garrisons stand at the flags, and patrols drive between them. The small map shows how far those that you have found can see.
- The bar at the top fills while somebody sees you, and empties again when you hide. When it is full, when a store is hit or when you take a flag, the alarm sounds: the enemy hunts you, blocks the way out and gets reinforcements.
- Strikes cannot be called next to the stores. They blow up with a blast that hurts everything around them, so keep your distance.
- The signs below the bar show the stores that are left, and how many vehicles are out of those that you need. A vehicle that is out is safe.

### Skirmish

**Skirmish** at the top of the menu opens every place. Choose side, hour, weather and enemy commander. At a place with a mission you choose between an ordinary battle (**Fight**) and the **Mission**. The campaign and the veterans stay as they are.

### Medals

Fifteen medals reward what you do in the campaign and in skirmishes, six of them in bronze, silver and gold. The button at the top right shows what is still to earn. They are kept on the device, also when a campaign starts over.

![Berlin, fighting for the Rotes Rathaus](docs/berlin.jpg)

| Map | Ground |
|-----|--------|
| Berlin, Hamburg, Cologne, Frankfurt, Dresden | City centres |
| Rothenburg, Tübingen, Straubing, Torgau, Görlitz, Wismar, Leer, Friedrichstadt | Old towns: town walls, market squares, rivers and canals |
| Ummerstadt, Dömitz, Ornbau, Buckow, Tittmoning | Little towns with few buildings: open fields, a harbour, river meadows, two lakes, a castle |
| Fulda Gap, Magdeburg Börde | Open fields, villages, wind farm |

![Cologne, tanks in front of the cathedral](docs/cologne.jpg)

### Time of day and weather

![Rothenburg at noon, in the rain at night, in snow and in fog](docs/weather.jpg)

The card of a place offers four times to attack: dawn, day, dusk and night, each with its forecast. The forecast changes when the front line moves.
Hour and weather go on changing during the battle. The HUD shows both below your supplies; tap them to read what they do. Every effect is the same for both sides.

| Conditions | Effect |
|------------|--------|
| Night | Shorter sight. Vehicles under street lamps are still seen from afar |
| Fog, rain, snow | Shorter sight, worst in fog and in a blizzard |
| Wet ground, snow | Vehicles are slower off the road, above all on wheels |
| Thunderstorm, blizzard | Slower helicopters; shells and bombs stray further |

Shots give a position away in any weather, and radar sees aircraft through all of it. Lightning flashes can be turned off in the settings.

### Controls

| Action | iPhone and iPad | Mouse and keyboard |
|--------|-----------------|--------------------|
| Move the camera | Drag with one finger | WASD, arrows or middle drag |
| Rotate the camera | Turn two fingers | Right drag, or Q and E |
| Zoom | Pinch with two fingers | Wheel |
| Select a vehicle | Tap it | Click it |
| Select several | Hold, then drag a box | Drag a box |
| Add a vehicle to the selection, or remove it | Hold your finger on it | Shift and click it |
| Select all of one type | Double tap | Double click |
| Move | Tap the ground | Click the ground |
| Attack | Tap an enemy | Click an enemy |
| Build at a flag you hold | Tap its circle or its letter | Click its circle or its letter |
| Turn a defence, and any vehicle before the battle | Button beside the minimap | R or Shift+R |
| Before the battle: take back | Button beside the minimap | Delete |
| Attack-move, stop | Buttons beside the minimap | F, X |
| Command the convoy of a mission | Button below its road at the top | T |
| Select all, centre on selection | Button beside the minimap | C, Space |
| Save the selection as a group | The plus above the minimap | The plus, or Ctrl+1 to 9 |
| Call a group, go there | Tap its button, tap it again | Click its button, or 1 to 9 |
| Change a group, for example with one vehicle less | Hold its button: it takes the selection, or dissolves when nothing else is selected | The same, or Ctrl+1 to 9 |

![Four groups above the minimap, the first one selected](docs/groups.jpg)

### Worth knowing

- Split your force into groups. Their buttons show how many vehicles are left and how healthy they are, wherever the camera is.
- Side and rear armour is thin: flank heavy tanks and anti-tank guns.
- Howitzers, air strikes and missiles clear defences from afar.
- Tank guns and howitzers cannot hit aircraft. Autocannons and mobile SAMs can.
- Without a SAM nearby an air strike always gets through. With one it is usually shot down first.
- No strike can hit the enemy headquarters. Only drones may look at it.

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

1. In Godot open Project > Export > iOS. Replace the **App Store Team ID** with your own if you are on another team, and change the bundle identifier if you want your own.
2. Run `godot --headless --path . --export-release iOS`.
3. Open `build/ios/SteelDusk.xcodeproj` in Xcode, choose your device and press Run. The iOS Simulator does not work, because it cannot run the renderer the game uses.
4. To release, set the version players see in Project Settings > Application > Config > Version, raise the build number `version` in the iOS preset, export again, choose **Any iOS Device** and use Product > Archive.

Change settings in the Godot preset, not in Xcode: every export overwrites the Xcode project.

If a device runs warm or slow, choose **Balanced** or **Battery** under Settings > Graphics.

## Rebuild the assets

Scripts in `tools/` generate everything in `maps/` and `assets/`, except the fonts, the shaders and the interface icons.

| What | Command | Needs |
|------|---------|-------|
| Maps | `cd tools && uv run python -m mapgen.build [id...]` | uv, internet the first time |
| Campaign map | `cd tools && uv run python -m mapgen.campaign` | uv, internet the first time |
| Vehicles, defences, unit icons, key art | `blender -b --python-exit-code 1 -P tools/models/build_vehicles.py -- [id...]` | Blender |
| Trees, lamps, parked cars | `blender -b --python-exit-code 1 -P tools/props/build_props.py` | Blender |
| Characters of Russian, Chinese, Japanese and Korean, after changing their texts | `cd tools && uv run --with fonttools python fonts/subset_noto.py <folder>` | uv, the fonts named in the script |
| Sounds and music | `cd tools && uv run python audio/synth.py [name...]` | uv, ffmpeg |

To add a language, give it a column in `translations/words.csv`, an entry in `LANGUAGES` in `src/core/words.gd`, a line in `project.godot` and a flag in `assets/icons/flags`. The tests name what is missing.

To add a place:

1. Add an entry to `tools/mapgen/maps.json` with its name, latitude, longitude and `kind`: `city`, `town` or `fields`.
2. Build it. The output names the five control points that were found. If one does not suit the battle, list better ones under `objectives`, by their name in OpenStreetMap.
3. Build the campaign map. The place gets its own territory, and the ones around it shrink.
4. If holding it should bring a reward, add it to `PLACES` in `src/core/rewards.gd`.

In a town, both bases are placed so that the control points are equally far away for both sides. To check a new battlefield, run about 20 unattended battles with different seeds (see Test). Fewer say little, because single battles differ a lot.
Territories are made of real districts, and each district joins the nearest place, so the front line adapts by itself.

Cities are drawn larger than life so that tanks fit the small streets: 1.4 times wider and 1.2 times taller (`CITY_SCALE` in `tools/mapgen/build.py`). Towns have narrower lanes and lower houses: 1.6 and 1.3 (`TOWN_SCALE`). Fields keep their real size.

Many small rivers are only a line in OpenStreetMap, and the maps leave them out. With `"brooks": 6` in `maps.json` they are drawn six real metres wide. Vehicles ford them.

## Test

```bash
godot --headless --path . -s tests/run_tests.gd                                     # game rules, camera, touch
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/flow.tscn            # campaign: attack, win, lose, resume, start over
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/setup.tscn           # setting up before a battle
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/field.tscn           # building at a flag during the battle
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/war.tscn             # counter-attacks and veterans
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/rewards.tscn         # rewards of the campaign
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/skirmish.tscn        # skirmishes
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/bridge.tscn          # the bridge mission
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/convoy.tscn          # the convoy mission
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/raid.tscn            # the raid
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/medals.tscn          # medals
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/groups.tscn          # groups of vehicles, with a finger
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/languages.tscn       # every panel in every language on a phone
godot --headless --path . res://tests/resume.tscn -- berlin                         # stores a battle and compares it after loading: map
cd tools && uv run pytest -q                                                        # map pipeline
python3 tools/models/check_vehicles.py                                              # vehicle models
godot --headless --fixed-fps 20 --path . res://tests/sim.tscn -- berlin 420 7       # unattended battle: map, seconds, seed
godot --headless --fixed-fps 20 --path . res://tests/sim.tscn -- berlin 420 7 0 fog # the same at midnight in fog
godot --headless --fixed-fps 20 --path . res://tests/sim.tscn -- leer 900 7 19.5 clear nato # the same, defended by BLUE
godot --headless --fixed-fps 20 --path . res://tests/sim.tscn -- dresden 520 7 19 clear nato 1 # the bridge mission of BLUE, against an average enemy
godot --headless --fixed-fps 20 --path . res://tests/sim.tscn -- leer 520 7 19 clear russia 2 # the convoy of RED, against Ace
godot --headless --fixed-fps 20 --path . res://tests/sim.tscn -- fulda 520 7 19 clear nato 1 # the raid of BLUE. RAID=mbt,mbt,ifv sets the vehicles that come along
godot --headless --fixed-fps 20 --path . res://tests/sim.tscn -- berlin 1500 7 rewards=nato:hamburg,cologne # BLUE with the rewards of two places
godot --headless --fixed-fps 20 --path . res://tests/duel.tscn -- fulda 7 nato 2     # a player who digs in at three flags against Ace: map, seed, side of the player, level
godot --headless --fixed-fps 20 --path . res://tests/strikes.tscn -- fulda 30       # SAMs against air strikes
```

The language test is the slowest. With names of languages, such as `-- Deutsch Español`, it only looks at their menus, so several runs can share the work. The one with `Français` includes the battle.

On macOS, set `HOME` instead of `XDG_DATA_HOME`, or the tests change your own saves.

`tests/play.gd` plays the real game with injected touches, clicks and keys. Its header lists the steps it understands.

## Where things are

| Folder | Content |
|--------|---------|
| `src/core` | Rules without scenes: units, damage, capture, economy, weather, campaign, medals, settings, languages |
| `src/map` | Loads a map file and builds terrain, buildings, trees, navigation. `dusk.gd` lights it by hour and weather |
| `src/campaign` | Campaign map, front line |
| `src/battle` | Setting up, units, weapons, defences, helicopters, support strikes, enemy commander |
| `src/camera`, `src/control` | Camera, touch gestures, orders |
| `src/ui`, `src/fx`, `src/audio` | Menu, HUD, effects, sound |
| `translations` | `words.csv`: every text in every language. English is written in the code |

## Credits

The game shows these under About, on the campaign map. New sources belong in `src/ui/about.gd` too. About also leads to the [privacy policy](https://steel-dusk.juancasanueva.com/privacy), which the App Store asks for.

- Map data © [OpenStreetMap](https://www.openstreetmap.org/copyright) contributors, available under the Open Database License. The files in `maps/` are derived from it.
- District borders on the campaign map: © [BKG](https://www.bkg.bund.de) (2026) [dl-de/by-2-0](https://www.govdata.de/dl-de/by-2-0), VG2500, simplified and merged. Countries, rivers and main roads: [Natural Earth](https://www.naturalearthdata.com), public domain.
- Elevation: [Terrain Tiles](https://registry.opendata.aws/terrain-tiles/) by Mapzen, hosted on AWS.
- Fonts: Barlow Semi Condensed, and Noto Sans for Russian, Chinese, Japanese and Korean, SIL Open Font License (`assets/fonts/OFL.txt`).
- Engine: [Godot Engine](https://godotengine.org), MIT licence.
- Vehicles, props, icons, sounds and music were made for this game.
