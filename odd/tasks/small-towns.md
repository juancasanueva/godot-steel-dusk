# Steel Dusk: small towns

Objective: more levels in real small German towns with few buildings, so that they are easier to navigate than the cities and the crowded old towns.
Branch: `feat/small-towns`. Delivery strategy: `ask-on-risk` (applies only when the user asks to publish).
Test runners: `cd tools && uv run pytest -q`, `godot --headless --path . -s tests/run_tests.gd`, scene tests in `tests/*.tscn`, unattended battles with `tests/sim.tscn`.

## Specs

- S1 (user): "I want to add more levels to the game. I dont want big cities, I want small towns were its easier to navigate since in the big cities there a re a lot of buildings." and "they have to be real german towns using the same openstreetmap data we use for the other levels."
- S2 Ummerstadt in Thuringia comes first, so that the user can try it: "It's the most open of the five, so you'll quickly feel whether this is what you want." It has about 375 buildings on the battlefield. Wismar has 1764.
- S3 "If it is, I'll build the other four the same way": Dömitz, Ornbau, Buckow and Tittmoning. They wait for the user's opinion on Ummerstadt.
- S4 Every new town is fair for both sides, checked with unattended battles.
- S5 The new towns are places of the campaign. A stored campaign carries on, and they start in the hands of the enemy.
- S6 Assumption: the new towns work like the others in every respect: five control points with real names, skirmishes, weather, 14 languages on a phone. They give no reward and have no mission.

## Tasks

- [x] T1 (S1, S2, S4) Ummerstadt: the map, its control points, unattended battles. Route: inline. Evidence: `tools/tests/test_brooks.py` (RED, then 5 passed), 96 battles.
- [x] T2 (S2, S5, S6) Ummerstadt on the campaign map, languages, README, all tests, a Linux version to try. Route: inline. Evidence: the tests in L9.
- [ ] T3 (S3-S6) Dömitz, Ornbau, Buckow and Tittmoning. Route: inline. Waits for the user's opinion on T2.

## Log

- L1 (2026-12-31, user, verbatim): "I want to add more levels to the game. I dont want big cities, I want small towns were its easier to navigate since in the big cities there a re a lot of buildings. What can we do? they have to be real german towns using the same openstreetmap data we use for the other levels."
- L2 Measured (2026-12-31): buildings on the battlefield, above 60 m² in the game. The old towns are more crowded than most cities: Wismar 1764, Rothenburg 1592, Görlitz 1420, Straubing 1171, Tübingen 1152, Leer 1060, Frankfurt 1017, Friedrichstadt 933, Cologne 819, Hamburg 649, Torgau 584, Berlin 301, Dresden 163. So the count decides, not the size of the town.
- L3 Of 51 small towns measured the same way these fit best: Dömitz 291, Ummerstadt 375, Buckow 402, Ornbau 455, Tittmoning 562. In reserve: Heldburg 396, Prichsenstadt 525, Bad Karlshafen 606. Left out: steep valleys (Schiltach, Riedenburg, Saarburg), the Rhine without a bridge (Kaub, Bacharach), the coast (Neuharlingersiel, because the sea would be drawn as land).
- L4 (2026-12-31, user, verbatim): "yes, start with Ummerstadt", to "Shall I start with Ummerstadt?"
- L5 Control points (2026-12-31): the town has few named places in OpenStreetMap, so three of the five have coordinates and an English name of their own (Rodach Bridge, Sports Ground, Marktplatz), next to Alte Töpferei and the field Schelmsrangen.
- L6 The Rodach ended at its bridge, because the maps only draw water that OpenStreetMap has as an area. New option `brooks` in `maps.json`: streams that are a line get a width in real metres. They stop nobody, so that the town stays easy to cross. Maps without the option stay as they are.
- L7 Fairness (S4), equal commanders, BLUE in the west. First layout with a point in the Rodach meadows: BLUE won 41 of 48, because its second point was 725 m away and that of RED 1163 m. With the sports ground instead: 58 of 96, lead 128 of 1200 tickets. With the market point 12 m further east: 46 of 96, lead 16 (standard error 74). A battle takes 13 minutes. 91 % of the battlefield is open ground; Wismar has 58 %.
- L8 On the campaign map Ummerstadt lies between Fulda and Dresden. Those two are no longer neighbours, and the way east through the middle leads through the new town. Two tests that went straight from Fulda to Dresden take that way now. A stored campaign keeps its places (S5).
- L9 Tests (2026-12-31): 307 unit tests, eleven scene tests, storing in Ummerstadt and Leer, all languages, 122 tests of the tools pass. Pictures checked at 1600x900, on a phone and on an iPad.
- Open for T3: `docs/campaign.jpg` still shows 15 places. It is renewed when the last town is in.
- Risk: none of the items. Existing maps do not change, and nothing that is stored changes its form.
- Next step: the user tries Ummerstadt.
