# Steel Dusk: the first mission, "Hold the bridge"

Objective: attacking a place with a bridge in its middle becomes a mission: keep the crossing until help arrives.
Branch: `feat/bridge-mission`. Delivery strategy: `ask-on-risk` (applies only when the user asks to publish).
Test runners: `godot --headless --path . -s tests/run_tests.gd`, scene tests in `tests/*.tscn`, `sim.tscn` for the balance.

## Specs

What the user agreed to: "**Hold the bridge:** keep one crossing until help arrives", "The campaign map would show which places have a mission, so choosing where to attack gets more interesting too", "I'd start with just one mission, the bridge, so you can try it before I build the others." The details below are assumptions, to be tried by the user.

- S1 Where: Friedrichstadt ("Große Brücke") and Dresden ("Augustusbrücke"), both the middle point C. One lies next to the start of BLUE, the other next to that of RED. Attacking them in the campaign is the mission, for both sides. Defending them against a counter-attack stays an ordinary battle. In a skirmish the player chooses between the ordinary battle and the mission.
- S2 The rules: the side that attacks the place has already taken the bridge and the points before it, and sets up around them with the usual budget. A countdown runs. When it ends and the side owns the bridge, the mission is won. When the enemy owns the bridge for a while in a row, it is lost; until then it can be taken back. When the countdown ends while the bridge is not in its hands, the fight goes on until one or the other happens. Tickets do not count.
- S3 The course: the enemy gets fresh supply for a wave a few times, and the player hears about it. One minute before the end help is announced, and in the last seconds friendly jets strike at the enemies near the bridge.
- S4 Both commanders know that the bridge is what matters, and still take other points for supply.
- S5 The display shows the goal, the countdown, the state of the bridge and the time left to take it back instead of tickets. The badge of the bridge stands out in the world, on the small map and in the row of points. A short briefing opens the mission.
- S6 The campaign map marks the places that have a mission, and the card says what it is.
- S7 A mission can be left and resumed, and fought again. Battles saved before go on as they were. The result panel speaks of the bridge, not of tickets. No medal is earned by mistake.
- S8 14 languages, README. Everything still fits on a phone.
- S9 Balance: easy is easy, normal is a fair fight, hard is hard, and neither side nor place is much better.

## Tasks

- [x] T1 (S1-S3, S7) Rules of the mission in the battle, saved and resumed. Route: inline. Commit `feat(battle): hold a bridge until help arrives`.
- [x] T2 (S4, S9) Commanders and balance. Route: inline. Same commit.
- [x] T3 (S5) Display and briefing. Route: inline. Commit `feat(ui): show the bridge mission`.
- [x] T4 (S6, S7) Menu, campaign map, result, medals. Route: inline. Same commit.
- [x] T5 (S8) Languages, README, pictures, all tests, exports. Route: inline. Commit `docs: describe the bridge mission`.

## Log

- L1 (2026-12-30, user, verbatim): "yes", to "I'd start with just one mission, the bridge, so you can try it before I build the others. Shall I?", after "what else could we do to improve the game?" and the proposal "Hold the bridge: keep one crossing until help arrives", with a convoy and a raid as later missions.
- Route: one feature whose parts share the battle and the menu, so no parallel writers.
- T1 (2026-12-30): `Mission` in `src/battle/mission.gd`: six minutes, 45 seconds to take the bridge back, three waves (400, 500 and 600 supply after 70, 150 and 230 seconds, less for a weak commander), help announced a minute before, up to three jets four seconds before the end that keep away from their own side. The spearhead starts with the bridge and all flags nearer to its base. Tests first in `tests/test_mission.gd` (they did not compile without the class, then 9 rules one by one).
- T2 (2026-12-30): both commanders go 500 m out of their way for the bridge and always keep somebody there; Auto sets up around it. The attacker no longer gets the 300 supply it has against a defended place, because the first assault decided too much; the waves make up for it. How strong they are depends on who holds which bridge (`Mission.BRIDGES`), because ways and flags favour one side: between equal commanders BLUE held Friedrichstadt in 55 % and RED in 90 % before. Now, 18 battles for each of the 12 combinations: held 84 % on easy, 63 % on normal (56 to 72 % for each side and place), 23 % on hard. Somebody who sets up and then does nothing loses 75 % on easy and 91 % on normal.
- T3, T4 (2026-12-30): goal, countdown and red dots for the waves in place of the tickets, which turn into the time left to take the bridge back; amber ring around the badge in the world, the row of flags and the small map; briefing. A white badge with a bridge marks the places on the campaign map. The card says what the mission is in place of the subtitle, and a skirmish has a second button, because one more row made the menu 710 high (665 is the limit). `tests/bridge.gd` plays all of it.
- Checks (2026-12-30): 208 unit tests, scene tests bridge, field, setup, flow, war, skirmish, medals, resume (leer, berlin) and languages in five parts: 0 failed.
- Risk: none of the high-risk items. What a stored battle holds only grows by an optional entry, and battles stored before go on as ordinary ones.
- T5 (2026-12-30): 16 texts in 13 languages, README section with a picture, Linux, Windows and macOS exported without errors. `tests/bridge.gd` also resumes a battle whose file knows nothing about missions. Native assessment of both commits: medium, `under_budget`, so no review is due.
- 2026-12-30: the user tried it ("it feels good") and had it merged into `main` and pushed together with the harder Ace.
