extends BattleCase
## The rules of the convoy that has to cross the map.

const TICK := 0.05


## A convoy for a side past all three flags of the small battlefield, which has its trucks on the road already.
func _begin(side := "nato", strikes := false) -> Battle:
	var battle := make_battle_with_strikes() if strikes else make_battle()
	battle.bases.russia = EAST
	for i in 3:
		battle.points[i].id = "ABC"[i]
		battle.points[i].title = "Flag %d" % i
	battle.mission = ConvoyMission.new(battle, side, "ABC" if side == "nato" else "CBA")
	_hand_over(battle, "ABC", side)
	if strikes:
		battle.mission.start()
	else:
		battle.start()
	return battle


func _hand_over(battle: Battle, flags: String, side: String) -> void:
	for point in battle.points:
		if flags.contains(point.id):
			point.from_save({"owner": side, "taking": side, "progress": 1.0 if side else 0.0})


func _convoy(battle: Battle) -> ConvoyMission:
	return battle.mission


## Lets everybody drive and time pass.
func _pass(battle: Battle, seconds: float) -> void:
	for i in roundi(seconds / TICK):
		if battle.over:
			return
		battle.clock += TICK
		battle.navigator.tick()
		while battle.navigator._task != -1 and not WorkerThreadPool.is_task_completed(battle.navigator._task):
			OS.delay_usec(20)
		for unit in battle.units:
			unit.tick(TICK)
		battle.bury_the_dead()
		battle.mission.tick(TICK)


func _winners(battle: Battle) -> Array:
	var out := []
	battle.ended.connect(func(winner: String) -> void: out.append(winner))
	return out


func _news(battle: Battle) -> Array:
	var out := []
	battle.notice.connect(func(text: String, _side: String) -> void: out.append(text))
	return out


func _destroy(battle: Battle, count: int) -> void:
	for truck: Unit in _convoy(battle).trucks.slice(-count):
		truck.suffer(5000.0, null)


func test_two_places_have_a_convoy() -> void:
	for id: String in ["leer", "wismar"]:
		equal(Mission.at(id), "convoy")
		for side: String in ["nato", "russia"]:
			var battle := make_battle_at(id)
			for i in battle.points.size():
				battle.points[i].id = battle.data.meta.objectives[i].id
			var mission := ConvoyMission.at_place(battle, id, side)
			var road := mission.road
			var length := 0.0
			for i in range(1, road.size()):
				length += road[i].distance_to(road[i - 1])
			check(length > 1300.0 and length < 2200.0, "%s %s crosses the map: %d m" % [id, side, length])
			check(road[0].distance_to(battle.bases[side]) < 15.0 and road[-1].distance_to(mission.goal.position) < 15.0, "from the headquarters to the goal")
			check(mission.goal.position.distance_to(battle.bases[UnitCatalog.opponent(side)]) > 700.0, "which is far from the enemy")
			check(range(1, road.size()).all(func(i: int) -> bool: return road[i].distance_to(road[i - 1]) < 10.0), "without gaps")
			for flag in mission.flags:
				check(Array(road).any(func(at: Vector3) -> bool: return at.distance_to(flag.position) < 100.0), "it passes %s" % flag.id)
			for i in range(0, road.size(), 5):
				for k in range(i + 8, road.size(), 5):
					check(road[i].distance_to(road[k]) > 10.0, "nowhere twice: %d and %d" % [i, k])
			finish(battle)


func test_trucks_gather_at_the_headquarters() -> void:
	for side: String in ["nato", "russia"]:
		var battle := _begin(side)
		var trucks := _convoy(battle).trucks
		equal(trucks.size(), ConvoyMission.TRUCKS)
		check(trucks.all(func(truck: Unit) -> bool: return truck.faction == side and truck.def.weapons.is_empty() and truck.held), "they have no weapon and wait")
		equal(battle.sides[side].ledger.total("paid"), battle.units.filter(func(unit: Unit) -> bool: return not unit.cargo and unit.faction == side).reduce(func(sum: float, unit: Unit) -> float: return sum + unit.def.cost, 0.0), "and cost nothing")
		finish(battle)


