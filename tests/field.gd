extends "res://tests/setup.gd"
## Builds defences at a captured flag the way a player does, while the battle goes on.
##   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . res://tests/field.tscn

const HINT := "Click the circle of a flag you hold to build defences there"
const CHOOSE := "Choose a defence below and place it inside the ring"
const NOT_OURS := "You can build here once this flag is fully yours"
const UNDER_ATTACK := "You can build here once the enemy is driven off"

var _flag: CapturePoint


func _play() -> void:
	main.settings.taught = true
	_pick("cologne")
	_press("Attack")
	await _battle("Cologne")
	await _set_up()
	_quiet_battle()
	var battle := main.battle
	var control := main.control
	var purse: SideState = battle.sides.nato

	_tap_circle()
	_expect(control.site == null and _shows(NOT_OURS) and _defence_cards() == 0, "nothing can be built at a flag of nobody")
	var tank: Unit = battle.units.filter(func(u: Unit) -> bool: return u.faction == "nato" and u.def.role == "mbt")[0]
	tank.position = _flag.position + Vector3(20, 0, 0)
	tank.command_stop()
	_flag.from_save({"owner": "", "taking": "nato", "progress": 0.99})
	await _until(func() -> bool: return _flag.owner == "nato", "our tank captures it")
	_expect(_shows(HINT) and Settings.restore().told_flags, "the first time, a hint tells what flags are good for")
	battle.point_changed.emit(_flag, "russia")
	main.hud.toast("")
	battle.point_changed.emit(_flag, "nato")
	_expect(not _shows(HINT), "but only once")

	purse.supply = 1000.0
	_tap_circle()
	await get_tree().process_frame
	_expect(control.site == _flag and _defence_cards() == 4 and _shows(CHOOSE), "a click on the circle of our flag opens the four defences")
	_expect(_area() != null and absf(_area().position.x - _flag.position.x) < 0.1, "and shows where they can stand")
	_expect(_find(SupportButton).is_empty() and _find(UnitCard).size() == UnitCatalog.roster("nato").size() + 4, "strikes make way for them, reinforcements stay")
	_tap(_flag.position)
	_expect(control.site == _flag, "a click inside changes nothing before a card is chosen")

	_card("gun_nato").pressed.emit()
	_expect(control.mode == "gun_nato" and control.site == _flag, "a card arms the pointer")
	await get_tree().process_frame
	var before := battle.units.size()
	var left := purse.supply
	_tap(_open_ground(50.0))
	var gun := battle.units[-1]
	_expect(battle.units.size() == before + 1 and gun.id == "gun_nato" and gun.building > 14.0, "a click begins to build a gun")
	_expect(purse.supply < left - 135.0 and purse.supply < 1000.0 and control.mode == "gun_nato", "it is paid for, and the card stays active")
	var ahead := gun.heading
	control._key(_key(KEY_R))
	_tap(_open_ground(50.0, gun.position))
	_expect(battle.units.size() == before + 2 and absf(angle_difference(battle.units[-1].heading, ahead)) > 0.2, "R turns the next one")
	_expect(is_equal_approx(gun.heading, ahead), "but not the first")
	_tap(_flag.position + Vector3(0, 0, 120))
	_expect(control.site == null and control.mode == "" and battle.units.size() == before + 2, "a click outside the area closes it")
	await get_tree().process_frame
	_expect(_area() == null and _defence_cards() == 0 and _find(SupportButton).size() == UnitCatalog.SUPPORTS.size(), "the strikes are back")

	gun.building = 0.1
	await _until(func() -> bool: return gun.building == 0.0, "after a while the gun is ready")
	_expect(_shows("Anti-tank gun ready"), "the game says so")

	_tap_circle()
	control._key(_key(KEY_ESCAPE))
	_expect(control.site == null and main._modal == null, "Esc closes it as well")
	_tap_circle()
	_card("traps_nato").pressed.emit()
	control._mouse_button(_click(MOUSE_BUTTON_RIGHT, true))
	control._mouse_button(_click(MOUSE_BUTTON_RIGHT, false))
	_expect(control.site == null and control.mode == "", "so does a right click")
	_tap_circle()
	_expect(_press("Close (Esc)") and control.site == null, "and a button for those who play with their fingers")
	_tap_circle()
	_press("Artillery barrage")
	control.set_mode("barrage")
	_expect(control.site == null, "and any other command")
	control.set_mode("")

	control.select([tank] as Array[Unit])
	tank.command_stop()
	_tap_circle()
	_expect(control.site == null and tank.order == Unit.Order.MOVE, "with a tank selected, the circle stays a marching order")
	tank.command_stop()
	_tap_badge(_flag)
	_expect(control.site == _flag and tank.order == Unit.Order.HOLD and control.selection.is_empty(), "and the badge opens the defences")
	control.select([tank] as Array[Unit])
	_expect(control.site == null, "selecting something closes them")
	var other := battle.points[(battle.points.find(_flag) + 1) % battle.points.size()]
	_tap_badge(other)
	_expect(control.site == null and tank.order == Unit.Order.MOVE and tank.goal.distance_to(other.position) < 30.0, "the badge of any other flag sends the tank there")
	_look(other.position)
	var hidden := battle.spawn("brdm2", control.ground(main.camera.unproject_position(other.position + Vector3.UP * Overlay.BADGE_HEIGHT)))
	hidden.spotted = true
	hidden.seen_until.nato = INF
	tank.command_stop()
	_tap_badge(other)
	_expect(tank.order == Unit.Order.ATTACK and tank.focus == hidden, "unless an enemy stands behind the badge")
	battle.remove(hidden)
	tank.command_stop()
	control.select([] as Array[Unit])
	_tap_badge(other)
	_expect(control.site == null and _shows(NOT_OURS), "or says what is missing")

	_tap_circle()
	_card("nest_nato").pressed.emit()
	var enemy := battle.spawn("brdm2", _flag.position + Vector3(-15, 0, 0))
	enemy.health = 1.0e6
	await _until(func() -> bool: return control.site == null, "an enemy in the circle closes it")
	_expect(_shows(UNDER_ATTACK) and control.mode == "", "and the game says why")
	_tap_circle()
	_expect(control.site == null and _shows(UNDER_ATTACK), "it stays closed as long as the enemy is there")
	battle.remove(enemy)
	_flag.from_save({"owner": "nato", "taking": "nato", "progress": 1.0})

	control.touch_used = true
	purse.supply = 1000.0
	_tap_circle()
	_card("sandbags_nato").pressed.emit()
	_tap(_open_ground(60.0, gun.position))
	var bags := battle.units[-1]
	ahead = bags.heading
	_expect(bags.id == "sandbags_nato" and _press("Turn (R)") and absf(angle_difference(bags.heading, ahead)) > 0.2, "fingers turn what they have just placed")
	_expect(control.site == _flag and control.mode == "sandbags_nato", "and go on placing")
	bags.building = 0.0
	ahead = bags.heading
	_press("Turn (R)")
	_expect(bags.heading == ahead, "what is ready stays as it is")
	control.touch_used = false

	purse.supply = 100.0
	_card("nest_nato").pressed.emit()
	_tap(_open_ground(40.0, bags.position))
	var nest := battle.units[-1]
	_expect(nest.id == "nest_nato" and control.mode == "" and control.site == _flag, "without supply for another one the card is put away")
	var number := battle.units.size()
	main._pause()
	_press("Campaign map")
	await _menu()
	_expect(_press("Resume battle"), "a battle can be left while something is being built")
	await _until(func() -> bool: return main.battle != null and main._modal != null, "it opens paused")
	battle = main.battle
	nest = battle.units.filter(func(u: Unit) -> bool: return u.id == "nest_nato")[0]
	_expect(battle.units.size() == number and nest.building > 10.0 and nest.health < nest.max_health, "the work goes on where it was: %.1f s" % nest.building)
	_press("Resume")
	_expect(main.control.site == null, "with nothing open")


