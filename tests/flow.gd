extends Node
## Plays the start of a campaign the way a player does and checks the menu, the front line and what battles change.
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/flow.tscn
## The temporary folder keeps the player's own settings and campaign untouched.

var main: Main
var failures := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	await _open()
	_expect(not _shows("Fight again"), "no leftovers of the old menu")
	_expect(main.board.chosen == "cologne", "BLUE is sent to Cologne first")

	var places := main.campaign.ids().size()

	_pick("berlin")
	_expect(_shows_part("Behind the front line. Take "), "Berlin is locked and the card says what to take first")
	_expect(not _press("Attack"), "a locked place cannot be attacked")

	_pick("cologne")
	main.campaign._ids.append("nowhere")
	main.campaign._land.neighbours["west"].append("nowhere")
	main.campaign._land.neighbours["nowhere"] = ["west"]
	await main._attack("nowhere")
	_expect(main.battle == null and main.menu != null and _press("Back"), "a map that cannot be opened leads back to the menu")
	main.campaign._ids.erase("nowhere")
	main.campaign._land.neighbours["west"].erase("nowhere")

	_pick("cologne")
	main._curtain.open()
	_expect(_press("Attack") and main._changing, "Cologne can be attacked")
	_press("Attack")
	await get_tree().create_timer(0.6).timeout
	_expect(main._curtain.visible or main.battle != null, "the curtain stays closed although it was still opening")
	await _battle("Cologne")
	await _orders()
	await _finish(true)
	_expect(_shows("The front line moves. 1 of %d places taken." % places), "the victory panel tells about the front")
	main.audio.loop("engine", 1.0, 10.0, -13.0)
	_expect(_press("Continue"), "the victory panel leads on")
	_press("Continue")
	await _menu()
	_expect(main._stage.find_children("*", "CampaignMap", true, false).size() == 1, "pressing twice opens one campaign map")
	await get_tree().create_timer(1.2).timeout
	_expect(main.audio._loops.engine.volume_db < -50.0, "no engine noise on the campaign map")
	_expect(main.campaign.holder("cologne") == "nato", "Cologne belongs to BLUE")
	_expect(_shows("1 of %d places taken" % places), "the menu counts Cologne")
	_pick("cologne")
	_expect(not _press("Attack"), "a taken place cannot be attacked again")

	_pick("fulda")
	var plan: Dictionary = Weather.forecast("fulda", 1)[3]
	_expect(_press("Night"), "the hour of the attack can be chosen")
	_expect(_shows_part(Weather.KINDS[plan.kind].name), "the card tells the weather to expect at night")
	_expect(_press("Attack"), "the place behind Cologne is open now")
	await _battle("Fulda Gap")
	_expect(main.battle.weather.kind == plan.kind and main.battle.weather.darkness() > 0.9, "the battle starts at night in the forecast weather")
	_expect(main.hud.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text.contains(Weather.KINDS[plan.kind].name)), "the HUD shows the weather")
	await get_tree().process_frame
	_expect(main.dusk.look.lamps > 1.2, "and the world is lit for it")
	main.battle.weather.turn("fog" if plan.kind != "fog" else "clear")
	_expect(_shows(Weather.KINDS[main.battle.weather.kind].news), "a change of weather is announced")
	main.settings.lightning = false
	main._tune_weather()
	main.battle.weather.struck.emit()
	_expect(main.dusk.flash == 0.0 and main.weather_view.find_children("*", "Bolt", true, false).is_empty(), "lightning can be turned off")
	main.settings.lightning = true
	main._tune_weather()
	main.battle.weather.struck.emit()
	_expect(main.dusk.flash > 0.0 and main.weather_view.find_children("*", "Bolt", true, false).size() == 1, "and on again")
	main._pause()
	var hour := main.battle.weather.hour
	await get_tree().create_timer(0.3).timeout
	_expect(main.battle.weather.hour == hour, "time stands still in a pause")
	_expect(_press("Settings"), "settings open from the pause panel")
	main.settings.music = 0.35
	_escape()
	await get_tree().process_frame
	_expect(_shows("Paused") and get_tree().paused, "Escape leads from the settings back to the pause panel")
	_expect(is_equal_approx(Settings.restore().music, 0.35), "and keeps the changes")
	_expect(_press("Campaign map"), "the pause panel leads back to the map")
	await _menu()
	_expect(main.campaign.taken() == 1, "leaving a battle takes nothing")
	_expect(main.dusk.look.lamps == 1.0 and main.dusk.look.cover == 0.0, "the campaign map is back in the clear evening")
	_expect(Settings.restore().window == 3, "the chosen hour is remembered")

	_pick("fulda")
	_press("Attack")
	await _battle("Fulda Gap")
	await _finish(false)
	_expect(_shows("The front line did not move."), "the defeat panel tells about the front")
	_expect(_press("Try again"), "a lost battle can be fought again")
	await _until(func() -> bool: return main.battle != null and not main.battle.over, "the battle starts again")
	_expect(main.battle.weather.darkness() > 0.9 and main.battle.weather.kind == plan.kind, "at the same hour and in the same weather")
	await _finish(false)
	_expect(_press("Campaign map"), "the defeat panel leads back to the map")
	await _menu()
	_expect(main.campaign.taken() == 1, "a defeat changes nothing")

	_expect(_press("RED"), "the side can be changed")
	_expect(main.campaign.taken() == 0 and main.board.chosen == "berlin", "RED has a campaign of its own and starts in Berlin")
	_expect(_press("BLUE"), "and changed back")
	main.board.present(main.campaign, "cologne")
	main.board.present(main.campaign)
	await get_tree().create_timer(3.0).timeout
	var lines := main.board._front.get_children().filter(func(node: Node) -> bool: return not node is MeshInstance3D)
	_expect(lines.size() == 1, "one front line is left when it is redrawn while it moves")
	_expect(main.campaign.taken() == 1, "BLUE kept its progress")

	main.queue_free()
	await get_tree().process_frame
	await _open()
	_expect(main.campaign.taken() == 1, "progress survives closing the game")

	_expect(_press("About"), "the menu opens the about view")
	_expect(_shows("Version " + str(ProjectSettings.get_setting("application/config/version"))), "it shows the version")
	_expect(_shows_part("OpenStreetMap contributors"), "and the credits")
	_expect(main._modal.find_children("*", "Button", true, false).any(func(b: Button) -> bool: return b.text == "More Games" and b.pressed.is_connected(AboutView.open_store)),
		"with a button for the other games")
	_expect(_press("Licences") and _shows_part("Permission is hereby granted"), "the licences can be read")
	_escape()
	await get_tree().process_frame
	_expect(_shows_part("OpenStreetMap contributors") and _press("Done") and main._modal == null, "Escape leads back from them, and Done closes the view")

	_expect(_press("Start over"), "the campaign can be started over")
	_expect(_press("Keep playing") and main.campaign.taken() == 1, "after a question")
	await get_tree().process_frame
	_press("Start over")
	await get_tree().process_frame
	for button: Button in main._modal.find_children("*", "Button", true, false):
		if button.text == "Start over":
			button.pressed.emit()
	_expect(main.campaign.taken() == 0, "starting over gives everything back")
	print("flow checked, %d failed" % failures)
	get_tree().quit(mini(failures, 1))


