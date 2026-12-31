extends "res://tests/flow.gd"
## Opens every panel in every language and checks that it fits on a phone.
##   HOME=$(mktemp -d) godot --headless --path . res://tests/languages.tscn [-- Deutsch Español ...]
## With names it only looks at the menus in those languages, so that several runs can share the work. The battle comes with Français.

const HIGHEST := 665.0
const WIDEST := 1180.0
## French has some of the longest texts, so the battle is in French.
const ATTACK := {"Deutsch": "Angreifen", "Español": "Atacar", "Italiano": "Attacca", "Português": "Atacar", "Nederlands": "Aanvallen",
	"Polski": "Atakuj", "Čeština": "Zaútočit", "Türkçe": "Saldır", "Русский": "Атаковать", "中文": "进攻", "日本語": "攻撃", "한국어": "공격", "Français": "Attaquer"}


func _play() -> void:
	for id: String in ["cologne", "fulda", "ummerstadt", "frankfurt"]:
		main.campaign.settle(id, true, 0.0)
	main.campaign.threat = "fulda"
	main.campaign.keep_veterans([{"id": "bradley", "rank": 3, "dealt": 1900.0}, {"id": "leopard2a7", "rank": 3, "dealt": 1800.0}, {"id": "ah64", "rank": 3, "dealt": 1700.0}])
	main.settings.language = ""
	_expect(_press("Language"), "the menu opens the languages")
	var offered := main._modal.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text in Words.LANGUAGES.values())
	_expect(offered.size() == Words.LANGUAGES.size(), "it offers every language")
	await _measure("languages")
	main._close_modal()
	main.settings.language = "en"
	_press("Language")
	_press("English")
	_expect(main._modal == null and main.settings.language == "en" and not main._changing, "the present language only closes the window")
	var wanted := OS.get_cmdline_user_args()
	for language: String in ATTACK:
		if not wanted.is_empty() and not wanted.has(language):
			continue
		var old := main.menu.get_instance_id()
		_press("Language")
		_expect(_press(language), "the languages offer " + language)
		await _until(func() -> bool: return is_instance_valid(main.menu) and main.menu.get_instance_id() != old and not main._changing, "the map opens anew")
		await get_tree().process_frame
		_expect(_count(MainMenu) == 1 and _count(CampaignMap) == 1, "the old menu and map are gone: %d, %d" % [_count(MainMenu), _count(CampaignMap)])
		_press("Settings")
		await _measure(language + ": settings")
		main._close_modal()
		_pick("tuebingen")
		await get_tree().process_frame
		_expect(main.menu._start.atr(main.menu._start.text) == ATTACK[language], "the menu speaks " + language)
		await _check_height()
		main.settings.skirmish = true
		main.menu.mode_changed.emit()
		await _check_height()
		_pick("dresden")
		await get_tree().process_frame
		var buttons: float = (main.menu._start.get_parent() as Control).get_combined_minimum_size().x
		_expect(main.menu._mission.is_visible_in_tree() and buttons <= MainMenu.WIDTH - 24.0, "both buttons of a place with a mission fit: %d" % buttons)
		main.settings.skirmish = false
		main.menu.mode_changed.emit()
		for ask: Callable in [func() -> void: main._attack("leer"), main._ask_restart, main._ask_abandon, main._open_about, func() -> void: main.menu.medals_requested.emit()]:
			ask.call()
			await _measure(language)
			main._close_modal()
			await get_tree().process_frame
	if not wanted.is_empty() and not wanted.has("Français"):
		return
	await _brief()
	await _brief_the_convoy()
	await _brief_the_raid()
	_pick("fulda")
	_press("Defend")
	await _battle("Trouée de Fulda")
	_expect(_shows_part("unités"), "the HUD speaks French")
	await _set_up_everywhere()
	for language: String in Words.LANGUAGES:
		Words.apply(language)
		var widest := 0.0
		for lesson: Array in Hud.LESSONS:
			for hint: String in lesson.slice(1):
				main.hud.toast(hint)
				await get_tree().process_frame
				widest = maxf(widest, main.hud._hint_panel.get_combined_minimum_size().x)
		_expect(widest > 100.0 and widest < WIDEST, "the hints fit in %s: %d" % [language, widest])
	Words.apply("fr")
	main._pause()
	await _measure("pause")
	main._resume()
	main.battle.sides.nato.aces = 1
	main.battle.sides.nato.helicopters = 3
	main.battle.sides.nato.kills = 30
	for side: String in main.battle.sides:
		for id: String in UnitCatalog.roster(side) + UnitCatalog.defences(side) + UnitCatalog.SUPPORTS.keys():
			main.battle.sides[side].ledger.buy(id, 1240.0)
			main.battle.sides[side].ledger.deal(id, 2360.0)
			main.battle.sides[side].ledger.lose(id)
	await _finish(true)
	await _measure("victory")
	await _measure_the_longest_result()
	for language: String in Words.LANGUAGES:
		Words.apply(language)
		_expect(_press("Battle report"), "the report opens")
		await _measure(language + ": report")
		_press("Done")
		await get_tree().process_frame


