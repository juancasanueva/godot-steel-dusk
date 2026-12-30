extends "res://tests/flow.gd"
## Plays counter-attacks and veterans the way a player meets them.
##   HOME=$(mktemp -d) godot --headless --path . res://tests/war.tscn


func _play() -> void:
	for id: String in ["cologne", "fulda", "frankfurt"]:
		main.campaign.settle(id, true, 0.0)
	main.campaign.threat = "fulda"
	main.campaign.keep_veterans([{"id": "m1a2", "rank": 2, "dealt": 900.0}])
	await _reopen()
	_expect(main.board.chosen == "fulda" and _shows_part("RED is attacking"), "the menu leads to the place under attack")
	_expect(_shows_part("M1A2 Abrams"), "and lists the veterans")
	await _check_height()

	_pick("tuebingen")
	_expect(_press("Attack") and _shows_part("RED is marching on Fulda Gap"), "attacking elsewhere warns first")
	_expect(_press("Back") and main.battle == null, "and can be called off")
	await get_tree().process_frame
	_pick("fulda")
	_expect(not _press("Attack") and _press("Defend"), "the place can be defended")
	await _battle("Fulda Gap")
	_expect(main.battle.held_points() == {"nato": Battle.DUG_IN, "russia": 0}, "the defender holds the points near its base")
	_expect(main.camera.rig.focus.distance_to(main.battle.deployment.front("nato")) < 2.0 and main.battle.points.any(func(p: CapturePoint) -> bool: return p.owner == "nato" and p.position.distance_to(main.camera.rig.focus) < 2.0), "the camera shows the point at the front")
	var old: Array = main.battle.units.filter(func(u: Unit) -> bool: return u.faction == "nato" and u.rank > 0)
	_expect(old.size() == 1 and old[0].id == "m1a2" and old[0].rank == 2, "the veteran is there with its rank")
	_expect(main.battle.sides.nato.supply == Deployment.budget("nato", main.campaign.veterans) and main.battle.sides.nato.supply < Deployment.BUDGET, "who takes the place of another vehicle")
	await _set_up()
	_expect(is_instance_valid(old[0]) and main.battle.units.has(old[0]), "the veteran fights with the others")
	_expect(main.battle.units.any(func(u: Unit) -> bool: return u.faction == "nato" and u.fixed), "behind defences")
	_expect(not main.battle.units.any(func(u: Unit) -> bool: return u.faction == "russia" and u.fixed), "the attacker has none")

	main._pause()
	_press("Campaign map")
	await _menu()
	_expect(main.board.chosen == "fulda" and _press("Resume battle"), "a defence can be resumed")
	await _battle("Fulda Gap")
	await _until(func() -> bool: return main._modal != null, "it opens paused")
	_press("Resume")
	_expect(main._kind == "defend", "and is still a defence")
	for unit: Unit in main.battle.units:
		if unit.id == "bradley":
			unit.dealt = 1600.0
			unit.rank = 3
	await _finish(true)
	_expect(_shows_part("Fulda Gap stays yours"), "the panel says that the place is saved")
	_expect(_shows_part("These veterans join") and _shows_part("M2A3 Bradley"), "and who joins the next battle")
	_expect(main.campaign.taken() == 3 and main.campaign.threat == "", "nothing changes on the map")
	_press("Continue")
	await _menu()

	main.campaign.threat = "frankfurt"
	main.board.present(main.campaign)
	_pick("tuebingen")
	_press("Attack")
	_expect(_press("Start new battle"), "the threat can be ignored")
	await _battle("Tübingen")
	_expect(main.battle.held_points() == {"nato": 0, "russia": 0}, "an attack starts without points")
	await _set_up()
	await _finish(true)
	_expect(_shows_part("Nobody defended Frankfurt, and it fell to RED."), "but the place falls")
	_press("Continue")
	await _menu()
	_expect(main.campaign.holder("frankfurt") == "russia" and main.campaign.holder("tuebingen") == "nato", "the map shows both changes")

	main.campaign.threat = "tuebingen"
	main.campaign._store()
	await _reopen()
	_expect(_press("Defend"), "a new threat")
	await _battle("Tübingen")
	await _set_up()
	await _finish(false)
	_expect(_shows_part("was lost") and not _press("Try again"), "a lost defence cannot be tried again")
	_press("Campaign map")
	await _menu()
	_expect(main.campaign.holder("tuebingen") == "russia" and main.campaign.can_attack("tuebingen"), "but the place can be taken back")


func _reopen() -> void:
	main.queue_free()
	await get_tree().process_frame
	await _open()