func _open() -> void:
	main = load("res://src/main.tscn").instantiate()
	add_child(main)
	await _menu()


func _menu() -> void:
	await _until(func() -> bool: return main.menu != null and main.board != null and main.battle == null, "the campaign map opens")
	await get_tree().create_timer(0.6).timeout
	_expect(main.menu != null and main.menu.is_visible_in_tree(), "the menu is on the screen")


func _battle(title: String) -> void:
	await _until(func() -> bool: return main.battle != null and main.menu == null and main.board == null, "the battle replaces the map")
	_expect(main.file.meta.name == title, "the battle is fought in " + title)


## Selects and orders like a player, and pauses in the middle of a gesture.
func _orders() -> void:
	var control := main.control
	control.select_all()
	var units := control.selection.duplicate()
	_expect(units.size() == 5, "all five vehicles can be selected")
	var to: Vector3 = main.battle.data.on_ground(main.battle.points[0].position)
	control.move(to)
	_expect(units.any(func(u: Unit) -> bool: return u.order == Unit.Order.MOVE), "they follow a move order")
	control._middle = true
	control._right_from = Vector2(10, 10)
	control._left_from = Vector2(10, 10)
	control._gestures.press(0, Vector2(100, 100), 0.0)
	control._gestures.press(1, Vector2(200, 100), 0.0)
	main._pause()
	main._resume()
	_expect(not control._middle and control._right_from == Vector2.INF and control._left_from == Vector2.INF
		and control._gestures.state == TouchGestures.State.IDLE and control._gestures._fingers.is_empty(), "a pause lets go of buttons and fingers")
	await get_tree().process_frame


func _escape() -> void:
	var event := InputEventAction.new()
	event.action = "ui_cancel"
	event.pressed = true
	main._unhandled_input(event)


func _finish(victory: bool) -> void:
	main.battle.sides["russia" if victory else "nato"].tickets = 0.0
	await _until(func() -> bool: return main._modal != null, "the battle ends")


func _pick(id: String) -> void:
	main.board.camera.global_transform = main.board._shown.transform()
	main.board.pick(main.board.screen_of(id))
	_expect(main.board.chosen == id, "tapping %s chooses it" % id)


func _until(done: Callable, what: String) -> void:
	var limit := Time.get_ticks_msec() + 15000
	while not done.call() and Time.get_ticks_msec() < limit:
		await get_tree().process_frame
	_expect(done.call(), what)


func _expect(right: bool, what: String) -> void:
	print("%s  %s" % ["ok  " if right else "FAIL", what])
	failures += int(not right)


func _press(text: String) -> bool:
	for button: Button in main.find_children("*", "Button", true, false):
		if text in [button.text, button.tooltip_text] and button.is_visible_in_tree() and not button.disabled:
			if button.toggle_mode:
				button.button_pressed = true
			button.pressed.emit()
			return true
	return false


func _shows(text: String) -> bool:
	return _labels().has(text)


func _shows_part(text: String) -> bool:
	return _labels().any(func(t: String) -> bool: return t.contains(text))


func _labels() -> Array:
	return main.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree()).map(func(l: Label) -> String: return l.text)