func test_trucks_are_no_part_of_the_force() -> void:
	var battle := _begin()
	for unit in battle.units.duplicate():
		if not unit.cargo:
			battle.remove(unit)
	equal(battle.count("nato"), 0, "they take no room")
	equal(battle.survivors("nato"), [], "they are no veterans")
	_convoy(battle).trucks[0].position = battle.points[0].position
	equal(battle.crews(battle.points[0]), {"nato": 0, "russia": 0}, "they hold no flag")
	var control := PlayerControl.new()
	control.battle = battle
	equal(control.own_units(true), [] as Array[Unit], "and cannot be selected")
	control.free()
	check(not UnitCatalog.roster("nato").has("truck_nato") and not UnitCatalog.defences("nato").has("truck_nato"), "nor bought")
	finish(battle)


func test_the_convoy_crosses_the_map() -> void:
	var battle := _begin("nato", true)
	var mission := _convoy(battle)
	var winners := _winners(battle)
	var news := _news(battle)
	var from := mission.trucks.map(func(truck: Unit) -> Vector3: return truck.position)
	_pass(battle, ConvoyMission.GATHERS - 1.0)
	equal(news, [])
	for i in 6:
		check(mission.trucks[i].position.distance_to(from[i]) < 6.0, "it stays until it is time")
	var closest := INF
	while not battle.over and battle.clock < 200.0:
		_pass(battle, 0.5)
		for i in range(1, mission.trucks.size()):
			closest = minf(closest, mission.trucks[i].position.distance_to(mission.trucks[i - 1].position))
	check(closest > 8.0, "trucks keep a distance: %.1f m" % closest)
	equal(winners, ["nato"])
	equal([mission.arrived, mission.lost, mission.trucks.size()], [6, 0, 0])
	check(news.has("The convoy sets off") and news.has("6 of 6 trucks have arrived"), "the player hears about it: %s" % [news])
	finish_strikes(battle)


func test_too_few_trucks_lose_the_battle() -> void:
	var battle := _begin("nato", true)
	var winners := _winners(battle)
	_destroy(battle, 3)
	_pass(battle, 0.1)
	check(not battle.over and _convoy(battle).lost == 3, "three are enough")
	_destroy(battle, 1)
	_pass(battle, 0.1)
	equal(winners, ["russia"], "two are not")
	finish_strikes(battle)


func test_three_trucks_are_enough() -> void:
	var battle := _begin("russia", true)
	var winners := _winners(battle)
	_destroy(battle, 3)
	_convoy(battle).press()
	_pass(battle, 120.0)
	equal([_convoy(battle).arrived, _convoy(battle).lost], [3, 3])
	equal(winners, ["russia"])
	finish_strikes(battle)


func test_time_decides_when_trucks_are_still_on_the_road() -> void:
	for there in [2, 3]:
		var battle := _begin("nato", true)
		var winners := _winners(battle)
		var mission := _convoy(battle)
		for truck: Unit in mission.trucks.slice(0, there):
			truck.stand(mission.goal.position, 0.0)
		_pass(battle, TICK)
		equal(mission.arrived, there)
		mission.will = ConvoyMission.Will.HALT
		mission.left = 1.0
		_pass(battle, 0.8)
		equal(winners, [])
		_pass(battle, 0.5)
		equal(winners, ["nato" if there == 3 else "russia"], "%d have arrived" % there)
		finish_strikes(battle)


func test_trucks_that_have_arrived_are_safe() -> void:
	var battle := _begin("nato", true)
	var truck := _convoy(battle).trucks[0]
	truck.stand(_convoy(battle).goal.position, 0.0)
	_pass(battle, TICK)
	var tank := battle.spawn("t90m", truck.position + Vector3(20, 0, 0))
	truck.seen_until.russia = INF
	check(battle.pick_target(tank) != truck, "nobody shoots at them")
	battle._wound(truck, 5000.0, tank)
	check(truck.alive, "and nothing hurts them")
	finish_strikes(battle)


