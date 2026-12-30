# Steel Dusk: set up the army before the battle, and defences

Objective: the player spends a budget, places vehicles and defences behind a line and presses "Start battle".
Branch: `feat/setup-phase`. Delivery strategy: `ask-on-risk` (applies only when the user asks to publish).
Test runners: `godot --headless --path . -s tests/run_tests.gd`, `res://tests/flow.tscn`, `war.tscn`, `skirmish.tscn`, `languages.tscn`, `resume.tscn`, `sim.tscn`.

## Specs

S1 to S3 quote the proposal the user accepted (L2, L3).

- **S1 Setup.** "Set up your army before the battle. We always start with the same five vehicles next to the headquarters, with your veterans swapped in. Instead, you'd get a budget, place vehicles behind a line and press "Start battle". An "Auto" button would do it for you if you just want to play."
  Assumptions: both sides get the same budget, and what is not spent stays as supply. Veterans are placed already and cost nothing; the budget is smaller by the vehicles they replace, so the force does not grow. The enemy sets up only when the battle starts, so there is nothing to see. A battle left during setup goes on there.
- **S2 Defences.** "Defences you can buy. They have sandbags, tank traps, machine gun nests and anti-tank guns. This would suit our counter-attacks, because digging in is the whole point when you defend a place."
  Assumptions: bought during setup only. They hold no control points, cost no tickets when lost and do not count as vehicles. A defender's line runs beyond the two points it holds. The enemy digs in too when it defends. Nothing may close a street for good.
- **S3 Live battle.** "You'd still command everything live once the battle starts."
- **S4 Everywhere.** Works with touch and with mouse and keyboard, in all 14 languages, fits an iPhone, and keeps the maps about as fair as before.

## Tasks

- [x] T1 (S1, S2) Rules: catalogue of defences, zone, budget, placing, taking back, Auto. Route: inline. Commit c1e9e62. 13 tests in `test_deployment.gd`, three of them on all 15 maps.
- [x] T2 (S2) Defences in battle: guns that stay put, traps that hold vehicles up, cover behind sandbags, saving, commander. Route: inline. Commit c1e9e62. 9 tests in `test_defences.gd`, `resume.tscn` with defences and with a battle left during setup.
- [x] T3 (S2) Models and icons of the four defences. Route: inline. Commit 12a8197. `check_vehicles.py` 21/21.
- [x] T4 (S1, S3, S4) Setup on screen: line, cards, buttons, touch, mouse, keys, hints. Route: inline. Commit bb38f49. `setup.tscn` 45 checks; flow, war, skirmish and medals pass.
- [ ] T5 (S4) Texts in 14 languages, fonts, README and pictures. Route: inline. Texts and fonts in bb38f49, `languages.tscn` passes.
- [ ] T6 (S4) Balance on all maps before and after, scene tests, exports. Route: inline.

## Log

- L1 (2026-12-30, user, verbatim): "look at this video so we can take ideas for our tank game: https://x.com/talkaboutdesign/status/2138072985831346262?s=20"
- L2 The proposal ended: "I'd build 1 and 2 together, since placing defences uses the same screen as placing tanks. You'd still command everything live once the battle starts. Shall I start with those two?"
- L3 (2026-12-30, user, verbatim): "YES"
- L4 Distances on the 15 maps: the bases are 1310 to 1530 m apart, the points nearest to a base lie 3 to 33 % of the way across. An attacker's line at 20 % leaves at least 800 m between two attackers.
- L5 The unit test runner counted a test that stopped at a script error as passed. It now counts it as failed (61fbebb).
- L6 Found while measuring: the line stopped at the middle of the map, so RED could not dig in at its second point in Wismar. It may now reach 60 % of the way (c1e9e62).
- L7 Found in a picture: Auto placed one row of traps instead of two, and some guns at random, because it turned the remembered road around in place. A test on all maps now asks for traps and a gun at every held point (c1e9e62).
- L8 Open battles, average lead of BLUE in tickets of 600 and 95 % range. Before: -14 ±25 (360 battles). Auto up to the line: +35 ±28, with Görlitz at +159 and Torgau at -126, because winding roads behind the line gave one side up to 600 m more head start. Auto 240 m along the road: +12 ±34 (240 battles), but seven maps leaned by 132 on average. Auto 120 m along the road: those seven lean by 44, before the change it was 48.
