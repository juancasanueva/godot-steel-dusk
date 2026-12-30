extends BattleCase
## The commander who guards the fuel stores of a raid.


## A raid on Fulda with a tank and a fighting vehicle of BLUE, and the commander of RED.
func _begin(level := 1) -> Battle:
	var battle := make_battle_with_strikes("fulda")
	battle.preparing = true
	for i in battle.points.size():
		battle.points[i].id = battle.data.meta.objectives[i].id
	battle.mission = RaidMission.at_place(battle, "fulda", "nato")
	for id: String in ["leopard2a7", "bradley", "bradley"]:
		battle.spawn(id, battle.bases.nato + Vector3(0, 0, battle.units.size() * 12.0))
	battle.commanders = [battle.commander("russia", level)]
	battle.start()
	return battle


func _warden(battle: Battle) -> Warden:
	return battle.commanders[0]


func _raid(battle: Battle) -> RaidMission:
	return battle.mission


func _enemies(battle: Battle, role := "") -> Array:
	return battle.units.filter(func(unit: Unit) -> bool: return unit.faction == "russia" and unit.def.role != "store" and (role == "" or unit.def.role == role))


func _show(battle: Battle, at: Vector3) -> Unit:
	var raider := _raid(battle).raiders()[0]
	raider.stand(at, 0.0)
	raider.seen_until.russia = INF
	return raider


func test_only_the_enemy_of_a_raid_has_a_warden() -> void:
	var battle := _begin()
	check(battle.commander("russia", 1) is Warden and battle.commander("russia", 2) is Warden, "on every level")
	check(not battle.commander("nato", 1) is Warden, "not the raiders")
	battle.mission = null
	check(not battle.commander("russia", 1) is Warden and battle.commander("russia", 2) is Ace, "nor anybody in other battles")
	finish_strikes(battle)


func test_the_garrison_stands_at_the_flags() -> void:
	for level in 3:
		var battle := _begin(level)
		var plan: Dictionary = Warden.POSTS[level]
		equal(battle.sides.russia.supply, 0.0, "it has no supply left")
		equal(_enemies(battle, "scout").size(), plan.patrols, "scouts")
		for role: String in ["gun", "nest", "mbt", "ifv", "sam"]:
			check(_enemies(battle, role).filter(func(unit: Unit) -> bool: return unit.position.distance_to(_raid(battle).goal.position) < Deployment.FIELD + 5.0).size() >= plan.stores.count(role), "level %d: %s at the stores" % [level, role])
		for point in battle.points:
			check(_enemies(battle).any(func(unit: Unit) -> bool: return unit.def.role != "scout" and unit.position.distance_to(point.position) < Deployment.FIELD + 5.0), "level %d: somebody is at %s" % [level, point.id])
			equal(battle.crews(point).nato, 0)
		equal(battle.sides.russia.ledger.of("store_russia").used, 0, "the report does not mention the stores")
		finish_strikes(battle)


func test_no_level_is_a_walk() -> void:
	for level in 3:
		var battle := _begin(level)
		var guards := _enemies(battle).filter(func(unit: Unit) -> bool: return unit.position.distance_to(_raid(battle).goal.position) < Deployment.FIELD + 5.0)
		for role: String in ["gun", "nest", "mbt", "ifv", "sam"]:
			check(level == 1 and role == "nest" or guards.any(func(unit: Unit) -> bool: return unit.def.role == role), "level %d: %s at the stores" % [level, role])
		check(_enemies(battle, "scout").size() >= 2, "level %d: patrols between the flags" % level)
		finish_strikes(battle)


func test_only_scouts_move_before_the_alarm() -> void:
	var battle := _begin()
	battle.sides.russia.supply = 1500.0
	var there := _enemies(battle).size()
	for i in 40:
		battle.clock += 3.0
		battle.commanders[0].tick(3.0)
	check(_enemies(battle, "scout").all(func(unit: Unit) -> bool: return unit.is_moving()), "scouts drive from flag to flag")
	for unit: Unit in _enemies(battle):
		check(unit.def.role == "scout" or unit.order == Unit.Order.HOLD, "a %s stays" % unit.id)
	equal(_enemies(battle).size(), there, "nobody joins them")
	equal(battle.sides.russia.supply, 1500.0, "and no strike is called")
	finish_strikes(battle)


