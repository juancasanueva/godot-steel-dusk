extends BattleCase
## Setting up before a battle: the line, the budget, placing and the plans of the enemy.

func test_both_sides_have_the_same_defences() -> void:
	equal(UnitCatalog.defences("nato").size(), 4, "defences")
	for i in 4:
		var ours: Dictionary = UnitCatalog.UNITS[UnitCatalog.defences("nato")[i]]
		var theirs: Dictionary = UnitCatalog.UNITS[UnitCatalog.defences("russia")[i]].duplicate()
		equal(theirs.faction, "russia", "side of " + theirs.name)
		theirs.faction = "nato"
		equal(theirs, ours, ours.name)
		check(ours.fixed and ours.speed == 0.0, ours.name + " stays where it is")
	for side: String in ["nato", "russia"]:
		check(UnitCatalog.roster(side).all(func(id: String) -> bool: return not UnitCatalog.UNITS[id].get("fixed", false)), "defences are no reinforcements")


func test_the_line_runs_a_fifth_of_the_way_ahead() -> void:
	var battle := make_battle()
	var setup := battle.deployment
	near(setup.reach("nato"), 0.2, 0.001, "an attacker's line")
	check(setup.owns("nato", Vector3(-50, 0, -70)), "behind the line")
	check(not setup.owns("nato", Vector3(-46, 0, -70)), "beyond the line")
	check(setup.owns("russia", Vector3(50, 0, 20)) and not setup.owns("russia", Vector3(46, 0, 20)), "the other side is a mirror image")
	check(not setup.owns("nato", Vector3(-95, 0, 0)), "the edge of the map")
	finish(battle)


func test_a_defender_sets_up_beyond_the_points_it_holds() -> void:
	var battle := make_battle()
	battle.points[2].owner = "russia"
	near(battle.deployment.reach("russia"), 0.225, 0.001, "just past the point")
	battle.points[1].owner = "russia"
	near(battle.deployment.reach("russia"), 0.6, 0.001, "also past a point in the middle")
	battle.points[0].owner = "russia"
	near(battle.deployment.reach("russia"), 0.6, 0.001, "but no closer to the attacker")
	near(battle.deployment.reach("nato"), 0.2, 0.001, "the attacker's line stays")
	finish(battle)


func test_the_player_first_sees_where_to_set_up() -> void:
	var battle := make_battle()
	var view := battle.deployment.front("russia")
	check(battle.deployment.owns("russia", view) and view.distance_to(EAST) > 10.0, "an attacker looks ahead of the headquarters: %s" % view)
	battle.points[2].owner = "russia"
	battle.points[1].owner = "russia"
	equal(battle.deployment.front("russia"), battle.points[1].position, "a defender sees the point nearest to the enemy")
	finish(battle)


func test_veterans_take_the_place_of_ordinary_vehicles() -> void:
	equal(Deployment.budget("nato", []), Deployment.BUDGET, "without veterans")
	equal(Deployment.budget("russia", []), Deployment.BUDGET, "for either side")
	var old := [{"id": "leopard2a7", "rank": 2, "dealt": 800.0}, {"id": "m1a2", "rank": 1, "dealt": 300.0}]
	equal(Deployment.budget("nato", old), Deployment.BUDGET - UnitCatalog.UNITS.leopard2a7.cost - UnitCatalog.UNITS.fennek.cost, "the same type first, else the cheapest")
	var plan: Array[String] = ["leopard2a7", "leopard2a7", "bradley", "fennek"]
	equal(Deployment.without(plan, old), ["leopard2a7", "bradley"] as Array[String], "vehicles still to buy")
	equal(plan.size(), 4, "the plan itself stays")


func test_placing_costs_supply_and_taking_back_returns_it() -> void:
	var battle := make_battle()
	var side: SideState = battle.sides.nato
	side.supply = 500.0
	var tank := battle.deployment.place("leopard2a7", Vector3(-70, 0, 0))
	check(tank != null and battle.units.has(tank), "the tank is there")
	equal(side.supply, 220.0, "supply after buying")
	equal(battle.deployment.problem("leopard2a7", Vector3(-70, 0, 30)), "Not enough supply", "a second one")
	check(battle.deployment.take_back(tank) and battle.units.is_empty(), "taken back")
	equal(side.supply, 500.0, "supply after taking back")
	var veteran := battle.spawn("m1a2", Vector3(-70, 0, 0))
	veteran.rank = 2
	check(not battle.deployment.take_back(veteran) and battle.units.size() == 1, "veterans always come along")
	finish(battle)