func test_the_convoy_waits_for_the_enemy_ahead() -> void:
	var battle := _begin("nato", true)
	var mission := _convoy(battle)
	mission.press()
	_pass(battle, 1.0)
	var lead := mission.trucks[0]
	check(not lead.held and lead.is_moving(), "it drives")
	equal(mission.state(), "drives")
	var tank := battle.spawn("t90m", Vector3(80, 0, 60))
	tank.held = true
	battle.shells = Shells.new()
	battle.shells.battle = battle
	tank._reload = [1000.0]
	_pass(battle, 1.0)
	check(battle.sees("nato", tank) and lead.held and mission.danger, "now it waits")
	equal(mission.state(), "waits")
	mission.press()
	_pass(battle, 0.6)
	check(not lead.held, "unless the player sends it through")
	equal(mission.state(), "drives")
	mission.press()
	_pass(battle, 0.6)
	check(lead.held, "or halts it")
	equal(mission.state(), "halted")
	mission.press()
	_pass(battle, 0.6)
	equal(mission.state(), "waits", "then it is careful again")
	tank.suffer(5000.0, null)
	_pass(battle, 1.0)
	check(not lead.held and not mission.danger, "and goes on when the way is clear")
	finish_strikes(battle)


func test_the_convoy_waits_before_a_flag() -> void:
	var battle := _begin("nato", true)
	var mission := _convoy(battle)
	_hand_over(battle, "ABC", "")
	for i in mission.trucks.size():
		mission.trucks[i].stand(battle.bases.nato + Vector3(0, 0, i), 0.0)
	mission.press()
	_pass(battle, 0.5)
	equal([mission.state(), mission.focus().id], ["shut", "A"])
	check(mission.trucks[0].held, "it waits for the first flag")
	mission.press()
	_pass(battle, 0.5)
	equal(mission.state(), "drives", "unless the player sends it past")
	mission.press()
	mission.press()
	_pass(battle, 0.5)
	equal(mission.state(), "shut")
	_hand_over(battle, "A", "nato")
	battle.points[0].progress = 0.5
	_pass(battle, 0.5)
	equal(mission.state(), "shut", "it is not safe yet")
	battle.points[0].progress = 1.0
	_hand_over(battle, "B", "nato")
	_hand_over(battle, "C", "russia")
	mission.trucks[0].stand(battle.points[1].position + Vector3(6, 0, 0), 0.0)
	_hand_over(battle, "A", "russia")
	equal(mission.focus().id, "C", "flags behind it do not matter")
	_pass(battle, 0.5)
	equal(mission.state(), "shut", "the goal has to be taken too")
	finish_strikes(battle)


func test_an_enemy_behind_the_convoy_does_not_stop_it() -> void:
	var battle := _begin("nato", true)
	var mission := _convoy(battle)
	mission.press()
	_pass(battle, 6.0)
	check(mission.trucks[0].position.x > -40.0, "the first truck has turned east: %s" % mission.trucks[0].position)
	for id: String in ["t90m", "ka52", "msta"]:
		var enemy := battle.spawn(id, Vector3(-80, 0, 60) if id == "t90m" else Vector3(80, 0, 60))
		enemy.seen_until.nato = INF
		enemy._reload.fill(1000.0)
		mission._look = 0.0
		mission.tick(0.01)
		check(not mission.trucks[0].held, "a %s" % id)
		battle.remove(enemy)
	finish_strikes(battle)


func test_the_convoy_leaves_the_circle_of_a_strike() -> void:
	var battle := _begin("nato", true)
	var mission := _convoy(battle)
	mission.press()
	_pass(battle, 3.0)
	mission.press()
	_pass(battle, 1.0)
	equal(mission.state(), "halted")
	var last := mission.trucks[-1]
	battle.supports._zone("russia", mission.trucks[0].position, 20.0, 5.0)
	var from := mission.trucks[0].position
	_pass(battle, 1.5)
	check(mission.trucks[0].position.distance_to(from) > 5.0, "it drives on in spite of its orders")
	battle.supports._zones.clear()
	_pass(battle, 1.0)
	check(mission.trucks[0].held, "and halts again when it is over")
	mission.press()
	_pass(battle, 0.5)
	battle.supports._zone("russia", mission.road[mini(mission.place_at(mission.trucks[0].position) + 6, mission.road.size() - 1)], 20.0, 5.0)
	_pass(battle, 0.5)
	check(mission.trucks[0].held, "it does not drive into one")
	check(is_instance_valid(last) and last.alive, "and nobody is lost")
	finish_strikes(battle)


