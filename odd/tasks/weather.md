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

- [ ] T1 Weather model and its rules in the battle (S2, S3, S4) - inline
- [ ] T2 Light, sky and haze by hour and weather (S2, S6) - inline
- [ ] T3 Wet, snowy and misty surfaces, windows, water, wind in trees (S2, S6, S7) - inline
- [ ] T4 Rain, snow, lightning, headlights, dust and smoke (S2, S7) - inline
- [ ] T5 Sounds of rain, wind and thunder (S2) - inline
- [ ] T6 Forecast, choice of hour, weather in the HUD, settings (S3, S5, S8) - inline
- [ ] T7 Balance, frame cost, documentation, builds (S4, S7) - inline

All inline: the parts share the same model and shader include, so there are no independent units.

## Log

- **L1** (2026-12-29) User: "lets implement weather, like rain, snow, storms, time of day, etc"
- **L2** Explored `Dusk`, the world shaders, `Battle`, `Unit`, `Supports`, `AudioBank`, menu and HUD. Global shader parameters carry the weather to every material, so maps stay as they are.
