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

Assumptions (not stated by the user): single player against an AI commander; the cities are Berlin, Dresden, Cologne, Frankfurt and Hamburg and the field map is the Fulda Gap (more can be added as configuration); vehicles are drawn larger than life so they stay readable; English UI.

## Tasks

- [ ] T1 (S3) Generic city pipeline: OSM and open elevation data to compact map files, for several German cities and a farmland map. Route: inline.
- [x] T2 (S6, S2, S7) Blender vehicles, aircraft, helicopters, SAMs and unit portraits. Route: delegated (parallel with T1, disjoint surfaces). Evidence: contract check 17/17.
- [ ] T3 (S3) World rendering: terrain, buildings, trees, lamp light, sky, labels. Route: inline.
- [ ] T4 (S2, S4) Domain rules with tests: armour, capture, economy, navigation. Route: inline.
- [ ] T5 (S4) Units, selection, orders, camera, touch and mouse input. Route: inline.
- [ ] T6 (S2, S5) Combat, effects, destruction, fog of war, enemy commander, support strikes. Route: inline.
- [ ] T7 (S4, S5) Menu, HUD, minimap, audio, settings. Route: inline.
- [ ] T9 (S7) Helicopters and mobile SAMs in the battle: flight over the city, air targeting, interception of jets and drones, commander use. Route: inline.
- [ ] T8 (S1) Export presets, exported builds, performance pass, README with data attribution. Route: inline.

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
