extends BattleCase
## Defences built around a captured flag while the battle goes on.

const FLAG := Vector3(-60, 0, 60)


func _battle(owner := "nato") -> Battle:
	var battle := make_battle()
	battle.start()
	battle.clock = 100.0
	battle.points[0].from_save({"owner": owner, "taking": owner, "progress": 1.0})
	battle.sides.nato.supply = 1000.0
	battle.sides.russia.supply = 1000.0
	battle.unit_added.connect(func(unit: Unit) -> void: unit.spotted = false)  # Nothing to draw and nothing to hear.
	return battle


func _build(battle: Battle, id: String, at: Vector3) -> Unit:
	return battle.deployment.place(id, at, INF, battle.points[0])


func _run(battle: Battle, seconds: float) -> void:
	for i in roundi(seconds / 0.1):
		battle.clock += 0.1
		for unit: Unit in battle.units.duplicate():
			if unit.alive:
				unit.tick(0.1)
		battle.navigator.tick()


func test_a_side_builds_only_around_flags_it_fully_holds() -> void:
	var battle := _battle()
	var setup := battle.deployment
	equal(setup.closed("nato", battle.points[0]), "", "a flag that is ours")
	equal(setup.closed("russia", battle.points[0]), "You can build here once this flag is fully yours", "that of the enemy")
	equal(setup.closed("nato", battle.points[1]), "You can build here once this flag is fully yours", "that of nobody")
	battle.points[0].progress = 0.9
	equal(setup.closed("nato", battle.points[0]), "You can build here once this flag is fully yours", "one that is still going up")
	battle.points[0].progress = 1.0
	var enemy := battle.spawn("t90m", FLAG + Vector3(20, 0, 0))
	equal(setup.closed("nato", battle.points[0]), "You can build here once the enemy is driven off", "with an enemy in the circle")
	equal(setup.place("gun_nato", FLAG, INF, battle.points[0]), null, "so nothing is built")
	equal(battle.sides.nato.supply, 1000.0, "and nothing is paid")
	enemy.position = FLAG + Vector3(40, 0, 0)
	equal(setup.closed("nato", battle.points[0]), "", "with an enemy beside it")
	finish(battle)


func test_the_ground_reaches_80_metres_from_the_flag() -> void:
	var battle := _battle()
	var setup := battle.deployment
	equal(setup.problem("gun_nato", FLAG + Vector3(20, 0, -76), INF, [], battle.points[0]), "", "79 m away, beyond the line of the setup")
	equal(setup.problem("gun_nato", FLAG + Vector3(20, 0, -79), INF, [], battle.points[0]), "Build closer to the flag", "81 m away")
	equal(setup.problem("gun_nato", FLAG + Vector3(-33, 0, 0), INF, [], battle.points[0]), "Build closer to the flag", "at the edge of the map")
	equal(setup.problem("gun_nato", Vector3(0, 0, 60), INF, [], battle.points[0]), "Control points have to be taken in battle", "inside a circle that is not ours")
	_build(battle, "gun_nato", FLAG)
	equal(setup.problem("nest_nato", FLAG + Vector3(2, 0, 0), INF, [], battle.points[0]), "There is no room here", "on top of a gun")
	finish(battle)


func test_a_place_does_not_betray_an_enemy_out_of_sight() -> void:
	var battle := _battle()
	var enemy := battle.spawn("t90m", FLAG + Vector3(20, 0, -50))
	equal(battle.deployment.problem("gun_nato", enemy.position, INF, [], battle.points[0]), "", "nobody has seen it")
	enemy.seen_until.nato = battle.clock + 1.0
	equal(battle.deployment.problem("gun_nato", enemy.position, INF, [], battle.points[0]), "There is no room here", "now it is in the way")
	finish(battle)