## Our vehicles against nobody: no commander, no enemy vehicles, and flags that stay as they are.
func _quiet_battle() -> void:
	var battle := main.battle
	battle.commanders.clear()
	for unit in battle.units.filter(func(u: Unit) -> bool: return u.faction == "russia"):
		battle.remove(unit)
	_flag = battle.points[0]
	for point in battle.points:
		if point.position.distance_to(battle.bases.nato) < _flag.position.distance_to(battle.bases.nato):
			_flag = point


## Looks at a place and clicks on it.
func _tap(at: Vector3) -> void:
	_look(at)
	main.control.act(_middle())


## Clicks inside the circle, beside the flag and away from every vehicle.
func _tap_circle() -> void:
	_tap(_flag.position + Vector3(-4, 0, 24))


func _tap_badge(point: CapturePoint) -> void:
	_look(point.position)
	main.control.act(main.camera.unproject_position(point.position + Vector3.UP * Overlay.BADGE_HEIGHT))


## Free ground around the flag, away from another place.
func _open_ground(away: float, from := Vector3.INF) -> Vector3:
	for at in main.battle.navigator.formation(_flag.position, 60, 9.0):
		if (from == Vector3.INF or at.distance_to(from) > away * 0.5) and at.distance_to(_flag.position) < 70.0 \
				and main.battle.deployment.obstacle("traps_nato", at, INF, [], _flag) == "":
			return at
	return Vector3.INF


func _defence_cards() -> int:
	return _find(UnitCard).filter(func(card: UnitCard) -> bool: return UnitCatalog.UNITS[card.id].get("fixed", false)).size()


func _area() -> BuildArea:
	var found := main.battle.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is BuildArea and not n.is_queued_for_deletion())
	return found[0] if not found.is_empty() else null
