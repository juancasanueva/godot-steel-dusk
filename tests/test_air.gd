extends TestCase
## Helicopters, SAMs and what may shoot at what.


## 192 m square. Building 1 is a 20 m block, building 2 a 150 m tower, both in the way from west to east.
func world() -> MapData:
	var size := 64
	var costs := PackedByteArray()
	costs.resize(size * size)
	costs.fill(12)
	var ids := PackedByteArray()
	ids.resize(size * size * 2)
	for spec: Array in [[1, Rect2i(14, 26, 6, 12)], [2, Rect2i(34, 28, 8, 8)]]:
		for y in range(spec[1].position.y, spec[1].end.y):
			for x in range(spec[1].position.x, spec[1].end.x):
				costs[y * size + x] = 0
				ids.encode_u16((y * size + x) * 2, spec[0])
	var heights := PackedFloat32Array()
	heights.resize(25 * 25)
	var data := MapData.new()
	data.setup({"half": 96.0, "play": 96.0, "nav_size": size, "nav_cell": 3.0, "height_step": 8.0}, heights, costs, ids,
		PackedFloat32Array([0, 0, 0, 0, 0, 0, -45, 0, 0, 20, 18, 600, 18, 0, 0, 150, 14, 500]))
	return data


func weapon_kinds(id: String, airborne: bool) -> Array:
	return UnitCatalog.UNITS[id].weapons.filter(func(w: Dictionary) -> bool: return UnitCatalog.can_target(w, airborne)) \
		.map(func(w: Dictionary) -> String: return w.kind)


func test_each_side_has_one_attack_helicopter_and_one_mobile_sam() -> void:
	for side: String in ["nato", "russia"]:
		var roles := UnitCatalog.roster(side).map(func(id: String) -> String: return UnitCatalog.UNITS[id].role)
		equal(roles.count("helicopter"), 1, side + " helicopters")
		equal(roles.count("sam"), 1, side + " SAMs")
	check(UnitCatalog.UNITS.ah64.get("air", false) and UnitCatalog.UNITS.ka52.get("air", false), "both helicopters fly")


func test_tank_guns_and_howitzers_cannot_hit_aircraft() -> void:
	for id: String in ["leopard2a7", "t90m", "m1a2", "t14", "pzh2000", "msta"]:
		equal(weapon_kinds(id, true), [], id + " against air")


func test_autocannons_defend_against_helicopters() -> void:
	equal(weapon_kinds("bradley", true), ["autocannon"])
	equal(weapon_kinds("bmp3", true), ["autocannon"])


func test_sam_missiles_only_engage_aircraft_and_outrange_helicopters() -> void:
	for pair: Array in [["iris_t", "ka52"], ["pantsir", "ah64"]]:
		var sam: Dictionary = UnitCatalog.UNITS[pair[0]].weapons[0]
		equal(sam.kind, "sam")
		check(UnitCatalog.can_target(sam, true) and not UnitCatalog.can_target(sam, false), pair[0] + " is air only")
		for weapon: Dictionary in UnitCatalog.UNITS[pair[1]].weapons:
			check(sam.range > weapon.range, "%s outranges %s" % pair)


func test_two_sam_hits_bring_down_a_helicopter() -> void:
	for pair: Array in [["iris_t", "ka52"], ["pantsir", "ah64"]]:
		var sam: Dictionary = UnitCatalog.UNITS[pair[0]].weapons[0]
		var victim: Dictionary = UnitCatalog.UNITS[pair[1]]
		var hit := Ballistics.damage(sam.damage, sam.penetration, victim.armour.side)
		check(hit * 2.0 >= victim.health, "%s does %s of %s" % [pair[0], hit, victim.health])


func test_strikes_spare_the_enemy_headquarters() -> void:
	var base := Vector3(600, 12, -40)
	for id: String in ["barrage", "airstrike"]:
		check(Supports.out_of_bounds(id, base + Vector3(0, 30, 90), base), id + " next to the headquarters")
		check(not Supports.out_of_bounds(id, base + Vector3(-150, 0, 0), base), id + " on the way to it")
	check(not Supports.out_of_bounds("drone", base, base), "a drone may look")


func test_helicopter_reaches_its_goal_without_touching_a_building() -> void:
	var data := world()
	for goal: Vector3 in [Vector3(85, 0, 0), Vector3(85, 0, 3), Vector3(60, 0, -60)]:
		var flight := Flight.new(data, Vector3(-85, 0, 0), -PI / 2)
		flight.goal = goal
		var arrived := false
		for i in 1200:
			flight.tick(0.05, 30.0, {})
			var id := data.building_at(flight.position)
			if id > 0:
				check(flight.position.y > data.building_value(id, MapData.Building.TOP) + 2.0, "inside building %d at %s" % [id, flight.position])
			if not flight.travelling():
				arrived = true
				break
		check(arrived, "arrives at %s, stopped at %s" % [goal, flight.position])
		check(Vector2(flight.position.x - goal.x, flight.position.z - goal.z).length() < 8.0, "close to %s: %s" % [goal, flight.position])