func test_only_free_ground_behind_the_line_will_do() -> void:
	var battle := make_battle()
	battle.sides.nato.supply = 2000.0
	var setup := battle.deployment
	equal(setup.problem("leopard2a7", Vector3(-70, 0, 0)), "", "free ground")
	equal(setup.problem("leopard2a7", Vector3(-20, 0, 0)), "Stay on your side of the line", "beyond the line")
	equal(setup.problem("leopard2a7", Vector3(-64.5, 0, -30)), "There is no room here", "inside a wall")
	equal(setup.problem("ah64", Vector3(-64.5, 0, -30)), "", "helicopters hover above it")
	equal(setup.problem("leopard2a7", Vector3(-60, 0, 60)), "Control points have to be taken in battle", "on a point nobody holds")
	battle.points[0].owner = "nato"
	equal(setup.problem("leopard2a7", Vector3(-60, 0, 60)), "", "on a point of our own")
	setup.place("leopard2a7", Vector3(-70, 0, 0))
	equal(setup.problem("leopard2a7", Vector3(-68, 0, 0)), "There is no room here", "where another one stands")
	var beside := setup.fit("leopard2a7", Vector3(-68, 0, 0))
	check(beside != Vector3.INF and beside.distance_to(Vector3(-70, 0, 0)) > 5.0, "but there is room beside it: %s" % beside)
	equal(setup.fit("leopard2a7", Vector3(0, 0, 0)), Vector3.INF, "far beyond the line there is none")
	finish(battle)


func test_the_number_of_defences_is_limited() -> void:
	var battle := make_battle()
	battle.sides.nato.supply = 2000.0
	for i in Deployment.MOST_DEFENCES:
		battle.spawn("traps_nato", Vector3(-90 + i, 0, -90))
	equal(battle.count("nato"), 0, "defences are not vehicles")
	equal(battle.deployment.problem("traps_nato", Vector3(-70, 0, 0)), "No more defences fit in", "one more")
	equal(battle.deployment.problem("leopard2a7", Vector3(-70, 0, 0)), "", "a tank")
	finish(battle)


func test_a_plan_can_be_moved_turned_cleared_and_repeated() -> void:
	var battle := make_battle()
	battle.sides.nato.supply = 1000.0
	var setup := battle.deployment
	var tank := setup.place("leopard2a7", Vector3(-70, 0, 0))
	var gun := setup.place("gun_nato", Vector3(-60, 0, -10))
	check(setup.shift([tank] as Array[Unit], Vector3(-70, 0, 20)) and tank.position.distance_to(Vector3(-70, 0, 20)) < 0.1, "moved")
	check(not setup.shift([tank] as Array[Unit], Vector3(40, 0, 20)) and tank.position.distance_to(Vector3(-70, 0, 20)) < 0.1, "but not across the line")
	var before := gun.heading
	setup.turn(gun, PI / 4)
	near(absf(angle_difference(before, gun.heading)), PI / 4, 0.001, "turned")
	var plan := setup.plan("nato")
	var spent: float = battle.sides.nato.supply
	setup.clear("nato")
	check(battle.units.is_empty() and battle.sides.nato.supply == 1000.0, "cleared")
	setup.repeat("nato", plan)
	equal(setup.plan("nato"), plan, "the same plan again")
	equal(battle.sides.nato.supply, spent, "for the same price")
	finish(battle)


func test_things_step_aside_when_there_is_no_room_to_turn() -> void:
	var battle := make_battle()
	battle.sides.nato.supply = 1000.0
	var setup := battle.deployment
	var spot := setup.fit("sandbags_nato", Vector3(-62, 0, -30))  # right beside a wall
	var bags := setup.place("sandbags_nato", spot)
	var tank := setup.place("leopard2a7", Vector3(-70, 0, 0))
	setup.place("leopard2a7", setup.fit("leopard2a7", Vector3(-70, 0, 4)))  # right beside the first one
	for unit: Unit in [bags, tank]:
		var alone: Array[Unit] = [unit]
		var from := unit.position
		var heading := unit.heading
		check(range(8).any(func(i: int) -> bool: return setup.obstacle(unit.id, from, heading + PI / 4 * i, alone) != ""), "%s cannot turn on the spot" % unit.id)
		for i in range(1, 9):
			setup.turn(unit, PI / 4)
			near(angle_difference(unit.heading, heading + PI / 4 * i), 0.0, 0.001, "heading of %s after step %d" % [unit.id, i])
			equal(setup.obstacle(unit.id, unit.position, unit.heading, alone), "", "%s has room after step %d" % [unit.id, i])
		check(unit.position.distance_to(from) < 10.0, "%s stays close: %.1f m" % [unit.id, unit.position.distance_to(from)])
	finish(battle)