func test_building_costs_the_same_and_counts_the_same() -> void:
	var battle := _battle()
	_build(battle, "gun_nato", FLAG)
	equal(battle.sides.nato.supply, 860.0, "supply after a gun")
	for i in 11:
		battle.spawn("traps_nato", Vector3(-80, 0, -80 + i * 6))
	equal(battle.deployment.problem("nest_nato", FLAG + Vector3(20, 0, 0), INF, [], battle.points[0]), "No more defences fit in", "with twelve")
	battle.units[0].suffer(9999.0, null)
	equal(battle.deployment.problem("nest_nato", FLAG + Vector3(20, 0, 0), INF, [], battle.points[0]), "", "a destroyed one frees its place")
	battle.sides.nato.supply = 80.0
	equal(battle.deployment.problem("nest_nato", FLAG + Vector3(20, 0, 0), INF, [], battle.points[0]), "Not enough supply", "without the means")
	finish(battle)


func test_a_gun_needs_a_quarter_of_a_minute() -> void:
	var battle := _battle()
	var gun := _build(battle, "gun_nato", FLAG)
	near(gun.building, 15.0, 0.001, "seconds for a gun")
	var weak := gun.health
	check(weak < gun.max_health * 0.4, "it starts out weak: %.0f" % weak)
	var enemy := battle.spawn("brdm2", FLAG + Vector3(60, 0, 0))
	enemy.seen_until.nato = INF
	var full := enemy.health
	for i in 149:
		battle.clock += 0.1
		gun.tick(0.1)
	check(gun.building > 0.0 and gun.target == null and enemy.health == full, "it neither aims nor fires before it is ready")
	check(gun.health > weak * 2.0, "but grows stronger")
	battle.clock += 0.2
	gun.tick(0.2)
	equal(gun.building, 0.0, "ready")
	near(gun.health, gun.max_health, 1.0, "at full strength")
	for i in 10:
		battle.clock += 0.1
		gun.tick(0.1)
	equal(gun.target, enemy, "now it aims")
	finish(battle)


func test_damage_during_the_work_stays() -> void:
	var battle := _battle()
	var gun := _build(battle, "gun_nato", FLAG)
	_run(battle, 5.0)
	gun.suffer(100.0, null)
	_run(battle, 10.1)
	near(gun.health, gun.max_health - 100.0, 1.0, "strength of a gun that was hit")
	var other := _build(battle, "gun_nato", FLAG + Vector3(20, 0, 0))
	other.suffer(other.max_health * 0.5, null)
	check(not other.alive, "half of its strength destroys a gun that has just been started")
	finish(battle)


func test_the_enemy_shoots_at_a_gun_that_is_not_ready() -> void:
	var battle := _battle()
	var gun := _build(battle, "gun_nato", FLAG)
	gun.seen_until.russia = INF
	var tank := battle.spawn("t90m", FLAG + Vector3(60, 0, 0))
	equal(battle.pick_target(tank), gun, "target")
	finish(battle)


func test_walls_protect_and_hold_only_when_they_are_ready() -> void:
	var battle := _battle()
	var bags := battle.deployment.place("sandbags_nato", FLAG, -PI / 2, battle.points[0])
	var traps := battle.deployment.place("traps_nato", FLAG + Vector3(20, 0, 0), -PI / 2, battle.points[0])
	near(bags.building, 5.0, 0.001, "seconds for sandbags")
	near(traps.building, 5.0, 0.001, "seconds for tank traps")
	var tank := battle.spawn("bradley", FLAG + Vector3(-9, 0, 0), -PI / 2)
	var gun: Dictionary = UnitCatalog.UNITS.t90m.weapons[0]
	battle.strike(tank, gun, null, "russia", Vector3.LEFT, tank.position, 10.0)
	var bare := tank.max_health - tank.health
	check(battle.data.cost_at(traps.position) < Navigator.TRAPS, "the way is still open")
	_run(battle, 5.1)
	equal(battle.data.cost_at(traps.position), Navigator.TRAPS, "now it is blocked")
	tank.health = tank.max_health
	battle.strike(tank, gun, null, "russia", Vector3.LEFT, tank.position, 10.0)
	near(tank.max_health - tank.health, bare * bags.def.cover, 0.5, "damage behind sandbags that are ready")
	finish(battle)


