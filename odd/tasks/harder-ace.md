# Steel Dusk: Ace breaks dug-in flags

Objective: the highest level of the enemy, Ace, becomes really hard, also for players who put guns at their flags.
Branch: `feat/harder-ace`, on top of `feat/bridge-mission`. Delivery strategy: `ask-on-risk` (applies only when the user asks to publish).
Test runners: `godot --headless --path . -s tests/run_tests.gd`, scene tests in `tests/*.tscn`, `duel.tscn` and `sim.tscn` for the balance.

## Specs

- S1 "the game is now quite easy because of the AT guns, etc we can set of the flags. Make the ACE difficulty really hard". A player who takes three flags and digs in there must no longer win most battles against Ace. Measured with `tests/dug_in.gd`, a stand-in for such a player.
- S2 (assumption) Ace gets there by playing better first, and by more supply only as far as that is not enough. It gathers a group out of reach, looks at the defences with a drone, wears the guns down with howitzers and strikes, attacks with everything at once and breaks off when it is beaten. (Attacks from two sides were planned, but were not needed.)
- S3 (assumption) Recruit and Veteran play as before.
- S4 (assumption) The bridge mission on Ace becomes harder in the same way, but is not hopeless.

## Tasks

- [x] T1 (S1) A stand-in for a player who digs in, and the numbers before. Route: inline. `tests/duel.gd`, `tests/dug_in.gd`.
- [x] T2 (S1-S3) Ace gathers, strikes and attacks together. Route: inline. `src/battle/ace.gd`, 11 tests in `tests/test_ace.gd`.
- [x] T3 (S1, S4) Balance over all maps, both sides and the mission. Route: inline.
- [x] T4 README, all tests, exports. Route: inline.

## Log

- L1 (2026-12-30, user, verbatim), after trying the bridge mission: "it feels good... however, the game is now quite easy because of the AT guns, etc we can set of the flags. Make the ACE difficulty really hard".
- Before (2026-12-30): the stand-in wins 64 of 80 battles against Veteran (80 %) and 33 of 80 against Ace (41 %), on five maps and both sides, and holds the bridge against Ace in 12 of 32. Ace spends 26 % more than it, loses 11.5 vehicles for 8.9, never sends a drone and hits single guns with nothing.
- What helped, measured against a richer stand-in (1.5 times the supply, so that wins and losses are about even and changes show): howitzers with a drone (worth 2 to 3 times their price against guns, tanks 0.6), never attacking without a look, repairs at the closest flag instead of the base, its own guns at the flags it takes, counting only vehicles that fight, late vehicles waiting instead of driving in alone. What did not: holding the first vehicles together instead of taking flags quickly, even more howitzers, more or less patience.
- After (2026-12-30), five maps, both sides, supply still 1.3 times: the stand-in wins 8 of 60 (13 %, before 41 %), the richer one about 40 % (before 60 to 66 % against the first version of the new Ace). With 1.6 times: the stand-in 13 of 180 (7 %), the richer one 44 of 180 (24 %). All 15 maps: 3 of 60 and 22 of 60, no map and no side stands out. An attacking player with 1.5 times the supply wins 8 of 60.
- Mission on Ace: the stand-in holds the bridge in 2 of 32 (before 12 of 32), the richer one in 21 of 32.
- S3: a comparison of 72 purchases and rounds of orders per level, before and after, is identical for Recruit and Veteran.
- Found on the way: a path that was ready after the vehicle that asked for it was gone could call into reused memory (`Navigator`). Fixed with a test that failed before.
- Risk: none for T1 to T3. Shared code (`Commander`, `Navigator`, `Deployment.road`) keeps its behaviour for the other levels, see S3.
- Commits (2026-12-30): 919b292 (the crash risk), 2e6d437 (Ace). Assessed together with the mission since c25288a: medium, `under_budget`, no review due.
- Checks: 220 unit tests, 116 pipeline tests, 22 of 22 vehicles, scene tests bridge, field, setup, flow, war, skirmish, medals, resume leer and berlin, languages in five parts: 0 failed. Linux, Windows and macOS exported.
- 2026-12-30, user, verbatim, after trying it: "merge both into main and push". `feat/bridge-mission` and `feat/harder-ace` merged into `main` by fast-forward and pushed.
