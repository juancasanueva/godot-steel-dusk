extends TestCase


func test_every_unit_has_a_complete_definition_and_a_counterpart() -> void:
	var roles := {"nato": [], "russia": []}
	for id: String in UnitCatalog.UNITS:
		var unit: Dictionary = UnitCatalog.UNITS[id]
		roles[unit.faction].append(unit.role)
		for key: String in ["name", "cost", "health", "armour", "speed", "turn", "vision", "weapons"]:
			check(unit.has(key), "%s lacks %s" % [id, key])
	roles.nato.sort()
	roles.russia.sort()
	equal(roles.nato, roles.russia, "roles of both sides")


func test_hits_are_sorted_into_front_side_and_rear() -> void:
	var forward := Vector3.FORWARD
	equal(Ballistics.facing(forward, Vector3.BACK), Ballistics.Facing.FRONT)
	equal(Ballistics.facing(forward, Vector3.FORWARD), Ballistics.Facing.REAR)
	equal(Ballistics.facing(forward, Vector3.RIGHT), Ballistics.Facing.SIDE)


func test_damage_depends_on_penetration_against_armour() -> void:
	equal(Ballistics.damage(100.0, 300.0, 700.0), 0.0, "far too weak bounces")
	near(Ballistics.damage(100.0, 700.0, 700.0), 100.0, 0.01, "matching penetration")
	near(Ballistics.damage(100.0, 2000.0, 100.0), 125.0, 0.01, "overmatch is capped")
	var partial := Ballistics.damage(100.0, 560.0, 700.0)
	check(partial > 20.0 and partial < 100.0, "partial penetration was %s" % partial)


func test_flanking_beats_a_frontal_duel_for_equal_tanks() -> void:
	var gun: Dictionary = UnitCatalog.UNITS.leopard2a7.weapons[0]
	var armour: Dictionary = UnitCatalog.UNITS.t90m.armour
	var front := Ballistics.damage(gun.damage, gun.penetration, armour.front)
	var side := Ballistics.damage(gun.damage, gun.penetration, armour.side)
	check(side > front * 1.3, "side %s against front %s" % [side, front])


func test_main_guns_cannot_be_shrugged_off_by_their_counterpart() -> void:
	for pair: Array in [["leopard2a7", "t90m"], ["t90m", "leopard2a7"], ["m1a2", "t14"], ["t14", "m1a2"]]:
		var gun: Dictionary = UnitCatalog.UNITS[pair[0]].weapons[0]
		var hit := Ballistics.damage(gun.damage, gun.penetration, UnitCatalog.UNITS[pair[1]].armour.front)
		check(hit > 0.25 * gun.damage, "%s against %s front did %s" % [pair[0], pair[1], hit])


func test_penetration_drops_with_distance() -> void:
	near(Ballistics.penetration_at(800.0, 0.0, 300.0), 800.0)
	near(Ballistics.penetration_at(800.0, 300.0, 300.0), 680.0)


func test_splash_fades_to_the_edge() -> void:
	near(Ballistics.splash(100.0, 0.0, 10.0), 100.0)
	check(Ballistics.splash(100.0, 5.0, 10.0) < 100.0, "half way is weaker")
	equal(Ballistics.splash(100.0, 10.0, 10.0), 0.0)


func test_capture_moves_through_neutral() -> void:
	var point := CapturePoint.new()
	point.owner = "russia"
	point.progress = 1.0
	var changes: Array[String] = []
	for i in 400:
		var change := point.advance({"nato": 1, "russia": 0}, 0.1)
		if change != "":
			changes.append(change)
	equal(changes, ["neutral", "nato"] as Array[String], "ownership changes")
	equal(point.owner, "nato")


func test_contested_point_does_not_move() -> void:
	var point := CapturePoint.new()
	point.advance({"nato": 2, "russia": 1}, 1.0)
	equal(point.progress, 0.0)
	check(point.contested, "both sides present")


func test_more_units_capture_faster_up_to_a_limit() -> void:
	var one := CapturePoint.new()
	var three := CapturePoint.new()
	var nine := CapturePoint.new()
	one.advance({"nato": 1, "russia": 0}, 1.0)
	three.advance({"nato": 3, "russia": 0}, 1.0)
	nine.advance({"nato": 9, "russia": 0}, 1.0)
	check(three.progress > one.progress, "three are faster than one")
	near(nine.progress, three.progress, 0.0001, "limit")


func test_income_grows_with_points_and_spending_needs_funds() -> void:
	var side := SideState.new("nato")
	side.supply = 0.0
	side.earn(0, 1.0)
	var poor := side.supply
	side.supply = 0.0
	side.earn(3, 1.0)
	check(side.supply > poor, "points raise income")
	side.supply = 100.0
	check(not side.spend(101.0), "cannot overspend")
	check(side.spend(100.0), "can spend everything")
	equal(side.supply, 0.0)


func test_side_with_fewer_points_bleeds_tickets() -> void:
	var nato := SideState.new("nato")
	var russia := SideState.new("russia")
	SideState.bleed(nato, russia, 3, 1, 10.0)
	equal(nato.tickets, SideState.START_TICKETS)
	near(russia.tickets, SideState.START_TICKETS - 2 * SideState.BLEED * 10.0)
	SideState.bleed(nato, russia, 2, 2, 10.0)
	equal(nato.tickets, SideState.START_TICKETS, "even split does not bleed")


func test_even_with_every_flag_a_battle_takes_a_while() -> void:
	var nato := SideState.new("nato")
	var russia := SideState.new("russia")
	SideState.bleed(nato, russia, 5, 0, 360.0)
	check(russia.tickets > 0.0, "tickets last for six minutes against all five flags")


func test_losing_a_unit_costs_tickets_in_proportion() -> void:
	var side := SideState.new("nato")
	side.lose_unit(200.0)
	near(side.tickets, SideState.START_TICKETS - 200.0 * SideState.TICKETS_PER_COST)


func test_veterancy_ranks() -> void:
	equal(Ballistics.rank_for(0.0), 0)
	equal(Ballistics.rank_for(250.0), 1)
	equal(Ballistics.rank_for(100000.0), 3)