func test_the_enemy_flattens_walls_that_are_not_ready() -> void:
	var battle := _battle()
	var before := battle.data.costs.duplicate()
	var traps := battle.deployment.place("traps_nato", FLAG, -PI / 2, battle.points[0])
	var ours := battle.spawn("leopard2a7", FLAG + Vector3(2, 0, 0), PI / 2)
	ours.speed = 3.0
	battle.tick_walls(0.1)
	equal(traps.building > 0.0 and traps.alive, true, "our own tank drives around the workers")
	battle.remove(ours)
	battle.spawn("t90m", FLAG + Vector3(2, 0, 0), PI / 2).speed = 3.0
	battle.tick_walls(0.1)
	check(not traps.alive, "that of the enemy does not")
	battle.bury_the_dead()
	check(battle.data.costs == before, "and the ground is as before")
	finish(battle)


func test_our_vehicles_look_for_a_way_around_what_we_build() -> void:
	var battle := _battle()
	var tank := battle.spawn("leopard2a7", FLAG + Vector3(-20, 0, -60), -PI / 2)
	var far := battle.spawn("leopard2a7", Vector3(60, 0, -60), PI / 2)
	tank.command_move(FLAG + Vector3(-20, 0, 30))
	far.command_move(Vector3(20, 0, -60))
	while tank.remaining_path().is_empty() or far.remaining_path().is_empty():
		battle.navigator.tick()
		OS.delay_msec(1)
	var before := far.remaining_path()
	check(tank.crosses(FLAG + Vector3(-20, 0, -10), 4.0) and not far.crosses(FLAG + Vector3(-20, 0, -10), 4.0), "only one of them comes past")
	var gun := _build(battle, "gun_nato", FLAG + Vector3(-20, 0, -10))
	for i in 100:
		battle.navigator.tick()
		OS.delay_msec(1)
	check(not tank.crosses(gun.position, 2.0) and tank.is_moving(), "it drives around the gun")
	equal(far.remaining_path(), before, "the other one keeps its way")
	finish(battle)


func test_a_battle_can_be_left_while_a_gun_is_being_built() -> void:
	var battle := _battle()
	var gun := _build(battle, "gun_nato", FLAG)
	_run(battle, 5.0)
	var saved := gun.to_save({})
	var copy := battle.spawn("gun_nato", FLAG + Vector3(30, 0, 0))
	copy.from_save(saved)
	near(copy.building, 10.0, 0.05, "seconds left")
	near(copy.health, gun.health, 0.01, "strength so far")
	saved.erase("building")
	copy.from_save(saved)
	equal(copy.building, 0.0, "battles of earlier versions know nothing about it")
	finish(battle)


# --- The enemy ----------------------------------------------------------------

## A battle on a real map in which RED holds the flag in the middle of its road and has some vehicles at its base.
func _red_holds(battle: Battle, vehicles: int) -> CapturePoint:
	battle.preparing = false
	battle.clock = 100.0
	battle.unit_added.connect(func(unit: Unit) -> void: unit.spotted = false)
	var flag := battle.points[0]
	flag.from_save({"owner": "russia", "taking": "russia", "progress": 1.0})
	for at in battle.navigator.formation(battle.bases.russia, vehicles, 14.0):
		battle.spawn("bmp3", at)
	battle.sides.russia.supply = 2000.0
	return flag


## Lets a side finish its search for the best place. Returns how many frames that took.
func _look_around(battle: Battle) -> int:
	var frames := 0
	while battle.deployment.searching():
		battle.deployment.tick()
		frames += 1
	return frames


