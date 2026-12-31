# Steel Dusk: vehicle groups for iPhone and iPad

Objective: a player without a keyboard can save a few vehicles as a group and call them back with one tap.
Branch: `feat/vehicle-groups`. Delivery strategy: `ask-on-risk` (applies only when the user asks to publish).
Test runners: `godot --headless --path . -s tests/run_tests.gd`, scene tests in `tests/*.tscn`.

## Specs

What the user agreed to: "Next, I'd build **vehicle groups for iPhone and iPad**. You'd save a few tanks as a group and call them back with one tap. The raid shows why this matters: splitting your force and getting everyone out again is hard with only your fingers on a small screen." The details below are assumptions, to be tried by the user.

- S1 Saving: while something is selected that is no group yet, a button with a plus stands above the small map. It saves the selection as the lowest free group of five.
- S2 Calling: every group has a button with its number, a picture, how many vehicles it has and how healthy they are. A tap selects the group, a second one moves the camera to it.
- S3 Changing: holding a button puts the selection into that group instead. When nothing else is selected, holding it dissolves the group.
- S4 Vehicles that are destroyed, taken back or got out leave their group, and an empty group disappears.
- S5 Vehicles show the number of their group on the map.
- S6 The buttons never move under a finger: neither a selection nor a new group shifts them or the small map. (Before, the small map jumped by 100 units whenever something was selected.)
- S7 Groups work before and during the battle, and survive leaving, closing and resuming it. Battles stored before go on.
- S8 The keyboard goes on as before: Ctrl+1 to 9 saves, 1 to 9 calls, and the same groups show up as buttons.
- S9 14 languages, README. Everything fits on a phone, next to what is there already.

## Tasks

- [x] T1 (S1, S3, S4, S7, S8) Groups as a class of their own, stored with the battle. Route: inline. Commit 990cae2. Evidence: `test_groups.gd`, 6 tests, seen failing first.
- [x] T2 (S1-S3, S5, S6) Buttons, numbers on the map, a small map that stays where it is. Route: inline. Commit fc8872d. Evidence: `tests/groups.tscn`, 36 steps with a finger and the keyboard; five of them fail with the old column.
- [x] T3 (S7-S9) A test that plays it with fingers, languages, README, pictures, all tests, exports. Route: inline. Commit fc8872d and the one of the picture.

## Log

- L1 (2026-12-31, user, verbatim): "yes", to "Next, I'd build **vehicle groups for iPhone and iPad**. You'd save a few tanks as a group and call them back with one tap. The raid shows why this matters: splitting your force and getting everyone out again is hard with only your fingers on a small screen. [...] Shall I start on the vehicle groups?"
- Found while exploring: the small map stands 100 units above the edge as long as nothing is selected, because its column keeps the height that it had with a selection. Belongs to S6.
- Design (2026-12-31): the plus comes last in the row and the row stands right above the small map, so that a second tap hits the same button. Five numbers have a place for the plus; the row has room for all nine of the keyboard, also on an iPad.
- Holding takes 0.45 seconds and fills the button, because it changes something. A finger that goes up during a pause does nothing.
- Ctrl and a number without a selection used to save an empty group. It does nothing now.
- Tests (2026-12-31): 289 unit tests, ten scene tests, storing on four maps, all languages, 116 tests of the tools and 24 models pass.
- User (2026-12-31, verbatim), after trying it in the Linux version: "merge it into main and push". Feature closed.
- (2026-12-31, user, verbatim, on the iPad): "When I only havew one group, holding it does not disolve it". Holding hides the button under the finger, and Godot then leaves out the next `button_down` of that button. A new group with the same number ignored its first tap or hold. The button now listens to the touch itself. `tests/groups.tscn` dissolves the only group three times in a row.
- (2026-12-31, user, verbatim): "In the iPad, how can i group an Abrams and a Leopard in the same group?" and "When I have a group with somw tanks, how can I remove one tank from the group?". Holding a vehicle does both, but nothing said so. Then "yes, add the hint": the first single vehicle selected after the lessons shows it once (`told_hold`), with a text of its own for a mouse. In 14 languages, not read by native speakers.
- (2026-12-31, user, verbatim, after trying both on the iPad): "it works, commit, push and merge to main".
