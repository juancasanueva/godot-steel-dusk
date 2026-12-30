# Steel Dusk: the third mission, "Raid"

Objective: attacking two places becomes a mission: a small force without reinforcements destroys a target behind enemy lines and gets back out.
Branch: `feat/raid-mission`. Delivery strategy: `ask-on-risk` (applies only when the user asks to publish).
Test runners: `godot --headless --path . -s tests/run_tests.gd`, scene tests in `tests/*.tscn`, `sim.tscn` for the balance.

## Specs

What the user agreed to: "Next, I'd build the third mission, **a raid**. You'd get a small force and no reinforcements, and you'd have to destroy a target behind enemy lines and get back out. The bridge is about holding a place and the convoy about protecting something, so this one would be about striking fast and choosing your path." The details below are assumptions, to be tried by the user.

- S1 Where: Fulda and Straubing. Open hills with room for detours, and a town with many streets. Attacking them in the campaign is the mission, for both sides. Defending them stays an ordinary battle. In a skirmish the player chooses.
- S2 The rules: the enemy holds every flag. Three fuel stores stand next to a flag far from the headquarters of the raiders. They have to be destroyed, and then at least half of the vehicles have to leave through a marked way out at the edge of the map before the time is up. The battle is won as soon as enough are out, and lost as soon as too few are left or the time is up. Tickets do not count.
- S3 A small force: what the raiders set up is all they get. They cannot call vehicles and earn no supply. What they do not spend pays for drones and strikes. Howitzers are too slow for a raid, and at most two helicopters may come along. Raiders build no defences.
- S4 Fuel stores: a new model for both sides. They cannot move or shoot and count as no vehicle and no defence. They explode with a blast that hurts everything around them. Strikes may not be called next to them, so the raiders have to come close.
- S5 Alarm: the enemy knows nothing at first. Its garrisons stand at the flags, a few patrols drive between them, and it buys nothing and calls nothing. Being seen for a while, hitting a store or taking a flag raises the alarm. From then on it hunts the raiders and gets four waves of reinforcements. It earns nothing from its flags, so that the length of a raid decides less than how it is led.
- S6 A vehicle that leaves is safe: it cannot be hurt or commanded any more, counts as a survivor and can become a veteran.
- S7 The display shows what to do next, the time, how much the enemy has noticed, the stores that are left and how many are out. The stores and the way out stand out in the world and on the small map. A short briefing opens the mission.
- S8 The campaign map marks the places with a sign of their own, and the card says what the mission is.
- S9 The mission can be left and resumed, and fought again. Battles stored before go on as they were, also the other missions. The result panel speaks of the raid. No medal is earned by mistake.
- S10 14 languages, README. Everything still fits on a phone.
- S11 Balance: easy is easy but no walk (user, 2026-12-31: "I played on Recuit ans is it way too easy"), normal is a fair fight, hard is hard, neither side nor place is much better, and no cheap trick wins.

## Tasks

- [x] T1 (S4) Model, icon and catalog entry of the fuel store. Route: inline. Commit 3ca4906. Evidence: `check_vehicles.py` 24/24, `pytest` 116 passed.
- [x] T2 (S1-S4, S6, S9) The rules of the raid, stored and resumed. Route: inline. Commit 045ef71. Evidence: `test_raid_mission.gd`, 20 tests, each seen failing first.
- [x] T3 (S5, S11) Quiet garrison, patrols, alarm and hunt, a commander that leads a raid, balance. Route: inline. Commit 045ef71. Evidence: `test_warden.gd`, 7 tests, and the balance in the log.
- [x] T4 (S7) Display and briefing. Route: inline. Commit c8eff8d. Evidence: pictures of both places, `tests/raid.tscn`.
- [x] T5 (S8, S9) Menu, campaign map, result, medals. Route: inline. Commits c8eff8d and the one of `tests/raid.tscn`.
- [x] T6 (S10) Languages, README, pictures, all tests, exports. Route: inline. Commits: b410201, 5d2ec15, b98cd2e, f6c3c74.
- [x] T7 (S11) Recruit is no walk any more. Route: inline. Evidence: three tests seen failing first, balance in the log.

## Log