func test_the_enemy_sets_up_within_its_means_and_behind_its_line() -> void:
	for defending: bool in [false, true]:
		for n in 6:
			seed(n)
			var battle := make_battle()
			for side: String in ["nato", "russia"]:
				battle.sides[side].supply = Deployment.BUDGET
			if defending:
				battle.points[2].owner = "russia"
			battle.deployment.auto("russia")
			var defences := battle.units.filter(func(u: Unit) -> bool: return u.fixed)
			check(battle.count("russia") >= 3, "vehicles: %d" % battle.count("russia"))
			equal(defences.size() > 0, defending, "defences of a side that %s" % ("defends" if defending else "attacks"))
			check(battle.sides.russia.supply >= 0.0, "supply left: %s" % battle.sides.russia.supply)
			check(battle.units.all(func(u: Unit) -> bool: return u.faction == "russia" and battle.deployment.owns("russia", u.position)), "everything is behind the line")
			finish(battle)


func test_a_defender_digs_in_on_every_map() -> void:
	for id in MapFile.list_ids():
		var battle := make_battle_at(id)
		for side: String in ["nato", "russia"]:
			battle.sides[side].supply = Deployment.BUDGET
			var near_first := battle.points.duplicate()
			near_first.sort_custom(func(a: CapturePoint, b: CapturePoint) -> bool:
				return a.position.distance_squared_to(battle.bases[side]) < b.position.distance_squared_to(battle.bases[side]))
			for point: CapturePoint in near_first.slice(0, Battle.DUG_IN):
				point.owner = side
				check(battle.deployment.owns(side, point.position), "%s: %s sets up around the points it holds" % [id, side])
			battle.deployment.auto(side)
			var guns := battle.units.filter(func(u: Unit) -> bool: return u.fixed and not u.inert)
			var traps := battle.units.filter(func(u: Unit) -> bool: return u.inert)
			check(guns.size() >= 3 and traps.size() == 2, "%s: %s has %d guns and %d rows of traps" % [id, side, guns.size(), traps.size()])
			for i in near_first.slice(0, Battle.DUG_IN).size():
				var road := battle.navigator.find_path(battle.bases[UnitCatalog.opponent(side)], near_first[i].position)
				check(traps.any(func(u: Unit) -> bool: return u.position.distance_to(near_first[i].position) < 110.0), "%s: %s has traps in front of its point %d" % [id, side, i])
				check(guns.any(func(u: Unit) -> bool: return _covers(battle, u, road)), "%s: a gun of %s covers the road to its point %d" % [id, side, i])
			battle.deployment.clear(side)
			for point in battle.points:
				point.owner = ""
		finish(battle)


## Roads wind: behind a line at the same distance, one side could be twice as far along its road as the other.
func test_attackers_start_equally_far_along_their_roads() -> void:
	for id in MapFile.list_ids():
		var battle := make_battle_at(id)
		for side: String in ["nato", "russia"]:
			seed(3)
			battle.sides[side].supply = Deployment.BUDGET
			battle.deployment.auto(side)
			for unit in battle.units.filter(func(u: Unit) -> bool: return u.faction == side):
				var path := battle.navigator.find_path(battle.bases[side], unit.position)
				var road := 0.0
				for i in range(1, path.size()):
					road += path[i - 1].distance_to(path[i])
				check(road < Deployment.HEAD_START + 20.0, "%s: %s starts %d m ahead" % [id, unit.id, road])
		finish(battle)


## Whether a gun can hit something on the last part of a road.
func _covers(battle: Battle, gun: Unit, road: PackedVector3Array) -> bool:
	for i in range(1, road.size()):
		for part in 10:
			var at := road[i - 1].lerp(road[i], part / 10.0)
			if at.distance_to(road[-1]) > 25.0 and at.distance_to(gun.position) < gun.def.weapons[0].range and battle.in_view(gun.position + Vector3.UP * 3.0, at + Vector3.UP * 2.5):
				return true
	return false
