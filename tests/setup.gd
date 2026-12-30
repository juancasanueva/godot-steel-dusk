extends "res://tests/flow.gd"
## Sets up a force the way a player does: placing, turning, moving and taking back, then starting the battle.
##   HOME=$(mktemp -d) godot --headless --path . res://tests/setup.tscn


func _play() -> void:
	_pick("cologne")
	_press("Attack")
	await _until(func() -> bool: return main.battle != null and main.menu == null and not main._changing, "the battle opens")
	await get_tree().process_frame
	var battle := main.battle
	var control := main.control
	var purse: SideState = battle.sides.nato
	_expect(battle.preparing and battle.clock == 0.0 and battle.units.is_empty(), "it waits for the player, and there is nobody yet")
	_expect(_shows("Set up your force") and purse.supply == Deployment.BUDGET, "the player has a budget")
	_expect(not _press("Start battle"), "nobody starts without vehicles")
	_expect(_find(ScoreBar).is_empty() and _find(SupportButton).is_empty(), "score and strikes come later")
	_expect(_find(UnitCard).size() == UnitCatalog.roster("nato").size() + 4, "vehicles and defences are on offer")

	var home: Vector3 = battle.data.cell_centre(battle.navigator.nearest_open(battle.data.cell_of(battle.bases.nato)))
	_card("leopard2a7").pressed.emit()
	_expect(control.mode == "leopard2a7", "a card arms the pointer")
	_look(home)
	control.act(_middle())
	_expect(battle.count("nato") == 1 and purse.supply == Deployment.BUDGET - 280.0, "a tap puts the vehicle there")
	var tank := battle.units[0]
	_expect(tank.position.distance_to(home) < 15.0, "%.0f m from the place" % tank.position.distance_to(home))
	_look(battle.bases.russia)
	control.act(_middle())
	_expect(battle.count("nato") == 1 and _shows("Stay on your side of the line"), "but not beyond the line")
	_look(home)
	control.act(_middle())
	_expect(battle.count("nato") == 2 and control.mode == "leopard2a7", "the card stays armed for another one")
	control._mouse_button(_click(MOUSE_BUTTON_RIGHT, true))
	control._mouse_button(_click(MOUSE_BUTTON_RIGHT, false))
	_expect(control.mode == "", "a right click puts it away")

	control.select([tank] as Array[Unit])
	var before := tank.heading
	_expect(_press("Turn (R)") and absf(angle_difference(tank.heading, before)) > 0.1, "a vehicle can be turned")
	control._key(_key(KEY_R))
	_expect(absf(angle_difference(tank.heading, before)) > 0.5, "also with the keyboard")
	var from := tank.position
	_look(home + (battle.bases.nato - battle.bases.russia).normalized() * -90.0)
	control.act(_middle())
	_expect(tank.position.distance_to(from) > 40.0 and battle.clock == 0.0, "and moved at once")
	control._key(_key(KEY_F))
	_expect(control.mode == "", "nobody attacks yet")
	_expect(_press("Take back (Delete)") and battle.count("nato") == 1 and purse.supply == Deployment.BUDGET - 280.0, "and taken back for the full price")
	_expect(control.selection.is_empty(), "then it is no longer selected")

	await get_tree().process_frame
	_expect(_press("Clear") and battle.units.is_empty() and purse.supply == Deployment.BUDGET, "everything can be cleared")
	_expect(_press("Auto") and battle.count("nato") >= 4 and purse.supply < Deployment.BUDGET, "or set up by itself")
	control.select_all()
	_expect(control.selection.size() == battle.count("nato"), "all vehicles can be selected")
	control.select([] as Array[Unit])
	_look(home)
	_card("gun_nato").pressed.emit()
	control.act(_middle())
	var guns := battle.units.filter(func(u: Unit) -> bool: return u.fixed)
	_expect(guns.size() == 1, "a gun joins them")

	var plan := battle.deployment.plan("nato")
	var left := purse.supply
	main._pause()
	_press("Campaign map")
	await _menu()
	_expect(_press("Resume battle"), "a battle can be left while setting up")
	await _until(func() -> bool: return main.battle != null and main._modal != null, "it opens paused")
	_press("Resume")
	battle = main.battle
	control = main.control
	await get_tree().process_frame
	_expect(battle.preparing and battle.clock == 0.0 and battle.sides.nato.supply == left, "and is still waiting")
	_expect(_same(battle.deployment.plan("nato"), plan), "with everything in its place")
	_expect(_shows("Set up your force"), "with the same tools")

	_expect(_press("Start battle") and not battle.preparing, "then the battle starts")
	await get_tree().create_timer(0.3).timeout
	_expect(battle.clock > 0.0 and battle.count("russia") >= 4, "time runs and the enemy is there")
	_expect(battle.units.all(func(u: Unit) -> bool: return u.faction == "nato" or battle.deployment.owns("russia", u.position)), "behind its own line")
	_expect(not _shows("Set up your force") and _find(ScoreBar).size() == 1 and _find(SupportButton).size() == UnitCatalog.SUPPORTS.size(), "the tools make way for the score and the strikes")
	_expect(_find(UnitCard).size() == UnitCatalog.roster("nato").size(), "and for reinforcements")
	_expect(control.find_children("*", "SetupLine", true, false).is_empty() and battle.find_children("*", "SetupLine", true, false).is_empty(), "the line is gone")
	var gun: Unit = battle.units.filter(func(u: Unit) -> bool: return u.fixed and u.faction == "nato")[0]
	control.select_all()
	_expect(not control.selection.has(gun), "select everything means the vehicles")
	control.select([gun] as Array[Unit])
	control.move(battle.bases.nato)
	_expect(_shows("Defences cannot move") and gun.order == Unit.Order.HOLD, "a gun stays where it is")

	var old := battle.get_instance_id()
	await _finish(false)
	_expect(_press("Try again"), "after a defeat")
	await _until(func() -> bool: return main.battle != null and main.battle.get_instance_id() != old and not main._changing, "the player sets up again")
	_expect(main.battle.preparing and _same(main.battle.deployment.plan("nato"), plan), "and finds the last plan in place")
	_expect(_press("Start battle"), "ready to go")


func _find(kind: Script) -> Array:
	return main.hud.find_children("*", "", true, false).filter(func(n: Node) -> bool: return is_instance_of(n, kind) and n.is_visible_in_tree())


func _card(id: String) -> UnitCard:
	return _find(UnitCard).filter(func(c: UnitCard) -> bool: return c.id == id)[0]


func _middle() -> Vector2:
	return main.get_viewport().get_visible_rect().size * 0.5


func _look(at: Vector3) -> void:
	main.camera.frame(main.battle.data, at, main.camera.rig.yaw, 150.0)


func _click(button: MouseButton, down: bool) -> InputEventMouseButton:
	var event := InputEventMouseButton.new()
	event.button_index = button
	event.pressed = down
	event.position = _middle()
	return event


func _key(key: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	return event


func _same(now: Array[Dictionary], then: Array[Dictionary]) -> bool:
	if now.size() != then.size():
		return false
	for i in now.size():
		if now[i].id != then[i].id or now[i].at.distance_to(then[i].at) > 3.0 or absf(angle_difference(now[i].heading, then[i].heading)) > 0.01:
			print(now[i], " was ", then[i])
			return false
	return true
