# Steel Dusk 1.0.0: counter-attacks, veterans, skirmish, translations, Game Center

Objective: the features proposed after the first look at the game, finished before version 1.0.0 is released.
Branch: `feat/war-update`. Delivery strategy: `ask-on-risk` (applies only when the user asks to publish).
Test runners: `godot --headless --path . -s tests/run_tests.gd`, `res://tests/flow.tscn`, `res://tests/resume.tscn`, `res://tests/sim.tscn`.

## Specs

The user asked: "Before we release v1.0.0 let also implement the other features you mentioned". S1 to S5 quote the proposal this refers to.

- **S1 Counter-attacks.** "An enemy that fights back on the map. Right now the enemy never attacks and a defeat costs you nothing, so the front only moves your way. If it struck back, you'd have to defend places you've taken, and losing would matter."
  Assumptions: after a battle the enemy may march on one taken place at the front, more often on higher difficulty and after a lost attack. The player defends it, or fights elsewhere and loses it. The enemy leaves a side alone that holds fewer than two places, and rests after a defence that was won.
- **S2 Veterans.** "Veterans that carry over. Vehicles earn ranks in battle, but lose them when it ends. Taking your best few into the next battle would make players care about keeping them alive."
  Assumptions: the three best survivors with a rank join the next campaign battle in place of ordinary vehicles of the opening force, so the force does not grow.
- **S3 Skirmish.** "Skirmish mode. You can't replay a place you've taken until you start over. Letting players choose any map, hour, weather and difficulty reuses everything you've already built."
  Assumption: a skirmish changes neither the campaign nor the veterans.
- **S4 Languages.** "German and Spanish. The game is English only, and it's set in Germany, so German is the obvious first translation."
  Assumption: the game follows the language of the device, and the settings can override it.
- **S5 Game Center.** "Game Center achievements, such as winning on Ace or taking a city without losing a tank."
  Assumption: the achievements also work and can be read in the game itself, on every platform. The entries in App Store Connect can only be made by the user.

Everything new has to survive closing the game, including a battle that waits to be resumed.

## Tasks

- [x] T1 (S1) Counter-attacks. Route: inline. Risk: none. Evidence: 13 new rule tests (RED first), `tests/war.tscn`; the defender wins 46 of 80 unattended battles.
- [x] T2 (S2) Veterans. Route: inline. Risk: none. Same commit as T1.
- [x] T3 (S3) Skirmish. Route: inline. Risk: none. Evidence: `tests/skirmish.tscn`; the menu needs at most 657 of the 665 units that an iPhone leaves.
- [ ] T4 (S5) Achievements and the bridge to Game Center. Route: inline.
- [ ] T5 (S4) German and Spanish, last, so that it covers the texts of the others. Route: inline.
- [ ] T6 README, pictures, iOS export and build. Route: inline.

## Log

- L1 (2026-12-29, user, verbatim): "Before we release v1.0.0 let also implement the other features you mentioned".
- L2 (2026-12-29, user, verbatim): "in the iphone and ipad it works well", about `9436b37` on real devices.
