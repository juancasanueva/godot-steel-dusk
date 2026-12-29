# Steel Dusk: NATO vs Russia tank RTS on real open-data maps

Objective: a playable, good-looking tank RTS in Godot 4.8 for iPhone, iPad, Linux, macOS and Windows.
Branch: `feat/tank-warfare-game`. Delivery strategy: `ask-on-risk` (applies only when the user asks to publish).
Test runners: `godot --headless --path . -s tests/run_tests.gd` (game rules), `cd tools && uv run pytest` (map pipeline).

## Specs

- **S1 Platforms.** "I want to create a game using Godot that has to run on iphones and iPads, also on Linux, MAc and windows."
  Checks: export presets exist for all five; desktop builds export here; the iOS preset produces an Xcode project (signing and device runs need the user's Mac and Apple team).
- **S2 Theme.** "The game it about tank warfare, NATO againts Rusia."
- **S3 Map look.** "The map has to look like these screenshots, using Openstreetmaps and open data".
  The screenshots show a dusk-lit, toy-like 3D city: purple ambient light, warm street-lamp pools, rounded clustered trees, lit windows, solar panels, pale kerb outlines, road markings, sports pitches, and floating place labels with round icons.
  User correction: "I dont want Rivas" and "build different european coities. The screenshots are for the look and feel".
  Later refinement: "since its NATO vs Rusian, it should be in Germany".
  Latest: "build German cities, and fields".
  So: several real German cities plus open-country farmland maps, produced by one generic pipeline; the screenshots define style only.
- **S4 Controls.** "You have your tanks, and you ckick to select then and click on the map to move, or click on an enemy to atack, and so on."
  Camera, added 2026-12-29: "The user must be able to move the camera (drag on the iphone), rotate it (two fingers rotate on the iphone) and zoom (two fingers zoom on the iphone)".
- **S5 Quality.** "Make it really amazing."
- **S6 Tank models.** "for the 3d models of the tanks, use blender... but make then simulat to the map look and feel"
- **S7 Air war.** "can we also add helicopters? Apaches and Hokums" and "since we have hellicopters and aircraft, we need mobile SAMS".
  So: AH-64 Apache and Ka-52 Hokum are playable units, and each side has a mobile SAM that engages helicopters and aircraft.

Assumptions (not stated by the user): single player against an AI commander; the cities are Berlin, Hamburg, Cologne, Frankfurt and Dresden and the field maps are the Fulda Gap and the Magdeburg Börde (more can be added as configuration); vehicles are drawn larger than life so they stay readable; English UI.
- **S8 Campaign.** "In the main menu, where we select the map, I dont want a simple list. Lets make it a map, with the front line, and we need to conquer maps, like a campain, so you cant just play any city, you need to conquer bit by bit". Accepted when: the menu shows a map of Germany with the front line instead of a list; only places next to the player's own ground can be attacked; winning a battle takes the place and moves the front line; progress survives closing the game. Assumptions: NATO attacks from the west and Russia from the east, each side has its own campaign, a defeat changes nothing, and conquered places cannot be replayed until a new campaign starts.
- **S9 More maps.** "keep in mind tht I would like to add more maps, specially small town". So: adding a place must only need its coordinates, and a first set of small towns is added.

## Tasks

- [x] T1 (S3) Generic city pipeline: OSM and open elevation data to compact map files, for several German cities and a farmland map. Route: inline. Commits: `22b60d2`, `1ac2c48`, `5975cc9`.
- [x] T2 (S6, S2, S7) Blender vehicles, aircraft, helicopters, SAMs and unit portraits. Route: delegated (parallel with T1, disjoint surfaces). Evidence: contract check 17/17. Commit: `7c65f16`.
- [x] T3 (S3) World rendering: terrain, buildings, trees, lamp light, sky, labels. Route: inline. Commits: `eea4e05`.
- [x] T4 (S2, S4) Domain rules with tests: armour, capture, economy, navigation. Route: inline. Commits: `eea4e05`, `468493f`.
- [x] T5 (S4) Units, selection, orders, camera, touch and mouse input. Route: inline. Commits: `4311c69`.
- [x] T6 (S2, S5) Combat, effects, destruction, fog of war, enemy commander, support strikes. Route: inline. Commits: `468493f`, `9b2c3b3`.
- [x] T7 (S4, S5) Menu, HUD, minimap, audio, settings. Route: inline. Commits: `4311c69`, `f80d6cd`.
- [x] T9 (S7) Helicopters and mobile SAMs in the battle: flight over the city, air targeting, interception of jets and drones, commander use. Route: inline. Commits: `468493f`.
- [x] T8 (S1) Export presets, exported builds, performance pass, README with data attribution. Route: inline. Commits: `2c1753f`, `41a12d0`; iOS signing and device runs are pending on the user's Mac.
- [x] T10 (S8) Campaign map data: territories, borders, relief, rivers, towns and lights from open data (`tools/mapgen/campaign.py`). Route: inline. Commit: `335570a`.
- [x] T11 (S8) Campaign rules, saved progress, 3D campaign map as the menu, battle results that move the front. Route: inline. Commit: `335570a`.
- [x] T12 (S9) First set of small towns, balanced and on the campaign map. Route: inline. Commit: `314d5ce`.
- [x] T13 (S5) Full code review of `main` and fixes for what it found, on `fix/review-findings`. Route: inline. Commits: `a8250dd`, `b13c45d`, `1a21995`, `823e533`, `4025965`, `7af8a53`, `5b116a8`, `ba92119`, `e462658`, and three follow-ups after the second review.
- [x] T14 (S5, S9) Even out Leer, Frankfurt and Görlitz. Route: inline. Branch: `fix/map-balance`.
- [x] T15 (S5, S9) No flickering buildings: draw every wall and roof only once. Route: inline. Branch: `fix/doubled-faces`.

## Log

- L1 (2026-12-29, user, verbatim): "I want to create a game using Godot that has to run on iphones and iPads, also on Linux, MAc and windows. The game it about tank warfare, NATO againts Rusia. The map has to look like these screenshots, using Openstreetmaps and open data: [5 images]. You have your tanks, and you ckick to select then and click on the map to move, or click on an enemy to atack, and so on. Make it really amazing."
- L2 (2026-12-29, user, verbatim): "for the 3d models of the tanks, use blender... but make then simulat to the map look and feel"
- L3 Evidence: the reference area is around 40.3580 N, 3.5443 W (Polideportivo Cerro del Telegrafo). Open sources confirmed reachable: Overpass (needs a plain User-Agent), IGN WCS `Elevacion25830_2` (2 m terrain), IGN WCS `mdsn_e025` and `mdsn_v025` (LiDAR building and vegetation heights, 2.5 m), PNOA orthophoto WMS, Catastro INSPIRE buildings (municipality 28123).
- L4 (2026-12-29, user, verbatim): "I dont want Rivas" / "build different european coities. The screenshots are for the look and feel". L3's Spain-only sources (IGN, Catastro) are dropped; elevation comes from the AWS open terrain tiles instead.
- L5 (2026-12-29, user, verbatim): "since its NATO vs Rusian, it should be in Germany".
- L6 (2026-12-29, user, verbatim): "build German cities, and fields".
- L6b Decision: lamp light is baked into one map-wide texture that every material samples, because hundreds of real-time lights are not affordable on iPhone.
- L7 T2 is delegated because it runs in parallel with T1, with disjoint surfaces (`tools/models/`, `assets/vehicles/`, `assets/icons/`), and needs many render-and-look iterations.
- L8 (2026-12-29, user, verbatim, in the vehicle thread): "can we also add helicopters? Apaches and Hokums" and "since we have hellicopters and aircraft, we need mobile SAMS". Added S7 and T9.
- L9 (2026-12-29, user, verbatim): "The user must be able to move the camera (drag on the iphone), rotate it (two fingers rotate on the iphone) and zoom (two fingers zoom on the iphone)". Added to S4, handled in T5.
- L10 Evidence: `22b60d2` holds the map pipeline (T1), `eea4e05` world rendering and rules (T3, T4). Unattended battles run on Berlin and Fulda (`tests/sim.tscn`): 300 s each, points change hands on both, about 0.2 ms per simulated frame.
- L11 Evidence, scripted player with injected touches and keys (`tests/play.gd`): one-finger drag, pinch and twist move, zoom and rotate the camera; tap selects, moves and attacks; hold and drag selects five of five vehicles; pause, settings, victory, defeat, "Fight again" and "Main menu" work; checked at iPhone (1560x720) and iPad (1366x1024) sizes and as both sides.
- L12 Evidence: unattended battles run without script errors on all seven maps.
- L13 Decision: air strikes and barrages may not be called within 130 m of the enemy headquarters. The starting supply pays for an air strike, and one strike in the first seconds destroyed most of the starting force. Control points lie at least 220 m from every headquarters.
- L14 Evidence (`tests/strikes.tscn`, 30 strikes per case): without a SAM every strike hits and destroys 3.0 of 4 parked tanks; with a SAM 57% to 87% of the strikes are shot down first.
- L15 Evidence at close: 44 Godot tests, 44 pipeline tests and 17 of 17 vehicle checks pass. Linux, Windows and macOS exports exit 0 without errors; the Linux build was run. The iOS preset produced an Xcode project with a placeholder team ID.
- L16 Not verified: runs on a real iPhone, iPad, Mac or Windows computer, performance on Apple devices, and how the audio sounds (levels and spectra were measured, nobody has listened).
- L17 Native review: `f80d6cd..HEAD` is medium and not due. Ranges that include the audio commit `f80d6cd` are high (`shell_process`) and due, because `tools/audio/synth.py` calls `ffmpeg` with a fixed argument list. The review was not started: it needs the user's consent.
- L18 (2026-12-29, user, verbatim, first playtest): "If I clock Hamburg, the map changes but the menus dissapear". Cause: `Main._load_map` cleared the battle, and that cleanup also freed the menu. The scripted player had chosen maps by calling the game directly, so no check covered the menu. Fixed, with `tests/flow.tscn` walking through menu, maps, battle and back (12 checks failed before the fix, 0 after).
- L19 (2026-12-29, user, verbatim, playtest): "the game looks great! just a couple of things. In the cities, the streets are a bit too narrow for the tanks. Can you make the city scales a bit bigger so that the tanks fit better on the small streets?"
- L20 Decision: cities are drawn 1.4 times wider and 1.2 times taller than life (`CITY_SCALE`), fields stay at real size. The playable area keeps its size, so each city shows a smaller part of the real place. A uniform 1.4 was tried and dropped, because taller buildings hid the streets. Control points that fell off the map or tilted the battle were replaced: Berlin has Parochialkirche instead of Jannowitzbrücke, Hamburg Hauptkirche St. Petri instead of Gerhart-Hauptmann-Platz, Cologne Rheingarten instead of Groß Sankt Martin, Frankfurt Gallusanlage instead of Willy-Brandt-Platz.
- L21 Evidence: street spots too narrow for two tanks to pass fall from 44% to 23% in Cologne and from 19-26% to 8-11% in the other cities. 56 pipeline tests, 44 Godot tests and the menu walk pass. Unattended battles (10 seeds of 420 s): Frankfurt went from Russia ahead by 303 tickets on average to even, Cologne from NATO ahead by 263 to 92. Linux, Windows and macOS exports exit 0; the Linux build is running for the next playtest.
- L22 (2026-12-29, user, verbatim, playtest): "In the main menu, where we select the map, I dont want a simple list. Lets make it a map, with the front line, and we need to conquer maps, like a campain, so you cant just play any city, you need to conquer bit by bit". Added S8, T10 and T11.
- L23 (2026-12-29, user, verbatim, while T10 was running): "keep in mind tht I would like to add more maps, specially small town". Added S9 and T12. Territories were first drawn along federal states; they now follow from `maps.json` alone, because every German district joins the nearest place.
- L24 Evidence for T10 and T11: 65 pipeline tests and 55 Godot tests pass. `tests/flow.tscn` plays the start of a campaign: locked place, attack, victory, defeat, retreat, change of side, restart of the game, start over (0 failed). Seen on screen at 1600x900, iPhone (1560x720) and iPad (1366x1024) sizes. The campaign map loads in 0.1 s. A border-direction bug that put vehicles on the wrong side of the front was found on screen and is covered by a test.
- L25 Evidence for T12 (314d5ce): 78 pipeline tests, 55 Godot tests and the campaign walk pass. Unattended battles (6 to 10 seeds of 420 s): every town ends within 171 tickets on average and both sides win somewhere in each. All eight were looked at during a fight. Linux, Windows and macOS exports exit 0, and the exported Linux build shows the campaign with 15 places.
- L26 Decision: town bases are placed by travel time (`places.bases`). Cities and fields keep bases in the middle of the edge, because the rule made Frankfurt and Dresden less even. Passau was tried and dropped, because only 20% of it is open ground; Straubing takes its place.
- L27 (2026-12-29, user, verbatim): "it looks great. commit pusn and merge to main". `main` was pushed at `83723ab`. Then "yes" to starting the full code review. The review ran in four parts (battle, menu and input, map builder, models), each allowed by the user, all approved and closed after one correction each for battle, maps and models. Three findings were critical: a queued attack on a destroyed vehicle, an unknown map name that was ignored, and `--art --icons` skipping the icons.
- L28 Evidence for T13: 61 Godot tests and 104 pipeline tests pass, the campaign walk covers interrupted map changes, a map that cannot be opened, pausing during a gesture, Escape in the settings and engine noise (0 failed, and most of these steps fail on the old code). Leer, Berlin, the Börde and the campaign map were rebuilt offline: identical to the committed files except for the lamp light at the rim. Vehicles exported by the changed script are identical. Linux, Windows and macOS exports exit 0.
- L29 Decision: the maps are not rebuilt for the lamp light at the rim, because that adds about 90 MB to the history. The next rebuild brings it.
- L30 Open: unattended battles with 16 seeds show that some maps lean to one side: Leer by about 290 of 600 tickets and Frankfurt by about 230 to NATO, Görlitz by about 170 to Russia. Leer and Görlitz leaned as much before T13, so the estimate in L25, from fewer battles, was too low. Frankfurt leans more since vehicles pick the weapon that reaches.
- L31 The fixes up to `e462658` were reviewed too, allowed by the user, and approved without a correction. Its three suggestions are done: the campaign survives a full disk (before, one more victory on a full disk erased it; checked by hand on a full 16 kB file system, because the test runner cannot fill a disk), a test pins that a ridge blocks the shot, and the vehicle check reports files that cannot be opened. 62 Godot tests, 104 pipeline tests and the campaign walk pass.
- L32 The whole branch `main..e48b3b7` was reviewed once more as one piece, approved, and merged and pushed after the user's "yes". Open suggestions, none blocking: `Campaign._store` says that a copy of a damaged save is kept without checking the copy, `check_vehicles.py` calls every error "file cannot be read", and the `ids` help of `build_vehicles.py` leaves out the `--art` exception.
- L33 (2026-12-29, user, verbatim): "yes" to evening out the three maps. With the starting sides swapped, the lead moved to the other side, so the cause is the place and not the vehicles. One control point changed in each: Leer has Mennonitenkirche instead of Große Kirche, Frankfurt Schauspiel Frankfurt instead of Gallusanlage, Görlitz Klosterplatz instead of Elisabethplatz.
- L34 Evidence for T14, unattended battles of 420 s. Before, 16 seeds: Leer NATO ahead by 300 tickets, Frankfurt NATO by 254, Görlitz Russia by 196. After, 24 seeds that were not used for the choice: NATO by 49, Russia by 44, NATO by 16. The other twelve maps, 18 seeds each: between Russia by 102 and NATO by 180 (Friedrichstadt), and both sides win on every map. The three rebuilt maps also have the lamp light at the rim (L29).
- L35 (2026-12-29, user, verbatim): "yes" to merging `fix/map-balance` (T14: `cda16b4`, `4075081`) into `main` and pushing it.
- L36 (2026-12-29, user, verbatim): "some of the building have flikering textures, like of there are two textured polygons on the same place"
- L37 Evidence for T15. Two causes: OpenStreetMap maps many buildings twice (a tower and its base both from the ground up, outlines inside outlines, parts shared by two outlines), and the shader pressed everything above the cut of a cut-open building into one plane. Visible doubled surface in the play area of all maps: about 294,000 m² before, 264 m² after. Same camera, moved by a hair, before and after: the jumping areas are gone in Frankfurt and Dresden. Paths for vehicles are unchanged (2 of 262,144 cells differ, in Wismar), so the balance of T14 holds. 62 Godot tests, 116 pipeline tests and the campaign walk pass.
- L38 (2026-12-29, user, verbatim): "its perfect. merge it" for `fix/doubled-faces` (T15: `1dc43e8`, `28d8d3d`, `d73aafd`), after the question about merging into `main` and pushing.