func test_everybody_hunts_after_the_alarm() -> void:
	var battle := _begin()
	var goal := _raid(battle).goal.position
	var tank: Unit = _enemies(battle, "mbt")[0]
	var scout: Unit = _enemies(battle, "scout")[0]
	scout.stand(goal + Vector3(0, 0, 80), 0.0)
	var raider := _show(battle, goal + Vector3(-Warden.LEASH - 120.0, 0, 0))
	_raid(battle).raise_alarm()
	_warden(battle)._command()
	check(scout.is_moving() and scout.goal.distance_to(raider.position) < 5.0, "whoever is close drives to a raider that it sees")
	check(tank.order == Unit.Order.HOLD or tank.goal.distance_to(goal) < 60.0, "but the guards of the stores do not go so far")
	raider.stand(goal + Vector3(-Warden.LEASH + 60.0, 0, 0), 0.0)
	_warden(battle)._command()
	check(tank.goal.distance_to(raider.position) < 5.0, "they do when it comes closer")
	raider.seen_until.russia = 0.0
	battle.clock += Warden.REMEMBERS + 1.0
	_warden(battle)._command()
	check(scout.goal.distance_to(goal) < 60.0 and tank.goal.distance_to(goal) < 60.0, "and go back when they have lost it")
	finish_strikes(battle)


func test_some_block_the_way_out_when_the_stores_are_gone() -> void:
	for level in 3:
		var battle := _begin(level)
		_raid(battle).raise_alarm()
		_raid(battle).stores.clear()
		for unit: Unit in _enemies(battle):
			if unit.fights():
				battle.remove(unit)
		var hunters: Array[Unit] = []
		for i in 30:
			hunters.append(battle.spawn("bmp3", battle.bases.russia + Vector3(-i * 9.0, 0, -100)))
		var raider := _show(battle, Vector3(0, 0, 0))
		_warden(battle)._command()
		var blocks := hunters.filter(func(unit: Unit) -> bool: return unit.goal.distance_to(_raid(battle).way_out) < 70.0).size()
		var follows := hunters.filter(func(unit: Unit) -> bool: return unit.goal.distance_to(raider.position) < 5.0).size()
		equal(blocks + follows, 30, "all of them are busy")
		check(blocks >= 2 and follows >= 6, "level %d: %d wait at the way out" % [level, blocks])
		finish_strikes(battle)


func test_it_buys_what_can_hunt() -> void:
	var battle := _begin()
	_raid(battle).raise_alarm()
	var warden := _warden(battle)
	for role: String in ["artillery", "sam"]:
		equal(warden._want(role, {"mbt": 3, "ifv": 2}), 0.0, "no %s against vehicles on the ground" % role)
	check(warden._want("mbt", {}) > warden._want("scout", {}), "rather tanks than scouts")
	var some := warden._want("helicopter", {"mbt": 3, "ifv": 2})
	check(warden._want("helicopter", {"mbt": 3, "ifv": 1}) > some * 3.0, "helicopters when hardly anybody can shoot at them")
	check(warden._want("sam", {"helicopter": 2}) > warden._want("sam", {"helicopter": 1}), "and air defences against helicopters")
	for i in 100:
		check(not warden._next_purchase() in ["msta", "pantsir", "gun_russia"], "it buys only what it wants")
	finish_strikes(battle)


func test_some_block_the_way_out_and_the_others_hunt() -> void:
	for level in 3:
		var battle := _begin(level)
		var warden := _warden(battle)
		var tanks := []
		for i in 40:
			tanks.append(battle.spawn("t90m", battle.bases.russia))
		var blocking := tanks.filter(func(unit: Unit) -> bool: return warden._blocks(unit))
		check(absf(blocking.size() / 40.0 - Warden.POSTS[level].blocks) < 0.35, "level %d: %d of 40" % [level, blocking.size()])
		equal(tanks.filter(func(unit: Unit) -> bool: return warden._blocks(unit)), blocking, "nobody changes its mind")
		finish_strikes(battle)


func test_guards_stay_guards_in_a_battle_that_goes_on() -> void:
	var battle := _begin()
	var guards := _warden(battle)._guards.duplicate()
	check(guards.size() >= 3, "%d guards" % guards.size())
	var again: Warden = battle.commander("russia", 1)
	for unit: Unit in guards:
		check(unit in again._guards, "a %s" % unit.id)
	finish_strikes(battle)


func test_scouts_stay_away_from_where_the_raiders_start() -> void:
	for map: String in RaidMission.PLACES:
		for side: String in ["nato", "russia"]:
			var battle := make_battle_with_strikes(map)
			battle.preparing = true
			for i in battle.points.size():
				battle.points[i].id = battle.data.meta.objectives[i].id
			battle.mission = RaidMission.at_place(battle, map, side)
			var warden := Warden.new(battle, UnitCatalog.opponent(side), 2)
			var rounds := warden._rounds()
			check(rounds.size() >= 2 and _raid(battle).goal in rounds, "%s, %s: %d flags to drive to" % [map, side, rounds.size()])
			check(rounds.all(func(flag: CapturePoint) -> bool: return flag.position.distance_to(battle.bases[side]) >= Warden.AWAY), "none of them is close to the headquarters")
			warden.set_up()
			for unit in battle.units:
				check(unit.def.role != "scout" or unit.position.distance_to(battle.bases[side]) > Warden.AWAY - Deployment.FIELD, "nor does a scout start there")
			finish_strikes(battle)
