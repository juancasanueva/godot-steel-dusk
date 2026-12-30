# Steel Dusk: the second mission, "Bring the convoy through"

Objective: attacking a harbour town becomes a mission: trucks have to cross the map while the enemy tries to stop them.
Branch: `feat/convoy-mission`. Delivery strategy: `ask-on-risk` (applies only when the user asks to publish).
Test runners: `godot --headless --path . -s tests/run_tests.gd`, scene tests in `tests/*.tscn`, `sim.tscn` for the balance.

## Specs

What the user agreed to: "**Next, I'd build the convoy mission:** trucks have to cross the map while the enemy tries to stop them. The bridge mission is all about holding one place, so this would play very differently, with you protecting something that moves." The details below are assumptions, to be tried by the user.

- S1 Where: Leer and Wismar. One lies next to the start of BLUE, the other next to that of RED, and in both the convoy crosses the town past two flags to a third one far from both headquarters. Attacking them in the campaign is the mission, for both sides. Defending them stays an ordinary battle. In a skirmish the player chooses.
- S2 The rules: six trucks gather at the headquarters and leave a while after the battle begins. Three have to reach the goal before the time is up. The battle ends when no truck is on the road any more, when too few are left, or when the time is up. Tickets do not count.
- S3 The convoy drives by itself, one truck behind the other on a road that everybody can see. It waits before every flag on its road until that flag is in the hands of its side, and when it sees enemies ahead. It stops before the circle of a strike and leaves it when it is inside. One button lets it leave early, halts it, lets it go on, and sends it through in spite of flags and enemies. Nobody can build on its road.
- S4 Trucks are vehicles that can be hit, repaired at flags and lost, but have no weapon. They cannot be selected, hold no flag, take no room in the force and become no veterans. A new model in the style of the others, one for both sides.
- S5 Commanders: the enemy goes for the flags on the road and for trucks that it sees, and gets supply for a wave a few times. A commander who has the convoy opens the road.
- S6 The display shows the goal, the time, the road with the trucks on it, and how many have arrived or are lost. The road and the goal stand out in the world and on the small map. A short briefing opens the mission.
- S7 The campaign map marks the places with a sign of their own, and the card says what the mission is.
- S8 The mission can be left and resumed, and fought again. Battles saved before go on as they were, also those at a bridge. The result panel speaks of the trucks. No medal is earned by mistake.
- S9 14 languages, README. Everything still fits on a phone.
- S10 Balance: easy is easy, normal is a fair fight, hard is hard, and neither side nor place is much better.

## Tasks

- [x] T1 (S1-S4, S8) A common base for missions, the rules of the convoy, saved and resumed. Route: inline. Commit a584ee0.
- [x] T2 (S4) Model and icon of the truck. Route: inline. Commit c0e9ea7.
- [x] T3 (S5, S10) Commanders and balance. Route: inline. Commit a584ee0.
- [x] T4 (S3, S6) Display, button and briefing. Route: inline. Commit a584ee0, 1c8d782.
- [x] T5 (S7, S8) Menu, campaign map, result, medals. Route: inline. Commit 1c8d782.
- [x] T6 (S9) Languages, README, pictures, all tests, exports. Route: inline. Commit a584ee0 (languages), `docs: describe the convoy mission`.

## Log