func test_trucks_find_back_to_the_road() -> void:
	var battle := _begin("nato", true)
	var mission := _convoy(battle)
	mission.press()
	_pass(battle, 2.0)
	var truck := mission.trucks[-1]
	truck.stand(truck.position + Vector3(12, 0, -25), 0.0)
	truck.find_another_way()
	_pass(battle, 6.0)
	check(Array(mission.road).any(func(at: Vector3) -> bool: return at.distance_to(truck.position) < 6.0), "it is on the road again")
	check(truck._path[-1].distance_to(mission.road[-1]) < 1.0 or truck.delivered, "and still heads for the goal")
	finish_strikes(battle)


func test_the_flags_on_the_road_matter_one_by_one() -> void:
	var battle := _begin()
	var mission := _convoy(battle)
	_hand_over(battle, "ABC", "")
	mission.trucks[0].stand(battle.bases.nato, 0.0)
	mission.trucks = [mission.trucks[0]]
	equal(mission.focus().id, "A")
	battle.points[0].from_save({"owner": "nato", "taking": "nato", "progress": 1.0})
	equal(mission.focus().id, "B")
	battle.points[1].from_save({"owner": "russia", "taking": "russia", "progress": 1.0})
	equal(mission.focus().id, "B", "also when the enemy has it")
	for point in battle.points:
		point.from_save({"owner": "nato", "taking": "nato", "progress": 1.0})
	equal(mission.focus().id, "C", "and in the end the goal")
	finish(battle)


func test_a_convoy_goes_on_where_it_stopped() -> void:
	var battle := _begin("nato", true)
	var mission := _convoy(battle)
	mission.strength = 1.3
	mission.press()
	_destroy(battle, 1)
	_pass(battle, 1.0)
	mission.trucks[0].stand(mission.goal.position, 0.0)
	_pass(battle, 0.5)
	mission.press()
	_pass(battle, 0.5)
	equal([mission.arrived, mission.lost, mission.trucks.size()], [1, 1, 4])
	var safe: Unit = battle.units.filter(func(unit: Unit) -> bool: return unit.delivered)[0]
	safe.stand(mission.goal.position + Vector3(0, 0, ConvoyMission.ARRIVED + 15.0), 0.0)
	var numbers := {}
	for i in battle.units.size():
		numbers[battle.units[i]] = i
	var saved: Dictionary = bytes_to_var(var_to_bytes({"units": battle.units.map(func(unit: Unit) -> Dictionary: return unit.to_save(numbers)), "mission": mission.to_save()}))
	var other := make_battle_with_strikes()
	other.bases.russia = EAST
	for unit in other.units.duplicate():
		other.remove(unit)
	for i in 3:
		other.points[i].id = "ABC"[i]
	_hand_over(other, "ABC", "nato")
	for entry: Dictionary in saved.units:
		other.spawn(entry.id, entry.at, entry.heading).from_save(entry)
	for i in other.units.size():
		other.units[i].resume_orders(saved.units[i].tasks, other.units)
	other.mission = Mission.from_save(other, saved.mission)
	var again := _convoy(other)
	equal([again.arrived, again.lost, again.trucks.size(), again.state(), again.strength], [1, 1, 4, "halted", 1.3])
	equal(again.road, mission.road)
	near(again.left, mission.left, 0.001)
	equal(other.units.filter(func(unit: Unit) -> bool: return unit.delivered).size(), 1, "the one that has arrived is still safe, wherever it was pushed")
	again.press()
	var winners := _winners(other)
	_pass(other, 100.0)
	equal(winners, ["nato"])
	equal(again.arrived, 5)
	finish_strikes(battle)
	finish_strikes(other)


