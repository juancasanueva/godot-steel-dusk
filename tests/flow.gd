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
	_expect(main.board.chosen == "cologne", "NATO is sent to Cologne first")

	var places := main.campaign.ids().size()

	_pick("berlin")
	_expect(_shows_part("Behind the front line. Take "), "Berlin is locked and the card says what to take first")
	_expect(not _press("Attack"), "a locked place cannot be attacked")

	_pick("cologne")
	_expect(_press("Attack"), "Cologne can be attacked")
	await _battle("Cologne")
	await _finish(true)
	_expect(_shows("The front line moves. 1 of %d places taken." % places), "the victory panel tells about the front")
	_expect(_press("Continue"), "the victory panel leads on")
	await _menu()
	_expect(main.campaign.holder("cologne") == "nato", "Cologne belongs to NATO")
	_expect(_shows("1 of %d places taken" % places), "the menu counts Cologne")
	_pick("cologne")
	_expect(not _press("Attack"), "a taken place cannot be attacked again")

	_pick("fulda")
	_expect(_press("Attack"), "the place behind Cologne is open now")
	await _battle("Fulda Gap")
	main._pause()
	_expect(_press("Campaign map"), "the pause panel leads back to the map")
	await _menu()
	_expect(main.campaign.taken() == 1, "leaving a battle takes nothing")

	_pick("fulda")
	_press("Attack")
	await _battle("Fulda Gap")
	await _finish(false)
	_expect(_shows("The front line did not move."), "the defeat panel tells about the front")
	_expect(_press("Try again"), "a lost battle can be fought again")
	await _until(func() -> bool: return main.battle != null and not main.battle.over, "the battle starts again")
	await _finish(false)
	_expect(_press("Campaign map"), "the defeat panel leads back to the map")
	await _menu()
	_expect(main.campaign.taken() == 1, "a defeat changes nothing")

	_expect(_press("Russia"), "the side can be changed")
	_expect(main.campaign.taken() == 0 and main.board.chosen == "berlin", "Russia has a campaign of its own and starts in Berlin")
	_expect(_press("NATO"), "and changed back")
	_expect(main.campaign.taken() == 1, "NATO kept its progress")

	main.queue_free()
	await get_tree().process_frame
	await _open()
	_expect(main.campaign.taken() == 1, "progress survives closing the game")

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
		if button.text == text and button.is_visible_in_tree() and not button.disabled:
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
