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

- [x] T1 (S1-S3) Explosions. Route: inline. Commit 73ddbce.
- [x] T2 (S4, S6) Missile: rules, model, sound, button, texts. Route: inline. Commit `feat(battle): call in a missile`.
- [x] T3 (S5, S7) The enemy uses it, balance. Route: inline. Commit `feat(battle): let the enemy use missiles and get out of their way`.
- [x] T4 (S6) README, pictures, all tests, exports. Route: inline. Commit `docs: describe the strikes and the missile`.

## Log

- L1 (2026-12-30, user, verbatim): "no. lets do the other two first", to "Shall I even out Frankfurt?" after the open ideas "Heavier explosions: jets of earth and smoke that lingers", "Missile strike: a new strike to call in". Frankfurt comes afterwards.
- T1 (2026-12-30): jets of earth in a crown, dust and debris in the colour of the ground, burning pieces from bombs, craters that smoke for 11 to 14 seconds (missiles about 19), ruins for 18. At most 24 places smoke at once. The cooling fire turned into a flat mauve blob in the first pictures; it now becomes dark smoke. Frame times at 2560x1440 on an AMD 860M while strikes come down: middle 2.8 / 3.2 / 3.0 ms against 2.9 / 3.1 / 2.9 ms before, slowest hundredth 3.4 to 4.4 ms both times, so no quality switch. 174 unit tests, scene tests field, setup, flow, war, skirmish, medals and resume (leer, berlin): 0 failed. The four new tests fail when the limits they check are taken out.
- T2 (2026-12-30): 320 supply, 120 s wait, ring of 34 m, 7 s flight, one warhead (1250 damage, splash 34). It starts at the headquarters, climbs above the battle and dives; the inner ring closes meanwhile, the small map pulses, and a siren warns the side that is hit. `nearest_flyer` leaves it out, so SAMs do not fire at it. Huge explosions are drawn even where the player sees nothing, reach the houses around them in three rings, and get a fireball, a mushroom of smoke and rolling dust. Every vehicle that starts within three seconds gets out of the ring. RED before GREEN in `tests/test_missile.gd`. The report cards became narrower (eight in the second row), and titles use two lines, which also ends the clipped names in Polish and Russian. Older saves without the new ring still load. Frame times at 2560x1440 with a missile, an air strike and a barrage: middle 2.9 / 3.3 / 3.0 ms, slowest hundredth 4.0 ms.
- T3 (2026-12-30): between two commanders a missile is hardly ever worth it (0.02 a battle), because their groups never stand still, so it changes nothing about the balance of the maps (45 battles, lead of BLUE +3). Measured against a side that holds three flags with guns, nests and parked tanks instead (36 battles for each version): on easy 0.1 to 0.2 missiles a battle, on normal 0.4 to 1.0, on hard 0.7 to 0.9. Damage per supply there: missile 2.0 to 2.8, barrage 1.9 to 2.5, air strike 2.7 to 3.5. The enemy goes for targets worth 210 supply or more, saves up for them, remembers guns that it saw, does not fire where its own vehicles are (found while reading the diff, test first), and leaves the ring on normal and hard.
- Checks (2026-12-30): 187 unit tests, 116 pipeline tests, 22 of 22 models, scene tests field, setup, flow, war, skirmish, medals, resume (leer, berlin) and languages in four parts: 0 failed. Air strikes against SAMs as before (18 and 17 of 20 stopped). Exports for Linux, Windows and macOS ran without errors.
- Risk: none of the high-risk items. The shared explosion and building damage of the other strikes keep their numbers.
- Next: the user tries it. Merge and push are their decision. Then offer to even out Frankfurt.
- 2026-12-30: the user chose "Review this change" for 092d865. Native review (resilience and reliability): approved and acknowledged, no blocking finding, two suggestions. Both were gaps in the tests, not bugs: `BuildingDamage.hit` already ignores a spot without a house. Two tests added; each fails when the rule it guards is taken out. Unit tests: 189 passed.
- 2026-12-30: the review tool also asked about the whole branch, and the user chose "Review this change". Approved and acknowledged, nothing blocking. Fixed from its findings, tests first: (1) a missile hit the houses around it with a gap towards the east (Leer: 110 houses of 1527 untouched, 65 of them in the east; now 8, none in the east), with the same number of houses falling; (2) the enemy no longer saves up for a missile with fewer than three vehicles left; (3) it never fires where one of its own vehicles is, whether it sees the target or remembers it; (4) the test of saving up no longer depends on luck, and a test keeps the ring and the reach of the blast equal. A floor of six vehicles, as for defences, was tried and rejected: missiles against a side that digs in fell to 0-0.1 a battle on normal. With three: easy 0.1-0.25, normal 0.4-0.6, hard 0.7-0.8. Checks: 193 unit tests, all scene tests except languages (no text changed): 0 failed.
- 2026-12-30 (user, verbatim), after trying the Linux version: "its perfect. commit, push and merge to main". Merged into `main` and pushed. Next: offer to even out Frankfurt.
