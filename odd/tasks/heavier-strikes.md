# Steel Dusk: heavier explosions and a missile strike

Objective: shells and bombs throw up earth and leave smoking craters, and both sides can call in a missile.
Branch: `feat/heavier-strikes`. Delivery strategy: `ask-on-risk` (applies only when the user asks to publish).
Test runners: `godot --headless --path . -s tests/run_tests.gd`, scene tests in `tests/*.tscn`, `strikes.tscn` and `sim.tscn` for the balance.

## Specs

What the user agreed to, from the list of open ideas: "Heavier explosions: jets of earth and smoke that lingers." and "Missile strike: a new strike to call in." The details below are assumptions, to be tried by the user.

- S1 Jets of earth: whatever explodes on the ground with the force of a howitzer shell or more throws up spikes of earth that rise, spread and fall back. Bigger explosions throw higher. In snow the jets are partly white, on wet ground dark. Tank shells and autocannons stay as small as they are.
- S2 Lasting smoke: craters of heavy explosions, and buildings that collapse, go on smoking for ten to twenty seconds, and the smoke drifts with the wind. Bombs and missiles also scatter burning fragments that trail smoke. Smoke must not hide a fight: vehicles stay recognisable.
- S3 The look stays that of a toy world: round, opaque puffs. An intense battle stays as fluid as before.
- S4 Missile strike (`missile`): one heavy warhead on one point. It takes much longer to arrive than shells or a jet, everybody sees where it will land, and air defence cannot stop it. It wrecks guns, nests, parked vehicles and buildings, and moving vehicles get out in time. It is the most expensive strike with the longest wait, and may not be called near the headquarters of the enemy, like the other strikes.
- S5 The enemy uses it against defences and parked groups, as rarely as its level suggests.
- S6 Button, icon, hint, warning, battle report, 14 languages, sound, saved battles and README know it. Everything still fits on a phone.
- S7 It is worth its price but not a must: damage per supply in the range of the other strikes. No side gains from it.

## Tasks

- [x] T1 (S1-S3) Explosions. Route: inline. Commit `feat(fx): throw up earth and leave smoking craters`.
- [ ] T2 (S4, S6) Missile: rules, model, sound, button, texts. Route: inline.
- [ ] T3 (S5, S7) The enemy uses it, balance. Route: inline.
- [ ] T4 (S6) README, pictures, all tests, exports. Route: inline.

## Log

- L1 (2026-12-30, user, verbatim): "no. lets do the other two first", to "Shall I even out Frankfurt?" after the open ideas "Heavier explosions: jets of earth and smoke that lingers", "Missile strike: a new strike to call in". Frankfurt comes afterwards.
- T1 (2026-12-30): jets of earth in a crown, dust and debris in the colour of the ground, burning pieces from bombs, craters that smoke for 11 to 14 seconds (missiles about 19), ruins for 18. At most 24 places smoke at once. The cooling fire turned into a flat mauve blob in the first pictures; it now becomes dark smoke. Frame times at 2560x1440 on an AMD 860M while strikes come down: middle 2.8 / 3.2 / 3.0 ms against 2.9 / 3.1 / 2.9 ms before, slowest hundredth 3.4 to 4.4 ms both times, so no quality switch. 174 unit tests, scene tests field, setup, flow, war, skirmish, medals and resume (leer, berlin): 0 failed. The four new tests fail when the limits they check are taken out.
