extends "res://tests/flow.gd"
## Plays the raid the way a player does: finds it on the map, sets up, hides, is seen, leaves, comes back, loses and wins.
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/raid.tscn


func _play() -> void:
	main.campaign.conquer("cologne")
	main.campaign.keep_veterans([{"id": "pzh2000", "rank": 1, "dealt": 700.0}])
	main.board.present(main.campaign)
	_pick("fulda")
	_expect(_shows("Mission: a raid on the fuel stores at Hill 361."), "the card tells what the mission is")
	await _check_height()
	_pick("fulda")
	_expect(_press("Start mission"), "it can be started")
	await _battle("Fulda Gap")
	await _until(func() -> bool: return main._modal != null, "a briefing opens")
	_expect(_shows("Raid behind enemy lines") and _shows_part("You have 8 minutes") and _shows_part("no reinforcements"), "it tells the rules")
	_escape()
	_expect(main._modal == null and main.battle.preparing, "Escape closes it, and nothing has begun")
	_expect(_mission().side == "nato" and _mission().goal.title == "Hill 361" and _mission().stores.size() == RaidMission.STORES, "BLUE has to destroy the stores")
	_expect(_mine().supply == Deployment.BUDGET + RaidMission.HEAD_START, "with more supply than usual to begin with")
	_expect(_cards("m1a2") == 1 and _cards("gun_nato") == 0, "it chooses vehicles but builds nothing")
	await _set_up()
	var force := _force()
	_expect(_cards("m1a2") == 0 and _supports() == 4, "nobody can be called later, but strikes can")
	await _be_seen()
	await _leave_and_come_back()
	for unit in _mission().raiders():
		unit.suffer(9999.0, null)
	await _until(func() -> bool: return main._modal != null, "the mission ends when too few are left")
	_expect(_shows("DEFEAT") and _shows("1 of 3 fuel stores destroyed, vehicles that got out: 0"), "the panel tells how far it went")
	_expect(not _shows("Tickets left") and _shows("Vehicles destroyed"), "and does not speak of tickets")
	_expect(_press("Try again"), "it can be tried again")
	await _until(func() -> bool: return main.battle != null and not main.battle.over and main._modal == null and not main._changing, "it starts again")
	_expect(main.battle.mission is RaidMission and _mission().left == RaidMission.TIME and _mission().stores.size() == RaidMission.STORES and main.battle.preparing, "from the beginning, without another briefing")
	_expect(_force() == force, "and the same vehicles are there again")
	await _set_up()
	await _get_out()
	_expect(_shows("VICTORY") and _shows_part("3 of 3 fuel stores destroyed, "), "the raid is a success")
	_expect(main.medals.count("blitz") == 0 and main.medals.count("hair") == 0, "a short mission is no lightning war")
	_expect(main.campaign.holder("fulda") == "nato", "Fulda belongs to BLUE")
	_expect(main.campaign.veterans.map(func(entry: Dictionary) -> int: return entry.rank) == [2, 1], "those that got out are veterans now, and the one at home still is")
	_expect(_press("Battle report") and _shows("Damage dealt") and _press("Done"), "the report can be read")
	_press("Continue")
	await _menu()
	_expect(not "fulda" in main.menu._markers.missions() and "straubing" in main.menu._markers.missions(), "the mission is off the map")
	await _skirmish()


func _mission() -> RaidMission:
	return main.battle.mission


func _force() -> Array:
	return _mission().raiders().map(func(unit: Unit) -> String: return unit.id)


func _mine() -> SideState:
	return main.battle.sides[main.battle.player]


func _cards(id: String) -> int:
	return main.hud.find_children("*", "UnitCard", true, false).filter(func(card: UnitCard) -> bool: return card.id == id and card.is_visible_in_tree()).size()


func _supports() -> int:
	return main.hud.find_children("*", "SupportButton", true, false).filter(func(button: Control) -> bool: return button.is_visible_in_tree()).size()


## The enemy sees somebody and raises the alarm.
func _be_seen() -> void:
	_expect(not _mission().alarm and _mission().noticed == 0.0, "nobody knows at first")
	var raider := _mission().raiders()[0]
	raider.stand(main.battle.data.on_ground(_mission().goal.position + Vector3(60, 0, 0)), 0.0)
	await _until(func() -> bool: return _mission().noticed > 0.0 or _mission().alarm, "the garrison sees a vehicle")
	_mission().raise_alarm()
	await get_tree().process_frame
	_expect(_shows_part("knows about the raid"), "the alarm is announced")
	main.control.select([raider] as Array[Unit])
	_expect(raider in main.control.selection, "raiders can be commanded")


func _leave_and_come_back() -> void:
	_mission().stores[0].suffer(9999.0, null)
	await _until(func() -> bool: return _mission().stores.size() == 2, "a store blows up")
	_expect(_shows("1 of 3 fuel stores destroyed") and not _shows("Fuel store destroyed"), "which is told once")
	main._pause()
	_press("Campaign map")
	await _menu()
	_expect(_shows_part("Raid in progress. 1 of 3 fuel stores destroyed."), "the card tells how the mission stands")
	main.queue_free()
	await get_tree().process_frame
	await _open()
	_expect(_press("Resume battle"), "it can be resumed")
	await _battle("Fulda Gap")
	await _until(func() -> bool: return main._modal != null, "it opens paused")
	_expect(not _shows("Raid behind enemy lines"), "without a briefing")
	_press("Resume")
	_expect(_mission().alarm and _mission().stores.size() == 2 and main.battle.commanders[0] is Warden, "where it stopped")
	_expect(main.battle.survivors("nato").any(func(entry: Dictionary) -> bool: return entry.id == "pzh2000"), "and the howitzer that had to stay at home is not forgotten")
	_expect(_cards("m1a2") == 0, "still without reinforcements")


func _get_out() -> void:
	for store: Unit in _mission().stores.duplicate():
		store.suffer(9999.0, null)
	await _until(func() -> bool: return _mission().stage() == RaidMission.Stage.LEAVE, "all stores are gone")
	_mission().raiders()[0].rank = 2
	for unit in _mission().raiders():
		unit.stand(_mission().way_out, 0.0)
	await _until(func() -> bool: return main._modal != null, "the mission ends")


func _skirmish() -> void:
	main.campaign.threat = "fulda"
	main.campaign._store()
	main.menu.refresh("fulda")
	_expect(main.menu._start.text == "Defend" and not _shows_part("Mission:"), "defending the place is no mission")
	main.campaign.threat = ""
	main.campaign._store()
	_press("Skirmish")
	_expect(_press("RED"), "the player takes RED")
	_pick("straubing")
	_expect(_press("Mission"), "and the mission")
	await _battle("Straubing")
	await _until(func() -> bool: return main._modal != null, "the briefing opens")
	_expect(_mission().side == "russia" and _mission().stores.all(func(store: Unit) -> bool: return store.id == "store_nato"), "this time BLUE has the stores")
	_press("Set up your force")
	await _set_up()
	await _get_out()
	_expect(_shows("VICTORY") and _press("Fight again"), "it can be fought again")
	await _until(func() -> bool: return main.battle != null and not main.battle.over and main._modal == null, "it starts again")
	_expect(main.battle.mission is RaidMission, "as the same mission")