## A place won and another one lost, each with its reward, a veteran from the hospital and medals, all at once.
func _measure_the_longest_result() -> void:
	var report := {"taken": "hamburg", "lost": "tuebingen", "threat": "", "back": [{"id": "m1a2", "rank": 3, "dealt": 2000.0}, {"id": "leopard2a7", "rank": 3, "dealt": 1800.0}]}
	var earned: Array[Dictionary] = []
	for id: String in Medals.LIST.keys().slice(0, 4):
		earned.append({"id": id, "level": 1})
	var before := main._modal
	for language: String in Words.LANGUAGES:
		Words.apply(language)
		main._modal = Dialogs.finished(main.battle, "nato", main.campaign, "attack", report, earned, {"restart": func() -> void: pass, "leave": func() -> void: pass, "report": func() -> void: pass})
		main._layer.add_child(main._modal)
		await _measure(language + ": the longest result")
		main._modal.queue_free()
	main._modal = before


## Everything a mission says, in every language.
func _brief() -> void:
	_pick("dresden")
	_press("Start mission")
	_press("Start new battle")
	await _battle("Dresde")
	await _until(func() -> bool: return main._modal != null, "the briefing opens")
	for language: String in Words.LANGUAGES:
		Words.apply(language)
		main._open(Dialogs.briefing(main.battle, main._close_modal), main._close_modal)
		await _measure(language + ": briefing")
	Words.apply("fr")
	main._close_modal()
	main.battle.start()
	var score: ScoreBar = main.hud.find_children("*", "ScoreBar", true, false)[0]
	for language: String in Words.LANGUAGES:
		Words.apply(language)
		for text: String in ["Take the bridge back", "The bridge is under attack", "Hold the bridge until help arrives"]:
			_expect(score.fitting(Words.t(text)) >= 14, "\"%s\" is easy to read" % Words.t(text))
	Words.apply("fr")
	main._pause()
	_press("Campaign map")
	await _menu()
	main._forget_battle()