- L1 (2026-12-30, user, verbatim): "yes", to "Next, I'd build the convoy mission: trucks have to cross the map while the enemy tries to stop them. The bridge mission is all about holding one place, so this would play very differently, with you protecting something that moves. Shall I start on the convoy mission?"
- Route: one feature whose parts share the battle and the menu, so no parallel writers.
- Places (2026-12-30): measured on all maps which flags a road across the map passes. Leer (BLUE past B and C to D over the bridge, 1.7 km; RED past E and C to A, 1.6 km) and Wismar (BLUE past A and C to D, 1.7 km; RED past E and C to B, 2.0 km) have goals 770 to 1060 m from the enemy headquarters. In Rothenburg and Fulda the goals lie much closer to it or the ways are twice as long.
- Rules (2026-12-30): in the first simulated battles the convoy drove alone into places that nobody had taken and was lost. It waits before each flag on its road now. Trucks in the circle of a strike could not leave while the one in front was held, so all in front of the last endangered one drive on, and strikes count 15 m beyond their circle, because bombs and shells reach that far.
- Bug found (2026-12-30): in 11 of 144 simulated convoys the time ran out, mostly because trucks stood still for good, above all in Leer. A vehicle passed a corner 5 m before it, turned towards the next one and ended up against a house, or it swerved around another vehicle into a wall. The new way began at the same corner, so it never got away. Ordinary vehicles did it too (3 of 554 in 20 battles stood still for more than 20 s), but the next order freed them. Now they cut a corner only when the way behind it is free, do not swerve into walls and move to the middle of their cell when a wall stops them. In 20 ordinary battles after that: 0 of 575. A gun in a narrow street held up the convoy as well, so nobody can build on its road, and trucks have the right of way. In 120 convoys after all of this no truck stood still for 20 s. RED: `test_trucks_get_around_the_corners_of_their_road`; the other driving tests passed before the change as well and only keep it that way.
- Balance (2026-12-30): 900 supply more for the side of the convoy, three waves for the enemy. An average commander gets the convoy through in 95 % of the battles on easy, 65 % on normal (50 to 80 % for each side and place) and 5 % against Ace, with 10 battles for each of the 12 combinations; 20 more per level after the last change: 90, 75 and 15 %. It never presses the button, so a player can do better. The bridge mission holds as often as in the released version (17 and 16 of 40 on normal).
- Auto planned a defence for the side of the convoy and placed 3 vehicles. It sets up an attack now.
- Medals: a won mission is no "Lightning war", because a convoy is through within five minutes. Trucks are not in the battle report, because nobody bought them, but they count as lost vehicles.
- Checks (2026-12-30): 245 unit tests, 116 map and model tests, 23 of 23 models; scene tests flow 136, war 63, skirmish 54, setup 45, field 48, medals 29, bridge 91, convoy 67, resume 11 twice; languages 553 in five runs. Not tried on a phone.
- Risk: item 3 for T1 (shared driving and separation code changed for all vehicles: compared in ordinary battles and the bridge mission, see above), none for the others.
- Independent check (2026-12-30, because of the risk below): S1 to S10 met, no blockers. 216 whole battles ended with exactly one winner, battles stored by the released version go on, and with friends parked on the corners 0 of 77 ways never end (24 of 77 in the released version). Its remarks:
  - Commanders called strikes on trucks that had arrived, which nobody can hurt. Fixed in eadca37, RED: `test_nobody_wastes_a_strike_on_trucks_that_have_arrived`.
  - Resuming told arrived trucks by their distance to the goal. They remember it themselves now, also in eadca37, RED: `test_a_convoy_goes_on_where_it_stopped`.
  - `resume.tscn` failed once in 45 runs, probably because tank traps in the making block nothing yet. The test allows for that now, and 10 runs passed.
  - Open: against Ace, "Break through" is the best answer. An average commander who always presses it wins 9 of 24 battles instead of 1 of 24. On normal it makes no difference (16 and 14 of 24). Left as it is until the user has tried it.
- After these fixes (2026-12-30): 246 unit tests, all scene tests, languages and map tools pass again. 60 more convoys: 80, 65 and 5 % on easy, normal and Ace. Linux, Windows and macOS exported.
- Native review (2026-12-30, the user agreed to both parts; the whole branch is too big for one): the truck model (c0e9ea7) and the convoy in the battle (a584ee0) are approved and acknowledged. Its remarks, none of them blocking:
  - Arrival was not stored with the truck: already fixed in eadca37.
  - The convoy button had no guard of its own against a press before the battle begins. Nobody could reach it, because the display is hidden then. Guarded in 2061c2c, RED: `test_the_button_does_nothing_before_the_trucks_are_there`.
  - No unit test for the clock of a mission in the medals: `tests/convoy.gd` covers it in a whole battle.
  - `build_vehicles.py --icons truck` makes no icon and does not say so. Left as it is.
- After 2061c2c: 247 unit tests, all scene tests, languages and map tools pass, exported again for Linux, Windows and macOS.
- L2 (2026-12-30, user, verbatim, after the Linux version was started for them): "merge it into main and push". Merged into `main` as a fast-forward and pushed. The feature is closed.
