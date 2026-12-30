extends "res://tests/flow.gd"
## Plays the convoy mission the way a player does: finds it on the map, sets up, commands the convoy, leaves, comes back, loses and wins.
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/convoy.tscn


func _play() -> void:
	_pick("leer")
	_expect(_shows("Mission: bring a convoy through to Dr.-vom-Bruch-Brücke."), "the card tells what the mission is")
	await _check_height()
	_pick("leer")
	_expect(_press("Start mission"), "it can be started")
	await _battle("Leer")
	await _until(func() -> bool: return main._modal != null, "a briefing opens")
	_expect(_shows("Bring the convoy through") and _shows_part("within 8 minutes. 3 of them"), "it tells the rules")
	_escape()
	_expect(main._modal == null and main.battle.preparing, "Escape closes it, and nothing has begun")
	_expect(_mission().side == "nato" and _mission().goal.title == "Dr.-vom-Bruch-Brücke" and _mission().trucks.is_empty(), "BLUE has to open the road")
	await _set_up()
	_expect(_mission().trucks.size() == ConvoyMission.TRUCKS, "the trucks are there")
	await _command_it()
	await _leave_and_come_back()
	_destroy(3)
	await _until(func() -> bool: return main._modal != null, "the mission ends when too few are left")
	_expect(_shows("DEFEAT") and _shows("1 of 6 trucks have arrived"), "the panel tells how many have arrived")
	_expect(not _shows("Tickets left") and _shows("Vehicles destroyed"), "and does not speak of tickets")
	_expect(_press("Try again"), "it can be tried again")
	await _until(func() -> bool: return main.battle != null and not main.battle.over and main._modal == null and not main._changing, "it starts again")
	_expect(main.battle.mission is ConvoyMission and _mission().left == ConvoyMission.TIME and main.battle.preparing, "from the beginning, without another briefing")
	_press("Start battle")
	await _bring_them_in()
	_expect(_shows("VICTORY") and _shows("6 of 6 trucks have arrived"), "the convoy is through")
	_expect(main.medals.count("blitz") == 0 and main.medals.count("hair") == 0, "a short mission is no lightning war")
	_expect(main.campaign.holder("leer") == "nato", "Leer belongs to BLUE")
	_expect(_press("Battle report") and _shows("Damage dealt") and _press("Done"), "the report can be read")
	_press("Continue")
	await _menu()
	_expect(not "leer" in main.menu._markers.missions() and "wismar" in main.menu._markers.missions(), "the mission is off the map")
	await _skirmish()


func _mission() -> ConvoyMission:
	return main.battle.mission


func _command_it() -> void:
	main.control.select_all()
	_expect(not main.control.selection.is_empty() and main.control.selection.all(func(unit: Unit) -> bool: return not unit.cargo), "the trucks take no orders like other vehicles")
	var truck := _mission().trucks[0]
	main.camera.jump_to(truck.position)
	for i in 3:
		await get_tree().process_frame
	_expect(main.control.pick(main.camera.unproject_position(truck.position + Vector3.UP * 2.0)) != truck, "and cannot be picked")
	_expect(_shows_button("Set off") and _press("Set off") and _mission().state() == "drives", "the convoy can leave early")
	await get_tree().process_frame
	_expect(_press("Halt") and _mission().state() == "halted", "it can be halted")
	await get_tree().process_frame
	_key(KEY_T)
	_expect(_mission().state() == "drives", "and sent on with a key")
	var from := truck.position
	await _until(func() -> bool: return truck.position.distance_to(from) > 8.0, "the first truck drives off")


func _shows_button(text: String) -> bool:
	return main.find_children("*", "Button", true, false).any(func(button: Button) -> bool: return button.text == text and button.is_visible_in_tree())


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = code
	event.pressed = true
	main.control._key(event)


func _destroy(count: int) -> void:
	for truck: Unit in _mission().trucks.slice(-count):
		truck.suffer(5000.0, null)


func _bring_them_in() -> void:
	_mission().press()
	for truck in _mission().trucks:
		truck.stand(_mission().goal.position, 0.0)
	await _until(func() -> bool: return main._modal != null, "the mission ends")


func _leave_and_come_back() -> void:
	_destroy(1)
	_mission().trucks[0].stand(_mission().goal.position, 0.0)
	await _until(func() -> bool: return _mission().arrived == 1 and _mission().lost == 1, "one truck arrives and one is lost")
	_press("Halt")
	main._pause()
	_press("Campaign map")
	await _menu()
	_expect(_shows_part("Mission in progress. 1 of 6 trucks have arrived, 1 are lost."), "the card tells how the mission stands")
	main.queue_free()
	await get_tree().process_frame
	await _open()
	_expect(_press("Resume battle"), "it can be resumed")
	await _battle("Leer")
	await _until(func() -> bool: return main._modal != null, "it opens paused")
	_expect(not _shows("Bring the convoy through"), "without a briefing")
	_press("Resume")
	_expect([_mission().arrived, _mission().lost, _mission().trucks.size(), _mission().leaves <= 0.0] == [1, 1, 4, true], "where it stopped")
	_expect(_shows_button("Drive on") and _press("Drive on"), "still halted")
	var truck := _mission().trucks[0]
	var from := truck.position
	await _until(func() -> bool: return truck.position.distance_to(from) > 8.0, "and it drives on")


func _skirmish() -> void:
	main.campaign.threat = "leer"
	main.campaign._store()
	main.menu.refresh("leer")
	_expect(main.menu._start.text == "Defend" and not _shows_part("Mission:"), "defending the place is no mission")
	main.campaign.threat = ""
	main.campaign._store()
	_press("Skirmish")
	_expect(_press("RED"), "the player takes RED")
	_pick("wismar")
	_expect(_press("Mission"), "and the mission")
	await _battle("Wismar")
	await _until(func() -> bool: return main._modal != null, "the briefing opens")
	_expect(_mission().side == "russia" and _shows_part("Gewölbe-Haus"), "this time RED has a convoy")
	_press("Set up your force")
	await _set_up()
	_expect(_mission().trucks.all(func(truck: Unit) -> bool: return truck.id == "truck_russia"), "with its own trucks")
	await _bring_them_in()
	_expect(_shows("VICTORY") and _press("Fight again"), "it can be fought again")
	await _until(func() -> bool: return main.battle != null and not main.battle.over and main._modal == null, "it starts again")
	_expect(main.battle.mission is ConvoyMission, "as the same mission")