func _brief_the_convoy() -> void:
	_pick("leer")
	_press("Start mission")
	_press("Start new battle")
	await _battle("Leer")
	await _until(func() -> bool: return main._modal != null, "the briefing opens")
	for language: String in Words.LANGUAGES:
		Words.apply(language)
		main._open(Dialogs.briefing(main.battle, main._close_modal), main._close_modal)
		await _measure(language + ": briefing")
	Words.apply("fr")
	main._close_modal()
	var tools: Control = main.hud.find_children("*", "SetupPanel", true, false)[0]
	main.battle.start()
	var score: ScoreBar = main.hud.find_children("*", "ScoreBar", true, false)[0]
	for language: String in Words.LANGUAGES:
		Words.apply(language)
		await get_tree().process_frame
		_expect(tools.get_combined_minimum_size().x < 640.0, "the task fits in %s: %d" % [language, tools.get_combined_minimum_size().x])
		for text: String in ScoreBar.CONVOY.values() + ["The convoy breaks through"]:
			var line := Words.t(text)
			if line.contains("%s"):
				line = line % "Dr.-vom-Bruch-Brücke"
			_expect(score.fitting(line) >= 13, "\"%s\" is easy to read" % line)
		for text: String in ConvoyButton.TEXTS.values():
			var width := UiStyle.SEMIBOLD.get_string_size(Words.t(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
			_expect(width <= ConvoyButton.SIZE.x - 12.0, "\"%s\" fits on the button: %d" % [Words.t(text), width])
	Words.apply("fr")
	main._pause()
	_press("Campaign map")
	await _menu()
	main._forget_battle()


## The tools for setting up and the names on the cards, in every language.
func _set_up_everywhere() -> void:
	for language: String in Words.LANGUAGES:
		Words.apply(language)
		for i in 2:
			await get_tree().process_frame
		var tools: Control = main.hud.find_children("*", "SetupPanel", true, false)[0]
		_expect(tools.get_combined_minimum_size().x < 640.0, "the setup tools fit in %s: %d" % [language, tools.get_combined_minimum_size().x])
		var widest := 0.0
		for id: String in ["leopard2a7"] + UnitCatalog.defences("nato"):
			main.control.choose(id)
			await get_tree().process_frame
			widest = maxf(widest, main.hud._hint_panel.get_combined_minimum_size().x)
			main.control.choose(id)
			widest = maxf(widest, main.hud._hint_panel.get_combined_minimum_size().x)
		_expect(widest > 100.0 and widest < WIDEST, "the hints for setting up fit in %s: %d" % [language, widest])
	Words.apply("fr")
	_expect(_press("Clear") or main.battle.count("nato") > 0, "the veterans are there")
	main.battle.start()


func _measure(what: String) -> void:
	for i in 3:
		await get_tree().process_frame
	var card: Control = main._modal.find_children("*", "PanelContainer", true, false)[0]
	var needs := card.get_combined_minimum_size()
	_expect(needs.x <= WIDEST and needs.y <= HIGHEST, "%s fits: %d x %d" % [what, needs.x, needs.y])


func _count(kind: Script) -> int:
	return main.find_children("*", "", true, false).filter(func(n: Node) -> bool: return is_instance_of(n, kind)).size()


func _brief_the_raid() -> void:
	main.campaign.conquer("rothenburg")
	main.board.present(main.campaign)
	_pick("straubing")
	_press("Start mission")
	_press("Start new battle")
	await _battle("Straubing")
	await _until(func() -> bool: return main._modal != null, "the briefing opens")
	var tools: Control = main.hud.find_children("*", "SetupPanel", true, false)[0]
	for language: String in Words.LANGUAGES:
		Words.apply(language)
		main._open(Dialogs.briefing(main.battle, main._close_modal), main._close_modal)
		await _measure(language + ": briefing")
		_expect(tools.get_combined_minimum_size().x < 640.0, "the task fits in %s: %d" % [language, tools.get_combined_minimum_size().x])
	main._close_modal()
	for language: String in Words.LANGUAGES:
		Words.apply(language)
		main.hud.toast(main.hud._advice())
		await get_tree().process_frame
		var width: float = main.hud._hint_panel.get_combined_minimum_size().x
		_expect(width > 100.0 and width < WIDEST, "the hint fits in %s: %d" % [language, width])
	Words.apply("fr")
	main.battle.deployment.auto(main.battle.player)
	main.battle.start()
	var score: ScoreBar = main.hud.find_children("*", "ScoreBar", true, false)[0]
	for language: String in Words.LANGUAGES:
		Words.apply(language)
		for text: String in ScoreBar.RAID.values():
			_expect(score.fitting(Words.t(text)) >= 13, "\"%s\" is easy to read" % Words.t(text))
	Words.apply("fr")
	main._pause()
	_press("Campaign map")
	await _menu()
	main._forget_battle()