func test_waves_and_tickets() -> void:
	var battle := _begin()
	battle.mission.strength = 0.5
	var before: float = battle.sides.russia.supply
	battle.sides.nato.tickets = 0.0
	var wave := ConvoyMission.WAVES[0]
	battle.mission.will = ConvoyMission.Will.HALT
	battle.mission._count_down(wave.time - 1.0)
	equal(battle.sides.russia.supply, before)
	battle.mission._count_down(2.0)
	equal(battle.sides.russia.supply, before + wave.supply * 0.5)
	battle.sides.russia.income_factor = 1.6
	before = battle.sides.russia.supply
	battle.mission._reinforce(100.0)
	equal(battle.sides.russia.supply, before + 50.0, "a strong commander gets no more than others")
	battle.sides.russia.income_factor = 0.75
	battle.mission._reinforce(100.0)
	near(battle.sides.russia.supply, before + 87.5, 0.01, "but a weak one gets less")
	battle._tick_points(0.01)
	check(not battle.over, "tickets do not count")
	finish(battle)


func test_nobody_digs_in_on_the_road_of_the_convoy() -> void:
	var battle := _begin()
	battle.sides.nato.supply = 1000.0
	var road := _convoy(battle).road
	var middle := road[road.size() / 2]
	for id: String in ["gun_nato", "nest_nato", "sandbags_nato", "traps_nato"]:
		equal(battle.deployment.obstacle(id, battle.points[1].position, 0.0, [], battle.points[1]), "The convoy needs this road", id)
	equal(battle.deployment.obstacle("gun_nato", battle.points[1].position + Vector3(0, 0, -20), 0.0, [], battle.points[1]), "", "beside it there is room")
	equal(battle.deployment.obstacle("m1a2", battle.points[1].position, 0.0, [], battle.points[1]), "", "vehicles make way")
	check(battle.mission.blocks(UnitCatalog.UNITS.gun_nato, middle + Vector3(0, 0, 1)), "a step aside is not enough")
	battle.mission = null
	equal(battle.deployment.obstacle("gun_nato", battle.points[1].position, 0.0, [], battle.points[1]), "", "in other battles the road is free for all")
	finish(battle)


## Both kinds of commander, one after the other.
func _commanders(battle: Battle, side: String) -> Array[Commander]:
	return [Commander.new(battle, side, 1), Ace.new(battle, side)]


func test_commanders_escort_their_convoy() -> void:
	for kind in 2:
		var battle := _begin()
		var mission := _convoy(battle)
		_hand_over(battle, "ABC", "")
		_hand_over(battle, "A", "nato")
		mission.leaves = 0.0
		mission.trucks = [battle.spawn("truck_nato", mission.road[1], 0.0)]
		var tanks: Array[Unit] = []
		for i in 5:
			tanks.append(battle.spawn("m1a2", battle.bases.nato + Vector3(i * 6.0, 0, -10), 0.0))
		var gun := battle.spawn("pzh2000", battle.bases.nato, 0.0)
		_commanders(battle, "nato")[kind]._command()
		var ahead := mission.road[mini(1 + Commander.VANGUARD, mission.road.size() - 1)]
		var escorts := tanks.filter(func(tank: Unit) -> bool: return tank.is_moving() and tank.goal.distance_to(ahead) < 6.0 * Commander.ESCORTS * 3)
		check(escorts.size() >= Commander.ESCORTS, "commander %d sends %d" % [kind, escorts.size()])
		check(tanks.slice(0, Commander.ESCORTS).all(func(tank: Unit) -> bool: return tank in escorts), "those next to it")
		check(not gun.is_moving() or gun.goal.distance_to(ahead) > 1.0, "but no howitzer")
		finish(battle)