## Lets the commander think about what to buy until it has decided `times` times. Returns the defences that it began.
func _purchases(battle: Battle, boss: Commander, times: int) -> Array[Unit]:
	for i in times:
		battle.sides.russia.supply = 2000.0
		battle._deploy_wait.russia = 0.0
		boss._buy()
		for wait in 200:
			battle.navigator.tick()
			if battle.navigator._task == -1:
				break
			OS.delay_msec(1)
		_look_around(battle)
	return battle.units.filter(func(unit: Unit) -> bool: return unit.fixed)


func test_the_enemy_digs_in_at_the_flags_it_holds() -> void:
	seed(5)
	var battle := make_battle_at("leer")
	var flag := _red_holds(battle, 8)
	var works := _purchases(battle, Commander.new(battle, "russia", 2), 80)
	check(works.size() > 0 and works.size() <= Commander.WORKS_AT_A_FLAG, "a few defences: %d" % works.size())
	check(works.all(func(unit: Unit) -> bool: return unit.position.distance_to(flag.position) <= Deployment.FIELD + 5.0 and unit.building > 0.0), "around its flag, and they take time")
	for unit in works:
		battle.remove(unit)
	var road := battle.navigator.find_path(battle.bases.nato, flag.position)
	for role: String in ["gun", "gun", "nest"]:
		var before := battle.units.size()
		battle.deployment.dig_in(Deployment.of("russia", role), "russia", flag)
		check(battle.units.size() == before and _look_around(battle) > 8, "the search is spread over several frames")
		check(battle.units[-1].def.role == role and covers(battle, battle.units[-1], road), "a %s looks down the road we have to take" % role)
	finish(battle)


func test_the_enemy_does_not_always_dig_in() -> void:
	seed(5)
	var battle := make_battle_at("leer")
	_red_holds(battle, 2)
	var vehicles: Array[int] = []
	battle.unit_added.connect(func(unit: Unit) -> void: if unit.fixed: vehicles.append(battle.count("russia")))
	var boss := Commander.new(battle, "russia", 2)
	_purchases(battle, boss, 60)
	check(not vehicles.is_empty() and vehicles.min() >= Commander.ENOUGH_VEHICLES, "vehicles come first: %s" % [vehicles])
	finish(battle)
	battle = make_battle_at("leer")
	var flag := _red_holds(battle, 8)
	boss = Commander.new(battle, "russia", 2)
	var enemy := battle.spawn("m1a2", flag.position + Vector3(60, 0, 0))
	enemy.seen_until.russia = INF
	check(_purchases(battle, boss, 40).is_empty(), "nobody digs under fire")
	enemy.seen_until.russia = 0.0
	flag.from_save({"owner": "russia", "taking": "russia", "progress": 0.8})
	check(_purchases(battle, boss, 40).is_empty(), "or at a flag that is not fully theirs")
	finish(battle)


func test_better_commanders_dig_in_more_often() -> void:
	for i in 2:
		check(Commander.LEVELS[i].digs > 0.0 and Commander.LEVELS[i].digs < Commander.LEVELS[i + 1].digs, "level %d" % i)
	check(Commander.LEVELS[2].digs < 0.5, "but most of what they buy are vehicles")


func test_a_defence_rises_from_the_ground() -> void:
	var battle := _battle()
	for id: String in UnitCatalog.defences("nato"):
		var unit := battle.spawn(id, FLAG)
		check(unit.view.height() > 1.0 and unit.view.height() < 5.0, "height of %s: %.1f m" % [id, unit.view.height()])
		battle.build(unit)
		check(unit.view.position.y < -0.7 and unit.view.position.y > -unit.view.height(), "%s sticks out from the beginning" % id)
		unit.building = 0.05
		unit.tick(0.1)
		equal(unit.view.position.y, 0.0, "%s when it is ready" % id)
		battle.remove(unit)
	finish(battle)
