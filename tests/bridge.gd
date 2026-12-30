extends "res://tests/flow.gd"
## Plays the bridge mission the way a player does: finds it on the map, sets up, leaves, comes back, loses and wins.
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/bridge.tscn


func _play() -> void:
	_pick("cologne")
	_expect(not _shows_part("Mission") and main.menu._start.text == "Attack", "Cologne is an ordinary battle")
	_pick("dresden")
	_expect(not _shows_part("until help arrives") and _shows_part("Behind the front line"), "a mission out of reach can wait")
	_pick("friedrichstadt")
	_expect(_shows("Mission: hold Große Brücke until help arrives."), "the card tells what the mission is")
	_expect(_marked() == ["dresden", "friedrichstadt", "fulda", "leer", "straubing", "wismar"], "the map marks all missions: %s" % [_marked()])
	await _check_height()
	_expect(_press("Start mission"), "it can be started")
	await _battle("Friedrichstadt")
	await _until(func() -> bool: return main._modal != null, "a briefing opens")
	_expect(_shows("Hold the bridge") and _shows_part("for 6 minutes") and _shows_part("45 seconds"), "it tells the rules")
	_escape()
	_expect(main._modal == null and main.battle.preparing, "Escape closes it, and nothing has begun")
	var mission := main.battle.mission
	_expect(mission.side == "nato" and mission.goal.title == "Große Brücke" and mission.goal.belongs_to("nato"), "BLUE has the bridge")
	_expect(mission.strength == BridgeMission.PLACES.friedrichstadt.nato, "the waves are as strong as this place needs")
	await _set_up()
	await _until(func() -> bool: return mission.left < BridgeMission.TIME, "the countdown runs")
	await _lose_the_bridge()
	await _leave_and_come_back()
	await _end(false)
	_expect(_shows("DEFEAT") and _shows("RED has taken the bridge."), "the panel tells why")
	_expect(not _shows("Tickets left") and _shows("Vehicles destroyed"), "and does not speak of tickets")
	_expect(_press("Try again"), "it can be tried again")
	await _until(func() -> bool: return main.battle != null and not main.battle.over and main._modal == null and not main._changing, "it starts again")
	_expect(main.battle.mission != null and main.battle.mission.left == BridgeMission.TIME and main.battle.preparing, "from the beginning, without another briefing")
	_press("Start battle")
	main.battle.sides.nato.tickets = 10.0
	await _end(true)
	_expect(_shows("VICTORY") and _shows("The bridge is safe. Help has arrived."), "the bridge has been held")
	_expect(main.medals.count("hair") == 0, "tickets earn no medal in a mission")
	_expect(main.campaign.holder("friedrichstadt") == "nato", "Friedrichstadt belongs to BLUE")
	_press("Continue")
	await _menu()
	_expect(_marked() == ["dresden", "fulda", "leer", "straubing", "wismar"], "the mission is off the map: %s" % [_marked()])
	await _defend()
	await _skirmish()


func _marked() -> Array:
	var out := main.menu._markers.missions()
	out.sort()
	return out


func _lose_the_bridge() -> void:
	var goal := main.battle.mission.goal
	goal.from_save({"owner": "russia", "taking": "russia", "progress": 1.0})
	main.battle.point_changed.emit(goal, "russia")
	_expect(_shows_part("Take the bridge back within 45 seconds"), "the player hears that the bridge is lost")
	await _until(func() -> bool: return main.battle.mission.grace < BridgeMission.GRACE - 0.5, "the enemy is about to win")


func _leave_and_come_back() -> void:
	main.battle.mission.left = 100.0
	main._pause()
	_press("Campaign map")
	await _menu()
	_expect(_shows_part("Mission in progress. Help arrives in 1:40."), "the card tells how the mission stands")
	main.queue_free()
	await get_tree().process_frame
	await _open()
	_expect(_press("Resume battle"), "it can be resumed")
	await _battle("Friedrichstadt")
	await _until(func() -> bool: return main._modal != null, "it opens paused")
	_expect(not _shows("Hold the bridge"), "without a briefing")
	_press("Resume")
	var mission := main.battle.mission
	_expect(mission != null and mission.left > 98.0 and mission.left <= 100.0 and mission.grace < BridgeMission.GRACE - 0.4, "where it stopped: %s" % [mission.to_save() if mission else {}])
	_expect(mission.goal.owner == "russia", "with the bridge in the hands of RED")


## Lets the clock run out for one side.
func _end(victory: bool) -> void:
	var mission := main.battle.mission
	var owner_side := mission.side if victory else UnitCatalog.opponent(mission.side)
	mission.goal.from_save({"owner": owner_side, "taking": owner_side, "progress": 1.0})
	mission.left = 0.2
	mission.grace = 0.2
	await _until(func() -> bool: return main._modal != null, "the mission ends")


## The enemy comes for the bridge. That is an ordinary battle.
func _defend() -> void:
	main.campaign.settle("leer", true, 0.0)
	main.campaign.threat = "friedrichstadt"
	main.campaign._store()
	main.menu.refresh("friedrichstadt")
	_expect(main.menu._start.text == "Defend" and not _shows_part("until help arrives"), "defending it is no mission")
	_press("Defend")
	await _battle("Friedrichstadt")
	await _until(func() -> bool: return not main._changing, "the battle opens")
	_expect(main.battle.mission == null and main._modal == null, "and has no briefing")
	main._pause()
	_press("Campaign map")
	await _menu()
	# Battles that were stored before there were missions know nothing about them.
	var old := BattleSave.waiting()
	old.erase("mission")
	old.battle.erase("mission")
	BattleSave.keep(old)
	main.queue_free()
	await get_tree().process_frame
	await _open()
	_expect(_shows_part("Battle in progress") and _press("Resume battle"), "an older battle can be resumed")
	await _battle("Friedrichstadt")
	await _until(func() -> bool: return main._modal != null, "it opens paused")
	_expect(main.battle.mission == null and _press("Resume"), "and stays an ordinary battle")
	main._pause()
	_press("Campaign map")
	await _menu()


func _skirmish() -> void:
	_press("Skirmish")
	_pick("berlin")
	_expect(not main.menu._mission.visible, "Berlin has no mission")
	_pick("dresden")
	_expect(main.menu._mission.is_visible_in_tree() and _marked() == ["dresden", "friedrichstadt", "fulda", "leer", "straubing", "wismar"], "a skirmish at a bridge offers one")
	_press("Fight")
	await _until(func() -> bool: return main._modal != null, "the game asks about the battle that waits")
	_press("Start new battle")
	await _battle("Dresden")
	await _until(func() -> bool: return not main._changing, "the battle opens")
	_expect(main.battle.mission == null, "an ordinary battle unless the player wants the mission")
	main._pause()
	_press("Campaign map")
	await _menu()
	main._forget_battle()
	main.menu.refresh("dresden")
	_expect(_press("RED") and _press("Thunderstorm"), "the player takes RED and a storm")
	await _check_height()
	_pick("dresden")
	_expect(_press("Mission"), "and the mission")
	await _battle("Dresden")
	await _until(func() -> bool: return main._modal != null, "the briefing opens")
	_expect(main.battle.mission.side == "russia" and _shows_part("Augustusbrücke") and _shows_part("BLUE"), "this time BLUE comes for it")
	_press("Set up your force")
	await _set_up()
	await _end(true)
	_expect(_shows("VICTORY") and _press("Fight again"), "it can be fought again")
	await _until(func() -> bool: return main.battle != null and not main.battle.over and main._modal == null, "it starts again")
	_expect(main.battle.mission != null, "as the same mission")
