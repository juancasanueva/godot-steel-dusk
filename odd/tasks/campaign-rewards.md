# Steel Dusk: rewards on the campaign map

Objective: some places give the player something for as long as they are held, so that it matters where to attack next and what to protect.
Branch: `feat/campaign-rewards`. Delivery strategy: `ask-on-risk` (applies only when the user asks to publish).
Test runners: `godot --headless --path . -s tests/run_tests.gd`, scene tests in `tests/*.tscn`.

## Specs

What the user agreed to: "Right now every place you conquer counts the same, so it hardly matters where you attack next. With rewards, some places would give you something for as long as you hold them: **A port, such as Hamburg:** extra supply when you set up your force. **An airfield town:** a free drone or air strike in every battle. **A factory town:** your lost veterans come back sooner, or one vehicle type costs less. The enemy's counter-attacks would matter more too, because losing a place would also mean losing its reward. You'd have to decide whether to push forward or protect what you have. These rewards are only examples. I'd choose the final ones to fit the real places and test that they don't make the game too easy." The details below are assumptions, to be tried by the user.

- S1 Four kinds of rewards, each at two places that have such a thing in reality and lie on different sides of the country. The other seven places give none. Two places of a kind add up.
  - Port (Hamburg, Wismar): 100 more supply to set up the force.
  - Airport (Frankfurt, Berlin): one free air strike in every battle.
  - Factory (Cologne, Görlitz): the battle tank (Leopard 2A7, T-90M) costs 20 less, while setting up and during the battle.
  - Hospital (Tübingen, Dresden): the best veteran that was lost comes back for the next battle.
- S2 A reward counts from the next battle after the place was taken until the place is lost. It is for the player only, in every battle of the campaign, and never in a skirmish.
- S3 The campaign map marks the places with a sign, and the card of a place says what it gives, also while it is threatened.
- S4 Setting up shows which rewards are at work. A free strike and cheaper tanks show their real price on the buttons. The battle report counts what was really paid.
- S5 Taking or losing a place says what is won or lost with it. So does the question before attacking elsewhere while a place is threatened, and a veteran that comes back is named.
- S6 The enemy marches on places with a reward twice as often as on others.
- S7 A battle that was left goes on with the rewards it began with. Battles and campaigns stored before go on.
- S8 The rewards do not make the game too easy: measured with unattended battles, with and without.
- S9 14 languages, README. Everything fits on a phone.

## Tasks

- [x] T1 (S1, S2, S6, S7) Rewards as rules: places, prices, free strikes, supply, hospital, counter-attacks, saves. Route: inline. Commit 796c04b. Evidence: `test_rewards.gd`, 14 tests, seen failing first.
- [x] T2 (S3-S5, S9) Signs, card, setup, buttons, result, questions, languages. Route: inline. Commits d5b443d, f18300b, 1a6637c. Evidence: the language test, with the menu at 663 of 665 units and the longest result panel at 657.
- [x] T3 (S8) Balance: unattended battles with and without rewards, numbers set by them. Route: inline. Commits dd3912d, 7ef048b. Evidence: the table in the log.
- [x] T4 (S2-S5, S9) A test that plays it, README, pictures, all tests, exports. Route: inline. Commits d5b443d, 1a6637c. Evidence: `tests/rewards.tscn`, 70 steps.

## Log

- L1 (2026-12-31, user, verbatim): "yes", to "I suggest **rewards on the campaign map** next. [the text under Specs] Shall I start on the campaign rewards?"
- Design (2026-12-31): who holds which place says everything, so the campaign file stays as it is. A hospital instead of a fourth veteran, because the row of veterans in the menu has no room for more. No reward for the enemy: it would hold all of them at the beginning, when the player has none.
- Hamburg, Frankfurt, Cologne and Tübingen are near the start of BLUE, Wismar, Berlin, Görlitz and Dresden near the start of RED.
- Balance (2026-12-31). Two equal commanders on nine maps, even is 50 %: with two ports of 150 the side wins 72 %, with two factories that take 10 % off all tanks 68 %, with two free air strikes 52 %. Ports went down to 100, factories to one type of tank.
- The player who digs in at three flags (`tests/duel.tscn`, five maps, both sides, 80 battles each) wins this often:

  | Rewards | Veteran | Ace |
  |---|---|---|
  | none | 76 % | 10 % |
  | one of each kind | 82 % | 21 % |
  | all eight | 91 % | 39 % |

  Against Ace all eight stay between 29 % and 39 %, whether a port gives 50 or 100, a factory 20 or 30, and the airports one strike or two. Nobody holds all eight before almost all of Germany is taken, so this was accepted.
- The raid does not get easier with one reward of each kind: Recruit 89 % (89 % without), Veteran 68 % (64 to 77 % without).
- A factory names the tank and a number instead of a percentage, because everything else on the buttons is a number, too.
- The menu was 20 units too high in ten languages. The title is a little smaller and the gaps are narrower now. Nothing more fits into the left column.
- Tests (2026-12-31): 303 unit tests, eleven scene tests, storing on four maps, all languages, 116 tests of the tools and 24 models pass. Native assessment: medium, no review due.
- Risk: none of the items. Saves only get optional entries, and battles stored before go on.
- User (2026-12-31, verbatim), after trying it in the Linux version: "its perfect", then "yes, merge it into main and push". Feature closed.
