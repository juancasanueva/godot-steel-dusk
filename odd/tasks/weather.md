# Weather and time of day

Objective: battles happen at different hours and in different weather, and both change how a battle looks, sounds and plays.
Branch `feat/weather` from `main` (`3fd7bc1`). Delivery: `ask-on-risk`, merged into `main` when the user says so.
Test runner: `godot --headless --path . -s tests/run_tests.gd`, `tests/flow.tscn`, `tests/sim.tscn`, `cd tools && uv run pytest -q tests`.

## Specs

- **S1** User's words: "lets implement weather, like rain, snow, storms, time of day, etc".
- **S2** Rain, snow, storms and time of day are all there and look clearly different. "etc" is read as: clouds, fog, wind and blizzards (assumption).
- **S3** (assumption) Hour and weather change slowly while a battle runs; the player is told when the weather turns.
- **S4** (assumption) Weather matters: darkness, fog, rain and snow shorten sight, wet or snowy ground slows vehicles off the road, storms trouble aircraft and aim. Every rule is the same for both sides.
- **S5** (assumption) The campaign card offers four times to attack (dawn, day, dusk, night), each with its forecast. The forecast changes when the front moves.
- **S6** (assumption) Dusk with a clear sky looks and plays as before. It stays the signature look, and the campaign map keeps it.
- **S7** Runs on iPhone, iPad, Linux, Mac and Windows: the amount of rain and snow follows the graphics setting, and no map has to be rebuilt.
- **S8** (assumption) Lightning flashes can be turned off in the settings.

## Tasks

- [x] T1 Weather model and its rules in the battle (S2, S3, S4) - inline - f1fb061
- [x] T2 Light, sky and haze by hour and weather (S2, S6) - inline - 58b46ef, 69f2eae
- [x] T3 Wet, snowy and misty surfaces, windows, water, wind in trees (S2, S6, S7) - inline - 58b46ef, 69f2eae
- [x] T4 Rain, snow, lightning, headlights, dust and smoke (S2, S7) - inline - 58b46ef, 37db81c
- [x] T5 Sounds of rain, wind and thunder (S2) - inline - 1e32095
- [x] T6 Forecast, choice of hour, weather in the HUD, settings (S3, S5, S8) - inline - 37db81c
- [x] T7 Balance, frame cost, documentation, builds (S4, S7) - inline - 14ad07d

All inline: the parts share the same model and shader include, so there are no independent units.

## Log

- **L1** (2026-12-29) User: "lets implement weather, like rain, snow, storms, time of day, etc"
- **L2** Explored `Dusk`, the world shaders, `Battle`, `Unit`, `Supports`, `AudioBank`, menu and HUD. Global shader parameters carry the weather to every material, so maps stay as they are.
- **L3** Look: clear dusk before and after differs by 0.02 % or less (Berlin, Börde). Pictures of six maps in all kinds of weather, the menu, the HUD, the settings and lightning were looked at.
- **L4** Frame cost at 1600x900 in Cologne: clear weather unchanged; worst case (storm) +0.8 ms on the desktop renderer, +0.5 ms on the mobile renderer.
- **L5** Checks: 82 unit tests, the flow test and 116 map tool tests pass. Native assessment of the branch: medium, no review due (`under_budget`).
- **L6** Balance, AI against AI, 20 battles of 420 s for each of three maps under six kinds of weather (360 battles): no kind of weather favours a side beyond chance. Fulda in rain first gave NATO +182 tickets; 40 new battles gave -10 (clear dusk +76), so that was chance. Cologne leans to NATO by 83 to 171 tickets in every weather, clear dusk included (+141). It did so before weather (+92), so it is open map balance, not weather.
- **L7** Linux, Windows and macOS exports have no errors and the Linux build starts. Not checked: the sounds by ear, and real iPhone, iPad, Mac and Windows devices.
- **L8** (2026-12-29) User: "yes" to merging `feat/weather` into `main` and pushing. Fast-forward merge, pushed to `origin/main`.
