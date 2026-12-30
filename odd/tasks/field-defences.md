# Steel Dusk: build defences at captured flags during the battle

Objective: the player clicks a flag it holds and builds guns, nests, sandbags and tank traps around it while the battle goes on. The enemy does the same.
Branch: `feat/setup-phase` (before the merge of `setup-phase.md`, on which this builds). Delivery strategy: `ask-on-risk` (applies only when the user asks to publish).
Test runners: `godot --headless --path . -s tests/run_tests.gd`, scene tests in `tests/*.tscn`, `sim.tscn` for the balance.

## Specs

S1 to S5 quote the proposals the user accepted (L2, L4, L5).

- **S1 Opening.** "**No vehicle selected:** clicking anywhere in the circle of a flag you hold opens the four defences." "**Tanks selected:** clicking the circle still sends them there. Clicking the round **letter badge** (A to E) above the flag opens the defences instead." "If the flag isn't fully yours, or enemies are inside the circle, the game says so in one line instead of opening the cards. The first time you capture a flag, a short hint tells you about it."
  Assumption: with vehicles selected, the badge of a flag where nothing can be built stays a marching order, because that is where help is needed most.
- **S2 Placing.** "The four defence cards appear, and the area where you can build lights up around that flag." "You choose a card and click a place inside the area. The card stays active, so you can place several in a row, and **R** still turns them." "A click outside the area, or **Esc**, closes it."
- **S3 Rules.** "**Only around flags you hold.** You can build within about 80 m of a point that is fully yours, and not while enemies are inside it." "**It takes time.** A gun needs about 15 seconds to set up, sandbags and tank traps about 5. You see it being built, and it can be destroyed before it's ready." "**Same money, same limit.** It uses the supplies you'd spend on reinforcements, and twelve defences per side stays the maximum. A destroyed one frees its place." "**No refund during the battle.**"
- **S4 Enemy.** "**The enemy does it too.** It would sometimes dig in at flags it has taken, so you'd have to flank or shell them."
- **S5 Everywhere.** Touch and mouse, 14 languages, fits an iPhone, stored battles (also with a half-built gun), and "measuring the balance on all 15 maps again".

## Tasks

- [x] T1 (S3) Rules: where and when a side can build, building time, saving. Route: inline. Tests first.
- [x] T2 (S4) The enemy builds at its flags. Route: inline. Tests first.
- [x] T3 (S1, S2) Opening at a flag, area, cards, placing, closing, hints. Route: inline. Scene test.
- [x] T4 (S5) Texts in 14 languages, fonts, README. Route: inline.
- [ ] T5 (S5) Balance on all maps, all scene tests, exports. Route: inline.

## Log

- L1 (2026-12-30, user, verbatim): "What about been able to also buy defences (AT guns, barriers, sandbags...) during the game? because if I capture a flag, maybe I want to add AT guns there? what do you think?"
- L2 The answer proposed the rules in S3 and S4 and a shield button beside the cards.
- L3 (2026-12-30, user, verbatim): "maybe you get that option if you click on the captures flag circle?"
- L4 The answer replaced the button by S1 and S2 and ended: "Shall I build it this way?"
- L5 (2026-12-30, user, verbatim): "yes"