func test_helicopter_goes_round_a_skyscraper_and_over_a_block() -> void:
	var data := world()
	var flight := Flight.new(data, Vector3(-85, 0, 0), -PI / 2)
	flight.goal = Vector3(85, 0, 0)
	var top := 0.0
	var crossed_block := false
	for i in 1200:
		flight.tick(0.05, 30.0, {})
		top = maxf(top, flight.position.y)
		crossed_block = crossed_block or data.building_at(flight.position) == 1
	check(top < 90.0, "never climbs over the tower: %s" % top)
	check(crossed_block, "flies straight over the low block")


func test_helicopter_can_fly_over_a_collapsed_tower() -> void:
	var data := world()
	var flight := Flight.new(data, Vector3(-30, 0, 0), -PI / 2)
	flight.goal = Vector3(85, 0, 0)
	var crossed := false
	for i in 600:
		flight.tick(0.05, 30.0, {2: true})
		crossed = crossed or data.building_at(flight.position) == 2
	check(crossed, "rubble is no obstacle")


func test_helicopter_stays_inside_the_battlefield() -> void:
	var data := world()
	var flight := Flight.new(data, Vector3(0, 0, 60), 0.0)
	flight.goal = Vector3(500, 0, 60)
	for i in 600:
		flight.tick(0.05, 30.0, {})
		check(absf(flight.position.x) <= 96.0, "left the map: %s" % flight.position)


func test_queued_attack_on_a_destroyed_target_is_skipped() -> void:
	for wreck_is_gone: bool in [false, true]:
		var helicopter := Unit.new()
		helicopter.airborne = true
		helicopter.flight = Flight.new(world(), Vector3(0, 0, 60), 0.0)
		var enemy := Unit.new()
		enemy.alive = false
		helicopter.order = Unit.Order.MOVE
		helicopter.queue = [{"order": Unit.Order.ATTACK, "goal": Vector3.ZERO, "focus": enemy},
			{"order": Unit.Order.MOVE, "goal": Vector3(30, 0, 60), "focus": null}]
		if wreck_is_gone:
			enemy.free()
		helicopter._finish()
		equal(helicopter.order, Unit.Order.MOVE, "order after a target that is %s" % ("gone" if wreck_is_gone else "a wreck"))
		equal(helicopter.flight.goal, Vector3(30, 0, 60), "goal")
		equal(helicopter.queue.size(), 0, "orders left")
		helicopter.free()
		if is_instance_valid(enemy):
			enemy.free()


func test_helicopter_sent_beyond_the_edge_arrives_at_the_edge() -> void:
	var flight := Flight.new(world(), Vector3(0, 0, 60), 0.0)
	flight.goal = Vector3(500, 0, 60)
	for i in 600:
		flight.tick(0.05, 26.0, {})
	check(not flight.travelling(), "arrived, now at %s" % flight.position)


func test_vehicles_engage_with_the_weapon_that_reaches() -> void:
	for pair: Array in [["bradley", "t90m"], ["bmp3", "leopard2a7"]]:
		var shooter := Unit.new()
		shooter.def = UnitCatalog.UNITS[pair[0]]
		var enemy := Unit.new()
		enemy.def = UnitCatalog.UNITS[pair[1]]
		for spec: Array in [[100.0, "autocannon"], [220.0, "missile"], [900.0, "missile"]]:
			enemy.position = Vector3(spec[0], 0, 0)
			equal(shooter.weapon_for(enemy).kind, spec[1], "%s at %d m" % [pair[0], spec[0]])
		shooter.free()
		enemy.free()


func test_howitzer_backs_away_from_a_target_that_is_too_close() -> void:
	var howitzer := Unit.new()
	howitzer.def = UnitCatalog.UNITS.pzh2000
	var enemy := Unit.new()
	enemy.def = UnitCatalog.UNITS.t90m
	enemy.position = Vector3(40, 0, 0)
	var post := howitzer.post_against(enemy)
	check(post.x < 0.0 and post.distance_to(enemy.position) > howitzer.def.weapons[0].minimum, "backs away to %s" % post)
	enemy.position = Vector3(700, 0, 0)
	equal(howitzer.post_against(enemy), enemy.position, "too far: drives closer")
	howitzer.free()
	enemy.free()


func test_a_hill_blocks_the_line_of_fire() -> void:
	var data := world()
	var from := Vector3(-90, 3, 90)
	var to := Vector3(90, 3, 90)
	check(not data.hill_between(from, to), "open over flat ground")
	for row in 25:
		data._heights[row * 25 + 12] = 14.0
	check(data.hill_between(from, to), "blocked by a ridge")
	check(not data.hill_between(from + Vector3.UP * 20, to + Vector3.UP * 20), "open above it")


func test_a_ridge_between_two_tanks_blocks_the_shot() -> void:
	var battle := Battle.new()
	battle.data = world()
	battle.world = MapWorld.new()
	battle.world.damage = BuildingDamage.new(battle.data)
	var tanks: Array[Unit] = []
	for spec: Array in [["leopard2a7", -80.0], ["t90m", 80.0]]:
		var tank := Unit.new()
		tank.def = UnitCatalog.UNITS[spec[0]]
		tank.position = Vector3(spec[1], 0, 90)
		tanks.append(tank)
	check(battle.clear_shot(tanks[0], tanks[1]), "open over flat ground")
	for row in 25:
		battle.data._heights[row * 25 + 12] = 14.0
	battle.clock += 1.0
	check(not battle.clear_shot(tanks[0], tanks[1]), "blocked by the ridge")
	for node: Node in [tanks[0], tanks[1], battle.world, battle]:
		node.free()