- L1 (2026-12-30, user, verbatim): "yes", to "Next, I'd build the third mission, **a raid**. You'd get a small force and no reinforcements, and you'd have to destroy a target behind enemy lines and get back out. The bridge is about holding a place and the convoy about protecting something, so this one would be about striking fast and choosing your path. Shall I start on the raid mission?"
- Route: one feature whose parts share the battle and the menu, so no parallel writers.
- Places (2026-12-30): measured the ground at the northern and southern edge of both maps. In Fulda it can be reached almost anywhere between x -600 and 600, 510 to 610 m from the flags B and D. In Straubing only at ten places in the south and one in the north, 450 to 750 m from the flags A, D and E. All of them are 1000 m and more from both headquarters.
- Balance (2026-12-31), force of Auto led by a simple commander: easy 100 % of 32, normal 69 % of 32 (52 battles before: 60 %), hard 16 % of 32 (before: 3 %). Tricks on normal and hard: helicopters only 0 %, two helicopters and tanks 0 to 25 %, scouts only 0 %, IFVs only 0 to 12 %, half of the force waiting at the way out 0 to 4 %.
- The simulation waits for the answers of the navigator now. Without that vehicles seemed to be stuck, because a battle runs much faster there than for a player.
- Raiders build nothing (2026-12-31): sandbags at the own headquarters would only have wasted their supply. Belongs to S3.
- Burning fuel got a ball of fire and black smoke for a minute, because it is the moment the mission is about. Belongs to S4.
- Shared code (battle, deployment, commander, supports, supply) changed, so ordinary battles and the older missions ran with the same seeds on the old and the new code: Berlin 20 of 45 for BLUE against 21 of 45, four other places and a defence 30 of 50 against 31 of 50, the older missions 20 of 45 against 23 of 45. No difference beyond chance.
- Independent check (2026-12-31) of 7fa160c: nothing broke in the shared code (same decisions as before in 8 comparisons, 12 battles stored by the old version go on), no error in 540 raids. Accepted and fixed, each with a test:
  - Uneven places: RED won 43 % in Fulda and 89 % in Straubing. After the next two points and new strengths, 150 raids at every place at 9, 14 and 19 o'clock: BLUE 70 % in Fulda and 67 % in Straubing, RED 56 % and 71 %. Hard 7 % of 100, easy 100 % of 32.
  - Scouts found raiders that had not moved. They keep 560 m away from the headquarters of the raiders now: no alarm in 80 battles in which nobody moved.
  - Two stores of Straubing stood on a road or touched a house. Sites are judged by the whole outline now.
  - A strike next to a store was refused with the sentence about the headquarters.
  - The enemy could shell its own stores.
  - "1 vehicles got out".
  - S5 said that the enemy earns supply after the alarm. It gets waves only, and the text says so now.
- Tests (2026-12-31): 276 unit tests, nine scene tests, storing on three maps and five parts of the language test pass.
- Native review (2026-12-31), agreed to by the user twice: all code (three lenses) and the whole branch up to the tests of the last moment (four lenses). Both approved without a blocker. Of their remarks these were accepted and fixed with tests: a raid without vehicles is lost at once instead of after eight minutes, the news say "Vehicles out: 3, needed: 2" instead of "3 of 2", one rule for what known enemies can see, who blocks the way out is drawn once per vehicle, no test depends on luck any more, veterans at home are checked after leaving and coming back.
- Balance after that: normal 64 % of 100, hard 8 % of 100.
- Tests: 281 unit tests, 116 of the tools, 24 models, nine scene tests, storing on two maps, five parts of the language test pass.
- Exports (2026-12-31): Linux, Windows and macOS built from f6c3c74 without errors; the Linux build starts.
- User (2026-12-31, verbatim): "I played on Recuit ans is it way too easy".
- Cause: on Recruit only an IFV, a nest and an air defence stood at the stores, the first wave paid for one vehicle, and nobody waited at the way out. The simulated commander won 48 of 48 in 154 seconds and brought most of its vehicles home.
- T7: a gun and a tank stand at the stores as well, guns at every second flag, two patrols, a third of the hunters blocks the way out, and the waves are as large as on the other levels. Now 89 % of 80 (the convoy: 93 % of 16), with 1.7 of 5.7 vehicles lost instead of 0.4 of 5.8. Unchanged code for the others: normal 77 % of 48, hard 17 % of 48, within chance of the runs before.
- Tests: 283 unit tests, nine scene tests and storing on two maps pass.
- User (2026-12-31, verbatim), after trying the new version: "merge it into main and push". All three exports built again with T7. Feature closed.
