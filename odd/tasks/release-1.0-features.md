# Steel Dusk 1.0.0: counter-attacks, veterans, skirmish, translations, medals

Objective: the features proposed after the first look at the game, finished before version 1.0.0 is released.
Branch: `feat/war-update`. Delivery strategy: `ask-on-risk` (applies only when the user asks to publish).
Test runners: `godot --headless --path . -s tests/run_tests.gd`, `res://tests/flow.tscn`, `res://tests/resume.tscn`, `res://tests/sim.tscn`.

## Specs

The user asked: "Before we release v1.0.0 let also implement the other features you mentioned". S1 to S5 quote the proposal this refers to.

- **S1 Counter-attacks.** "An enemy that fights back on the map. Right now the enemy never attacks and a defeat costs you nothing, so the front only moves your way. If it struck back, you'd have to defend places you've taken, and losing would matter."
  Assumptions: after a battle the enemy may march on one taken place at the front, more often on higher difficulty and after a lost attack. The player defends it, or fights elsewhere and loses it. The enemy leaves a side alone that holds fewer than two places, and rests after a defence that was won.
- **S2 Veterans.** "Veterans that carry over. Vehicles earn ranks in battle, but lose them when it ends. Taking your best few into the next battle would make players care about keeping them alive."
  Assumptions: the three best survivors with a rank join the next campaign battle in place of ordinary vehicles of the opening force, so the force does not grow.
- **S3 Skirmish.** "Skirmish mode. You can't replay a place you've taken until you start over. Letting players choose any map, hour, weather and difficulty reuses everything you've already built."
  Assumption: a skirmish changes neither the campaign nor the veterans.
- **S4 Languages.** "German and Spanish. The game is English only, and it's set in Germany, so German is the obvious first translation."
  The game takes the language of the device when it has it, and English otherwise (L5). A flag in the menu opens a window with 14 languages, each with its flag and its name underneath, and highlights the one in use (L6 to L10).
- **S5 Medals.** Changed 2026-12-29: "I dont want GameCenter Achievements. Lets do our achievements and medals instead". The first proposal named "winning on Ace or taking a city without losing a tank" as examples.
  Assumptions: medals live in the game only, on every platform. Some have three levels (bronze, silver, gold) for what adds up over many battles, others are earned once. Finished battles count, skirmishes included. Starting a campaign over keeps them.

Everything new has to survive closing the game, including a battle that waits to be resumed.

## Tasks

- [x] T1 (S1) Counter-attacks. Route: inline. Risk: none. Evidence: 13 new rule tests (RED first), `tests/war.tscn`; the defender wins 46 of 80 unattended battles.
- [x] T2 (S2) Veterans. Route: inline. Risk: none. Same commit as T1.
- [x] T3 (S3) Skirmish. Route: inline. Risk: none. Evidence: `tests/skirmish.tscn`; the menu needs at most 657 of the 665 units that an iPhone leaves.
- [x] T4 (S5) Achievements and medals of our own. Route: inline. Risk: none. Evidence: 9 new rule tests, `tests/medals.tscn`.
- [x] T5 (S4) German and Spanish. Route: inline. Risk: none. Evidence: 5 new tests (every text in the code, the catalogues and the campaign map is in the table), `tests/languages.tscn` opens every panel in both languages and measures it.
- [x] T6 README, pictures, iOS export and build. Route: inline. Evidence: unsigned release build succeeds; the export contains German and Spanish. Not yet tried on a real iPhone or iPad.

## Log

- L1 (2026-12-29, user, verbatim): "Before we release v1.0.0 let also implement the other features you mentioned".
- L2 (2026-12-29, user, verbatim): "in the iphone and ipad it works well", about `9436b37` on real devices.
- L3 (2026-12-29, user, verbatim): "I dont want GameCenter Achievements. Lets do our achievements and medals instead". Nothing of Game Center had been built yet. S5 and T4 changed.
- L4 The closing run found that the weapon of a loaded shell got an extra `faction` entry (from `9436b37`, no effect on play). The side now goes on the shell. The test also waited too briefly for new damage: a quiet first minute happened in 3 of 24 loaded battles and in 2 of 24 that were never stored, so it now waits two minutes.
- L5 (2026-12-29, user, verbatim): "Remove the automatic button. It the device is in one of the lauguages implemented it will use it by default, and if not it will use English".
- L6 (2026-12-29, user, verbatim): "Can we translate it to more languages? French, Italian,".
- L7 (2026-12-29, user, verbatim): "The Settings Window is a bit crowded. Maybe we need a new window just for the Lauguages? with flangs and the names underneath" and "something nice".
- L8 (2026-12-29, user, verbatim): "ALos, lets add some more languages". Chosen: Portuguese (Brazil), Dutch, Polish, Czech and Turkish, which the font of the game covers.
- L9 (2026-12-29, user, verbatim): "What about Chinese? Japanese? Korean?". Added, Chinese is Simplified. Noto Sans is cut down to the characters in use (257 kB in all) and has the line height of Barlow, or the windows would grow in every language. No translation has been read by a native speaker.
- L10 (2026-12-29, user, verbatim): "LEts add Russian". Its letters come from Noto Sans as well.
- L11 (2026-12-29, user, verbatim): "push and merge", for `feat/war-update` into `main`.
- L12 (2026-12-29, user, verbatim): "In the iPAd, when I click on another language, I get double". Changing the language goes from menu to menu, and the old menu and map were only removed on the way into a battle. The test now counts them.
- L13 (2026-12-29, user, verbatim): "push and merge", for `fix/double-menu` into `main`.
- L14 (2026-12-30, user, verbatim): "use this one as the iOS icon", with a picture made in GPT image. It is `assets/icons/ios_icon.png`; `app_icon.png` stays for macOS and comes from Blender. The preset needs `icons/icon_1024x1024` as well: with only the App Store icon, every home-screen size stayed the old one.
- L15 (2026-12-30, user, verbatim): "yes", to commit, push and merge `feat/ios-icon` into `main`.
- L16 (2026-12-31, user, verbatim): "lets release v1.0.0 binaries for Windows, Linux, and Mac in github. the Mac version has to be signed and notarized like we did for out other games." and "use the ios icon for the binaries". `ios_icon.png` is now the icon of the window, the Mac app and the Windows program, which needs `modify_resources`. `app_icon.png` no longer ships.
- L17 (2026-12-31, user, verbatim): "yes, do it and show me the page first", to the privacy policy button under About, a page for it on the website and a new export for Xcode. The page itself is in the repository of the website.
- L18 (2026-12-31, user, verbatim): "yes, fix it, export again, commit, push and merge to main". The first lines of About stayed English in every language: the import kept the `\n` of the key as two characters, so the game never found it (`unescape_keys`). The new test asks the game for every text in every language.
- L19 (2026-12-31, user, verbatim): "I need build 2" and "yes, commit and push to main". The iOS build number is 2; build 1 has no privacy policy button.
- L20 (2026-12-31, user, verbatim): "yes, do it and open xcode", to build number 3 with the five small towns and the traffic fix, and to 20 places in the texts and the campaign screenshot for the App Store.
