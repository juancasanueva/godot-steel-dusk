extends "res://tests/flow.gd"
## Opens every panel in German and Spanish and checks that it fits on a phone.
##   HOME=$(mktemp -d) godot --headless --path . res://tests/languages.tscn

const HIGHEST := 665.0
const WIDEST := 1180.0


func _play() -> void:
	for id: String in ["cologne", "fulda", "frankfurt"]:
		main.campaign.settle(id, true, 0.0)
	main.campaign.threat = "fulda"
	main.campaign.keep_veterans([{"id": "bradley", "rank": 3, "dealt": 1900.0}, {"id": "leopard2a7", "rank": 3, "dealt": 1800.0}, {"id": "ah64", "rank": 3, "dealt": 1700.0}])
	main.settings.language = ""
	_press_any("settings")
	var offered := main._modal.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text in Words.LANGUAGES.values())
	_expect(offered.size() == 3 and not _shows_part("Automatic"), "the settings offer three languages")
	var lit := offered.filter(func(b: Button) -> bool: return b.button_pressed).map(func(b: Button) -> String: return b.text)
	_expect(lit == [Words.LANGUAGES[Words.spoken("")]], "the language of the device is chosen: %s" % [lit])
	main.settings.language = "en"
	main._close_modal()
	await get_tree().process_frame
	for language: String in ["Deutsch", "Español"]:
		_press_any("settings")
		_expect(_press(language), "the settings offer " + language)
		await _measure(language + ": settings")
		var old := main.menu
		main._dismiss.call()
		await _until(func() -> bool: return is_instance_valid(main.menu) and main.menu != old and not main._changing, "the map opens anew")
		var attack: String = {"Deutsch": "Angreifen", "Español": "Atacar"}[language]
		_pick("leer")
		await get_tree().process_frame
		_expect(main.menu._start.atr(main.menu._start.text) == attack, "the menu speaks " + language)
		await _check_height()
		main.settings.skirmish = true
		main.menu.mode_changed.emit()
		await _check_height()
		main.settings.skirmish = false
		main.menu.mode_changed.emit()
		for ask: Callable in [func() -> void: main._attack("leer"), main._ask_restart, main._ask_abandon, main._open_about, func() -> void: main.menu.medals_requested.emit()]:
			ask.call()
			await _measure(language)
			main._close_modal()
			await get_tree().process_frame
	_pick("fulda")
	_press("Defend")
	await _battle("Brecha de Fulda")
	_expect(_shows_part("unidades"), "the HUD speaks Spanish")
	main.hud.toast(Hud.LESSONS[3][2])
	await get_tree().process_frame
	_expect(main.hud._hint_panel.size.x < WIDEST, "the longest hint fits")
	main._pause()
	await _measure("pause")
	main._resume()
	main.battle.sides.nato.aces = 1
	main.battle.sides.nato.helicopters = 3
	main.battle.sides.nato.kills = 30
	await _finish(true)
	await _measure("victory")


func _measure(what: String) -> void:
	for i in 3:
		await get_tree().process_frame
	var card: Control = main._modal.find_children("*", "PanelContainer", true, false)[0]
	var needs := card.get_combined_minimum_size()
	_expect(needs.x <= WIDEST and needs.y <= HIGHEST, "%s fits: %d x %d" % [what, needs.x, needs.y])


func _press_any(icon: String) -> void:
	for button: Button in main.menu.find_children("*", "Button", true, false):
		if button.icon == UiStyle.icon(icon):
			button.pressed.emit()