func test_commanders_hunt_the_trucks_of_the_enemy() -> void:
	for kind in 2:
		var battle := _begin()
		var mission := _convoy(battle)
		mission.leaves = 0.0
		var truck := battle.spawn("truck_nato", Vector3(20, 0, 0), 0.0)
		mission.trucks = [truck]
		var tank := battle.spawn("t90m", Vector3(60, 0, -40), 0.0)
		var commander := _commanders(battle, "russia")[kind]
		check(not commander._minds_the_convoy(tank), "it does not know about trucks that nobody sees")
		truck.seen_until.russia = Battle.FOR_GOOD
		check(commander._minds_the_convoy(tank), "commander %d" % kind)
		near(tank.goal.distance_to(truck.position), 0.0, 8.0, "way to the truck")
		mission.trucks.clear()
		tank.command_stop()
		check(not commander._minds_the_convoy(tank), "those that have arrived are safe")
		finish(battle)


func test_trucks_are_not_in_the_report_of_what_was_bought() -> void:
	var battle := _begin("nato", true)
	_destroy(battle, 2)
	_pass(battle, 0.5)
	equal(_convoy(battle).lost, 2)
	equal(battle.sides.nato.ledger.of("truck_nato"), Ledger.NOTHING)
	equal([battle.sides.nato.losses, battle.sides.russia.kills], [2, 2], "but they are lost vehicles")
	finish_strikes(battle)


func test_auto_sets_up_an_attack_for_the_convoy() -> void:
	for id: String in ["leer", "wismar"]:
		for side: String in ["nato", "russia"]:
			var battle := make_battle_at(id)
			for i in battle.points.size():
				battle.points[i].id = battle.data.meta.objectives[i].id
			battle.sides[side].supply = Deployment.BUDGET
			battle.mission = ConvoyMission.at_place(battle, id, side)
			equal(battle.sides[side].supply, Deployment.BUDGET + ConvoyMission.HEAD_START)
			battle.deployment.auto(side)
			check(battle.count(side) >= 5, "%s sets up %d vehicles in %s" % [side, battle.count(side), id])
			equal(battle.deployment.defences(side), 0, "nobody digs in")
			finish(battle)


func test_nobody_wastes_a_strike_on_trucks_that_have_arrived() -> void:
	for kind in 2:
		var battle := _begin("nato", true)
		var mission := _convoy(battle)
		for truck: Unit in mission.trucks.slice(0, 5):
			truck.stand(mission.goal.position, 0.0)
		_pass(battle, 15.0)
		equal(mission.arrived, 5)
		battle.bases.russia = Vector3(400, 0, 0)
		var tank := battle.spawn("m1a2", mission.goal.position + Vector3(0, 0, 12), 0.0)
		var trucks := battle.units.filter(func(unit: Unit) -> bool: return unit.delivered)
		for unit in battle.units:
			unit.seen_until.russia = Battle.FOR_GOOD if unit.delivered or unit == tank else 0.0
		battle.sides.russia.supply = 5000.0
		var commander := _commanders(battle, "russia")[kind]
		commander._support()
		equal(battle.supports._zones.size(), 0, "commander %d calls no strike" % kind)
		equal(commander._missile_target(), null, "and no missile")
		equal(commander._threat(mission.goal.position), 1, "and is only afraid of the tank next to them")
		for truck: Unit in trucks:
			truck.delivered = false
		equal(commander._threat(mission.goal.position), 6, "unlike others")
		check(commander._missile_target() != null, "which are worth a missile")
		commander._support()
		check(battle.supports._zones.size() > 0, "and a strike")
		finish_strikes(battle)


func test_the_button_does_nothing_before_the_trucks_are_there() -> void:
	var battle := make_battle_with_strikes()
	battle.bases.russia = EAST
	for i in 3:
		battle.points[i].id = "ABC"[i]
	battle.mission = ConvoyMission.new(battle, "nato", "ABC")
	_hand_over(battle, "ABC", "nato")
	battle.mission.press()
	battle.mission.start()
	equal(_convoy(battle).state(), "gathers", "the convoy still waits")
	battle.mission.press()
	_pass(battle, 2.0)
	check(_convoy(battle).trucks[0].is_moving(), "and sets off when it is told to")
	finish_strikes(battle)
